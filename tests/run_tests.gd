extends SceneTree
## Dependency-free unit/component runner. Produces console and JUnit XML evidence.

const Protocol = preload("res://scripts/core/protocol.gd")
const Rules = preload("res://scripts/core/match_rules.gd")
const PlayerStateScript = preload("res://scripts/core/player_state.gd")

var passed: int = 0
var failed: int = 0
var current_test: String = "startup"
var results: Array[Dictionary] = []
var started_ms: int = 0

func _initialize() -> void:
	create_timer(90.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("UNIT_TEST_WATCHDOG timeout; test driver did not finish")
	quit(2)

func _run() -> void:
	started_ms = Time.get_ticks_msec()
	_test_protocol()
	_test_match_flow()
	_test_weapon()
	_test_damage_and_respawn()
	_test_match_completion()
	_test_snapshot()
	_test_resources()
	await _test_multi_touch()
	await _test_menu_layout()
	_write_report()
	var elapsed := (Time.get_ticks_msec() - started_ms) / 1000.0
	print("UNIT_RESULT passed=%d failed=%d elapsed=%.3fs" % [passed, failed, elapsed])
	quit(0 if failed == 0 else 1)

func check(condition: bool, message: String) -> void:
	results.append({"suite": current_test, "name": message, "passed": condition})
	if condition:
		passed += 1
		print("PASS [%s] %s" % [current_test, message])
	else:
		failed += 1
		printerr("FAIL [%s] %s" % [current_test, message])

func equal(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])

func approx(actual: float, expected: float, message: String, epsilon: float = 0.001) -> void:
	check(absf(actual - expected) <= epsilon, "%s (expected %.4f, got %.4f)" % [message, expected, actual])

func _test_protocol() -> void:
	current_test = "protocol"
	var cleaned := Protocol.clean_callsign("  ALPHA\nBRAVO\tCHARLIEDELTA  ")
	check(not cleaned.contains("\n") and not cleaned.contains("\t"), "callsign removes control whitespace")
	check(cleaned.length() <= Protocol.MAX_CALLSIGN_LENGTH, "callsign enforces length limit")
	equal(Protocol.clean_callsign("  "), "OPERATIVE", "empty callsign has offline default")
	var packet := Protocol.make_input(7, Vector2(0.8, 0.8), 0.4, 0.2, true, false)
	check(Protocol.valid_input(packet), "valid input packet accepted")
	var clean := Protocol.sanitize_input(packet)
	approx(Vector2(clean["x"], clean["y"]).length(), 1.0, "diagonal movement normalised")
	packet["v"] = Protocol.VERSION + 1
	check(not Protocol.valid_input(packet), "wrong protocol version rejected")
	packet = Protocol.make_input(1, Vector2.ZERO, 0.0, 0.0, false, false)
	packet["v"] = "1"
	check(not Protocol.valid_input(packet), "non-integer version rejected without conversion errors")
	packet = Protocol.make_input(1, Vector2.ZERO, 0.0, 0.0, false, false)
	packet["pitch"] = NAN
	check(not Protocol.valid_input(packet), "NaN aim rejected")
	packet["pitch"] = 0.0
	packet["x"] = 1.5
	check(not Protocol.valid_input(packet), "out-of-range movement rejected")
	packet = Protocol.make_input(1, Vector2.ZERO, 0.0, 0.0, false, false)
	packet["fire"] = 1
	check(not Protocol.valid_input(packet), "non-boolean fire flag rejected")
	packet = Protocol.make_input(-4, Vector2(2.0, -2.0), 20.0, 4.0, false, false)
	check(Protocol.valid_input(packet), "canonical maker emits valid bounded packet")
	equal(packet["seq"], 0, "negative sequence canonicalised")
	approx(packet["pitch"], Protocol.MAX_PITCH, "pitch clamped")
	check(absf(float(packet["yaw"])) <= PI, "yaw wrapped")

func _make_rules() -> MatchRules:
	var rules := Rules.new()
	var points: Array[Vector3] = [Vector3(-10, 0, -10), Vector3(10, 0, -10), Vector3(10, 0, 10), Vector3(-10, 0, 10)]
	rules.set_spawn_points(points)
	rules.add_player(1, "ALPHA")
	rules.add_player(2, "BRAVO")
	return rules

func _live_rules() -> MatchRules:
	var rules := _make_rules()
	check(rules.start_match(), "two players can start match")
	rules.tick(Rules.COUNTDOWN_DURATION + 0.1)
	rules.players[1].spawn_protection = 0.0
	rules.players[2].spawn_protection = 0.0
	return rules

func _test_match_flow() -> void:
	current_test = "match_flow"
	var single := Rules.new()
	single.add_player(1, "SOLO")
	check(not single.start_match(), "match cannot start without two players")
	var rules := _make_rules()
	check(rules.start_match(), "match starts with two players")
	equal(rules.phase, Rules.Phase.COUNTDOWN, "match enters countdown")
	rules.tick(2.0)
	equal(rules.phase, Rules.Phase.COUNTDOWN, "countdown remains before zero")
	rules.tick(1.1)
	equal(rules.phase, Rules.Phase.PLAYING, "countdown transitions to live play")
	approx(rules.players[1].spawn_protection, Rules.SPAWN_PROTECTION, "initial protection does not tick during countdown")
	rules.tick(1.6)
	approx(rules.players[1].spawn_protection, 0.0, "protection expires during live play")
	rules.remove_player(2)
	equal(rules.phase, Rules.Phase.WAITING, "live disconnect returns to waiting")
	check(rules.drain_events().size() > 0, "state transitions emit events")
	equal(rules.events.size(), 0, "draining events clears queue")

func _test_weapon() -> void:
	current_test = "weapon"
	var rules := _live_rules()
	var shooter: PlayerState = rules.players[1]
	check(rules.try_fire(shooter), "first trigger pull fires")
	equal(shooter.ammo, 11, "shot consumes one round")
	check(not rules.try_fire(shooter), "host fire interval rejects immediate second shot")
	rules.tick(0.23)
	check(rules.try_fire(shooter), "shot allowed after authoritative cooldown")
	check(rules.request_reload(shooter), "manual reload starts with partial magazine")
	check(not rules.request_reload(shooter), "duplicate reload request is idempotent")
	rules.tick(1.4)
	equal(shooter.ammo, Rules.MAG_SIZE, "reload completes to full magazine")
	equal(shooter.reload_remaining, 0.0, "reload timer clears")
	for index in range(Rules.MAG_SIZE):
		rules.try_fire(shooter)
		rules.tick(0.23)
	equal(shooter.ammo, 0, "magazine can be emptied")
	check(shooter.reload_remaining > 0.0, "empty magazine automatically reloads")
	check(not rules.try_fire(shooter), "cannot fire while empty/reloading")
	rules.tick(1.4)
	equal(shooter.ammo, Rules.MAG_SIZE, "automatic reload restores ammunition")

func _test_damage_and_respawn() -> void:
	current_test = "damage_respawn"
	var rules := _live_rules()
	var attacker: PlayerState = rules.players[1]
	var target: PlayerState = rules.players[2]
	target.spawn_protection = 1.0
	var blocked := rules.apply_damage(2, 1)
	check(bool(blocked.get("protected", false)), "spawn protection reports blocked hit")
	equal(blocked.get("damage"), 0.0, "protected hit applies zero damage")
	equal(target.health, 100.0, "protected target retains health")
	target.spawn_protection = 0.0
	var first := rules.apply_damage(2, 1)
	equal(first.get("damage"), 34.0, "rifle hit applies 34 damage")
	equal(target.health, 66.0, "first hit health")
	rules.apply_damage(2, 1)
	equal(target.health, 32.0, "second hit health")
	var third := rules.apply_damage(2, 1)
	equal(target.health, 0.0, "third hit eliminates target")
	check(bool(third.get("killed", false)), "lethal hit marked as kill")
	check(not target.alive, "eliminated target is not alive")
	equal(target.deaths, 1, "death counted once")
	equal(attacker.score, 1, "attacker awarded one point")
	check(rules.apply_damage(2, 1).is_empty(), "dead target cannot be damaged again")
	check(rules.apply_damage(1, 1).is_empty(), "self damage rejected")
	rules.tick(2.4)
	check(not target.alive, "respawn remains pending before delay")
	rules.tick(0.2)
	check(target.alive, "target respawns after delay")
	equal(target.health, 100.0, "respawn restores health")
	equal(target.ammo, Rules.MAG_SIZE, "respawn restores magazine")
	approx(target.spawn_protection, Rules.SPAWN_PROTECTION, "respawn grants protection")

func _test_match_completion() -> void:
	current_test = "match_completion"
	var rules := _live_rules()
	var attacker: PlayerState = rules.players[1]
	var target: PlayerState = rules.players[2]
	for index in range(Rules.SCORE_LIMIT):
		target.alive = true
		target.health = 100.0
		target.spawn_protection = 0.0
		target.respawn_remaining = 0.0
		for shot in range(3):
			rules.apply_damage(2, 1)
	equal(attacker.score, Rules.SCORE_LIMIT, "score limit reached")
	equal(rules.phase, Rules.Phase.COMPLETE, "score limit completes match")
	equal(rules.winner_id, 1, "highest scorer wins")
	equal(rules.end_reason, "SCORE LIMIT", "score completion reason recorded")
	check(not rules.try_fire(attacker), "weapon disabled after match completion")
	rules.remove_player(2)
	equal(rules.phase, Rules.Phase.WAITING, "disconnect after completion returns to lobby")
	var timed := _live_rules()
	timed.time_left = 0.05
	timed.tick(0.1)
	equal(timed.phase, Rules.Phase.COMPLETE, "time limit completes match")
	equal(timed.winner_id, -1, "tied time limit is a draw")
	equal(timed.end_reason, "TIME EXPIRED", "time completion reason recorded")

func _test_snapshot() -> void:
	current_test = "snapshot"
	var original := PlayerStateScript.new(2, "BRAVO")
	original.position = Vector3(1, 2, 3)
	original.health = 66.0
	original.ammo = 7
	original.score = 3
	original.deaths = 2
	original.alive = false
	original.respawn_remaining = 1.25
	original.yaw = 0.75
	var mirrored := PlayerStateScript.new(2)
	mirrored.apply_snapshot(original.to_snapshot())
	equal(mirrored.callsign, "BRAVO", "snapshot callsign round-trip")
	equal(mirrored.position, original.position, "snapshot position round-trip")
	equal(mirrored.health, 66.0, "snapshot health round-trip")
	equal(mirrored.ammo, 7, "snapshot ammo round-trip")
	equal(mirrored.score, 3, "snapshot score round-trip")
	equal(mirrored.deaths, 2, "snapshot deaths round-trip")
	check(not mirrored.alive, "snapshot alive flag round-trip")
	approx(mirrored.respawn_remaining, 1.25, "snapshot respawn timer round-trip")

func _test_resources() -> void:
	current_test = "resources"
	var paths := [
		"res://scenes/main.tscn",
		"res://scenes/game.tscn",
		"res://scenes/arena.tscn",
		"res://scenes/player.tscn",
		"res://scenes/effects.tscn",
		"res://scenes/main_menu.tscn",
		"res://scenes/hud.tscn",
		"res://scripts/main.gd",
		"res://scripts/game/game.gd",
		"res://scripts/game/player.gd",
		"res://scripts/game/arena.gd",
		"res://scripts/game/effects.gd",
		"res://scripts/ui/main_menu.gd",
		"res://scripts/ui/hud.gd",
	]
	for path in paths:
		check(ResourceLoader.exists(path), "resource exists: " + path)
		var resource := load(path)
		check(resource != null, "resource parses: " + path)

func _test_multi_touch() -> void:
	current_test = "multi_touch"
	var hud := load("res://scenes/hud.tscn").instantiate() as RiftHUD
	root.add_child(hud)
	await process_frame
	hud.size = Vector2(1280, 720)
	hud.touch_visible = true
	hud._gameplay_input_allowed = true
	hud._refresh_controls()
	hud._layout()
	_touch(hud, 4, Vector2(140, 560), true)
	_drag(hud, 4, Vector2(204, 560))
	check(hud.get_move_input().x > 0.95, "left touch stick produces forward/strafe axis")
	_touch(hud, 5, Vector2(1164, 604), true)
	check(hud.is_firing(), "second touch fires while movement remains held")
	check(hud.get_move_input().x > 0.95, "fire touch does not cancel movement touch")
	_touch(hud, 8, Vector2(1164, 604), true)
	equal(hud._fire_touch, 5, "duplicate fire touch cannot steal the active touch index")
	_touch(hud, 8, Vector2(1164, 604), false)
	check(hud.is_firing(), "releasing an ignored duplicate fire touch keeps firing held")
	_touch(hud, 6, Vector2(800, 300), true)
	_drag(hud, 6, Vector2(850, 330))
	var look := hud.consume_look()
	approx(look.x, 50.0 * hud.look_sensitivity, "independent camera drag X")
	approx(look.y, 30.0 * hud.look_sensitivity, "independent camera drag Y")
	_touch(hud, 7, Vector2(1164, 470), true)
	check(hud.consume_reload(), "reload touch is consumable")
	check(not hud.consume_reload(), "reload request clears after consumption")
	_touch(hud, 4, Vector2(204, 560), false)
	_touch(hud, 5, Vector2(1164, 604), false)
	_touch(hud, 6, Vector2(850, 330), false)
	_touch(hud, 7, Vector2(1164, 470), false)
	equal(hud.get_move_input(), Vector2.ZERO, "touch release stops movement")
	check(not hud.is_firing(), "touch release stops firing")
	hud.queue_free()
	await process_frame

func _test_menu_layout() -> void:
	current_test = "menu_layout"
	var menu: Variant = load("res://scenes/main_menu.tscn").instantiate()
	menu.touch_layout = true
	root.add_child(menu)
	for dimensions in [Vector2(640, 360), Vector2(800, 480), Vector2(1280, 720)]:
		menu.size = dimensions
		menu._update_layout()
		await process_frame
		await process_frame
		var compact: bool = dimensions.x < 1000.0 or dimensions.y < 600.0
		var label := "%dx%d" % [int(dimensions.x), int(dimensions.y)]
		equal(menu.columns.columns, 1 if compact else 2, label + " uses responsive column count")
		check(menu.page.size.x <= menu.scroll.size.x + 2.0, label + " content fits without horizontal overflow")
		check(menu.join_button.custom_minimum_size.y >= 88.0, label + " touch button has a large target")
		if compact:
			check(menu.scroll.get_v_scroll_bar().max_value > menu.scroll.size.y, label + " compact menu is vertically scrollable")
		menu.scroll.ensure_control_visible(menu.join_button)
		await process_frame
		await process_frame
		var visible_rect := Rect2(menu.scroll.global_position, menu.scroll.size)
		var button_rect: Rect2 = menu.join_button.get_global_rect()
		var geometry := " visible=%s button=%s scroll=%s page=%s v=%f/%f/%f" % [str(visible_rect), str(button_rect), str(menu.scroll.size), str(menu.page.size), menu.scroll.get_v_scroll_bar().value, menu.scroll.get_v_scroll_bar().min_value, menu.scroll.get_v_scroll_bar().max_value]
		check(visible_rect.encloses(button_rect.grow(2.0)), label + " Join can be scrolled fully into view" + geometry)
	menu.queue_free()
	await process_frame

func _touch(hud: RiftHUD, index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	hud._input(event)

func _drag(hud: RiftHUD, index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	hud._input(event)

func _xml(value: String) -> String:
	return value.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")

func _write_report() -> void:
	var directory := ProjectSettings.globalize_path("res://build")
	DirAccess.make_dir_recursive_absolute(directory)
	var path := OS.get_environment("RIFT_TEST_RESULTS")
	if path.is_empty():
		path = directory.path_join("test-results.xml")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Could not write test report: " + path)
		return
	file.store_line("<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
	file.store_line("<testsuite name=\"RIFT OPS unit/component\" tests=\"%d\" failures=\"%d\" time=\"%.3f\">" % [passed + failed, failed, (Time.get_ticks_msec() - started_ms) / 1000.0])
	for result in results:
		file.store_line("  <testcase classname=\"%s\" name=\"%s\">%s</testcase>" % [_xml(result.suite), _xml(result.name), "" if result.passed else "<failure>Assertion failed</failure>"])
	file.store_line("</testsuite>")
	print("JUnit XML: " + path)
