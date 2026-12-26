extends SceneTree
## Dependency-free unit/component runner. Produces console and JUnit XML evidence.

const Protocol = preload("res://scripts/core/protocol.gd")
const Rules = preload("res://scripts/core/match_rules.gd")
const PlayerStateScript = preload("res://scripts/core/player_state.gd")
const Motor = preload("res://scripts/game/character_motor.gd")
const ConfigScript = preload("res://scripts/autoload/game_config.gd")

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
	_test_motor()
	_test_match_flow()
	_test_weapon()
	_test_damage_and_respawn()
	_test_match_completion()
	_test_snapshot()
	_test_resources()
	await _test_multi_touch()
	await _test_hud_layout()
	await _test_connection_loss_cleanup()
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
	packet = Protocol.make_input(8, Vector2.ONE, 0.0, 0.0, false, false,
		Protocol.ACTION_SPRINT | Protocol.ACTION_AIM, Protocol.ACTION_JUMP, 9)
	check(Protocol.valid_input(packet), "held and edge action flags accepted")
	equal(Protocol.sanitize_input(packet)["action"], 9, "action edge identity round-trip")
	packet["flags"] = Protocol.ACTION_JUMP
	check(not Protocol.valid_input(packet), "edge-only bit rejected from held flags")
	packet = Protocol.make_input(8, Vector2.ZERO, 0.0, 0.0, false, false, 0, Protocol.ACTION_JUMP, 0)
	check(not Protocol.valid_input(packet), "edge without identity rejected")
	packet["action"] = 4
	packet["edges"] = Protocol.ACTION_SPRINT
	check(not Protocol.valid_input(packet), "held-only bit rejected from edge flags")

func _test_motor() -> void:
	current_test = "motor"
	var dt := 1.0 / 60.0
	var motor := Motor.new()
	var velocity := Vector3.ZERO
	for index in range(60):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, 0, 0)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.NORMAL_SPEED, "normal movement reaches 4.5 m/s", 0.01)
	motor.reset()
	velocity = Vector3.ZERO
	for index in range(60):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, 0)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.SPRINT_SPEED, "sprint reaches 6.8 m/s", 0.01)
	check(motor.sprinting, "sprint state is driven")
	motor.reset()
	velocity = Vector3.ZERO
	for index in range(60):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT | Protocol.ACTION_AIM, 0)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.AIM_SPEED, "aim overrides sprint at 3.0 m/s", 0.01)
	check(motor.aiming, "aim state is driven")
	motor.reset()
	velocity = Vector3.ZERO
	for index in range(60):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_CROUCH, 0)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.CROUCH_SPEED, "crouch reaches 2.3 m/s", 0.01)
	check(motor.crouching, "crouch state is driven")
	velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, 0, 0, false)
	check(motor.crouching, "low ceiling prevents standing")
	velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, 0, 0, true)
	check(not motor.crouching, "clear ceiling permits standing")
	motor.reset()
	velocity = motor.plan(Vector3.ZERO, Vector3.ZERO, true, dt, true, 0, Protocol.ACTION_JUMP)
	check(velocity.y > 6.0, "jump applies responsive upward impulse")
	var height := velocity.y * dt
	for index in range(120):
		velocity = motor.plan(Vector3.ZERO, velocity, false, dt, true, 0, 0)
		height += velocity.y * dt
		if velocity.y <= 0.0:
			break
	approx(height, Motor.JUMP_HEIGHT, "ballistic jump reaches approximately 1.1 m", 0.08)
	velocity = motor.plan(Vector3.FORWARD, Vector3(4.5, 0, 0), false, dt, true, 0, 0)
	check(velocity.z < 0.0 and velocity.y < 0.0, "air control steers while gravity remains active")
	motor.reset()
	velocity = motor.plan(Vector3.FORWARD, Vector3.ZERO, true, dt, true, Protocol.ACTION_SPRINT, Protocol.ACTION_SLIDE)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.SLIDE_INITIAL_SPEED, "slide starts at 8.0 m/s", 0.01)
	check(motor.sliding and motor.crouching, "slide enters low collision stance")
	var slide_steps := 1
	while motor.sliding and slide_steps < 60:
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, 0)
		slide_steps += 1
	approx(slide_steps * dt, Motor.SLIDE_DURATION, "slide lasts approximately 0.65 s", 0.025)
	approx(motor.slide_cooldown, Motor.SLIDE_COOLDOWN, "slide starts 1.25 s post-slide cooldown", 0.001)
	velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, Protocol.ACTION_SLIDE)
	check(not motor.sliding, "slide cannot restart during cooldown")
	for index in range(75):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, 0)
	approx(motor.slide_cooldown, 0.0, "slide cooldown expires", 0.001)
	velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, Protocol.ACTION_SLIDE)
	check(motor.sliding, "slide can restart after cooldown")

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
	original.motor_flags = Motor.STATE_SPRINTING | Motor.STATE_AIRBORNE
	original.slide_remaining = 0.4
	original.slide_cooldown = 0.8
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
	equal(mirrored.motor_flags, original.motor_flags, "snapshot motor flags round-trip")
	approx(mirrored.slide_remaining, 0.4, "snapshot slide timer round-trip")
	approx(mirrored.slide_cooldown, 0.8, "snapshot cooldown round-trip")
	var legacy := PlayerStateScript.new(2)
	legacy.apply_snapshot({"n": "OLD", "p": Vector3.ZERO})
	equal(legacy.motor_flags, 0, "legacy snapshot defaults to neutral motor flags")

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
		"res://scripts/game/character_motor.gd",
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
	check(hud._look_touch == 6, "independent look touch ownership size=%s look=%d actions=%s" % [str(hud.size), hud._look_touch, str(hud._action_touches)])
	_drag(hud, 6, Vector2(850, 330))
	check(hud._look_delta == Vector2(50, 30), "look drag accumulates before sensitivity delta=%s" % str(hud._look_delta))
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
	_touch(hud, 9, hud._action_center(&"sprint"), true)
	_touch(hud, 10, hud._action_center(&"crouch"), true)
	_touch(hud, 11, hud._action_center(&"aim"), true)
	_touch(hud, 12, hud._action_center(&"jump"), true)
	_touch(hud, 13, hud._action_center(&"slide"), true)
	_touch(hud, 14, hud._action_center(&"switch"), true)
	check(hud.is_action_held(Protocol.ACTION_SPRINT), "independent sprint touch is held")
	check(hud.is_action_held(Protocol.ACTION_CROUCH), "independent crouch touch is held")
	check(hud.is_action_held(Protocol.ACTION_AIM), "independent aim touch is held")
	equal(hud.consume_action_edges(), Protocol.ACTION_JUMP | Protocol.ACTION_SLIDE | Protocol.ACTION_SWITCH, "jump slide and switch edges are independent")
	equal(hud.consume_action_edges(), 0, "action edges clear after consumption")
	_touch(hud, 15, hud._action_center(&"jump"), true)
	_touch(hud, 15, hud._action_center(&"jump"), false)
	_touch(hud, 12, hud._action_center(&"jump"), false)
	_touch(hud, 9, hud._action_center(&"sprint"), false)
	_touch(hud, 10, hud._action_center(&"crouch"), false)
	_touch(hud, 11, hud._action_center(&"aim"), false)
	_touch(hud, 13, hud._action_center(&"slide"), false)
	_touch(hud, 14, hud._action_center(&"switch"), false)
	check(not hud.is_action_held(Protocol.ACTION_SPRINT) and not hud.is_action_held(Protocol.ACTION_CROUCH) and not hud.is_action_held(Protocol.ACTION_AIM), "action release clears held stance flags")
	_touch(hud, 20, Vector2(140, 560), true)
	_touch(hud, 21, hud._fire_center(), true)
	_touch(hud, 22, hud._action_center(&"sprint"), true)
	_touch(hud, 23, hud._action_center(&"jump"), true)
	hud._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	equal(hud.get_move_input(), Vector2.ZERO, "focus loss clears movement touch")
	check(not hud.is_firing() and not hud.is_action_held(Protocol.ACTION_SPRINT), "focus loss clears fire and held actions")
	equal(hud.consume_action_edges(), 0, "focus loss clears queued action edges")
	_touch(hud, 30, Vector2(140, 560), true)
	_touch(hud, 31, hud._fire_center(), true)
	_touch(hud, 32, hud._action_center(&"sprint"), true)
	_touch(hud, 33, hud._action_center(&"jump"), true)
	hud.set_menu_open(true)
	equal(hud.get_move_input(), Vector2.ZERO, "pause menu clears movement touch")
	check(not hud.is_firing() and not hud.is_action_held(Protocol.ACTION_SPRINT) and not hud.is_action_held(Protocol.ACTION_JUMP), "pause menu clears fire and held actions")
	equal(hud.consume_action_edges(), 0, "pause menu clears queued action edges")
	hud.set_menu_open(false)
	var sliders := hud.menu_overlay.find_children("*", "HSlider", true, false)
	equal(sliders.size(), 1, "tactical menu exposes one look sensitivity slider")
	if not sliders.is_empty():
		var slider := sliders[0] as HSlider
		var config := root.get_node("GameConfig")
		var previous_sensitivity := float(config.get("look_sensitivity"))
		slider.value = 1.5
		approx(hud.look_sensitivity, 0.00675, "sensitivity slider updates look scale")
		approx(float(config.get("look_sensitivity")), 1.5, "sensitivity slider updates persisted setting")
		slider.value = previous_sensitivity
	hud.queue_free()
	await process_frame

func _test_hud_layout() -> void:
	current_test = "hud_layout"
	var hud := load("res://scenes/hud.tscn").instantiate() as RiftHUD
	root.add_child(hud)
	await process_frame
	hud.touch_visible = true
	for dimensions in [Vector2(1280, 720), Vector2(960, 540), Vector2(640, 360)]:
		hud.size = dimensions
		hud._layout()
		var prefix := "%dx%d" % [int(dimensions.x), int(dimensions.y)]
		var viewport := Rect2(Vector2.ZERO, dimensions)
		var ammo_rect := Rect2(hud.ammo_label.position, hud.ammo_label.size)
		var weapon_rect := Rect2(hud.weapon_label.position, hud.weapon_label.size)
		var overlaps: Array[String] = []
		for action in RiftHUD.ACTION_BUTTONS:
			var radius: float = hud._action_radius(action)
			var center: Vector2 = hud._action_center(action)
			var target := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
			check(viewport.encloses(target), "%s %s touch target stays on screen" % [prefix, action])
			if ammo_rect.intersects(target) or weapon_rect.intersects(target):
				overlaps.append(str(action))
		check(overlaps.is_empty(), "%s ammo/weapon clear action touch targets %s" % [prefix, str(overlaps)])
		check(viewport.encloses(ammo_rect) and viewport.encloses(weapon_rect), prefix + " ammunition block stays on screen")
		var scale: float = hud._ui_scale()
		var move_radius := 76.0 * scale
		var move_rect := Rect2(hud._move_center() - Vector2.ONE * move_radius, Vector2.ONE * move_radius * 2.0)
		var fire_radius := 68.0 * scale
		var fire_rect := Rect2(hud._fire_center() - Vector2.ONE * fire_radius, Vector2.ONE * fire_radius * 2.0)
		check(viewport.encloses(move_rect) and viewport.encloses(fire_rect), prefix + " move and fire controls stay on screen")
		approx(hud._joystick_radius, 64.0 * scale, prefix + " joystick input radius matches drawing scale")
	hud.queue_free()
	await process_frame

func _test_connection_loss_cleanup() -> void:
	current_test = "connection_loss_cleanup"
	var config: Variant = root.get_node("GameConfig")
	config.session_mode = ConfigScript.SessionMode.SOLO
	# Exercise the real game/HUD cleanup path without claiming a physical or
	# independent-process host-loss test; those lifecycle gates remain separate.
	var game: Variant = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.hud.size = Vector2(1280, 720)
	game.hud.touch_visible = true
	game.hud._layout()
	game.hud._gameplay_input_allowed = true
	game.hud._refresh_controls()
	_touch(game.hud, 40, Vector2(140, 560), true)
	_drag(game.hud, 40, Vector2(204, 560))
	_touch(game.hud, 41, game.hud._fire_center(), true)
	_touch(game.hud, 42, game.hud._action_center(&"sprint"), true)
	_touch(game.hud, 43, game.hud._action_center(&"jump"), true)
	_touch(game.hud, 44, game.hud._reload_center(), true)
	game.local_move = Vector2(0.25, -0.5)
	game.local_firing = true
	game.local_reload = true
	game.local_action_flags = Protocol.ACTION_SPRINT | Protocol.ACTION_JUMP
	var fatal_messages: Array[String] = []
	game.fatal_error.connect(func(message: String) -> void: fatal_messages.append(message))
	game._on_server_disconnected()
	equal(game.local_move, Vector2.ZERO, "connection loss clears game movement")
	check(not game.local_firing and not game.local_reload and game.local_action_flags == 0, "connection loss clears game fire/reload/actions")
	equal(game.hud.get_move_input(), Vector2.ZERO, "connection loss clears HUD movement")
	check(not game.hud.is_firing() and not game.hud.is_action_held(Protocol.ACTION_SPRINT) and not game.hud.is_action_held(Protocol.ACTION_JUMP), "connection loss clears HUD fire and held actions")
	equal(game.hud.consume_action_edges(), 0, "connection loss clears queued action edges")
	check(not game.hud.consume_reload(), "connection loss clears queued reload")
	check(game._connection_lost and game.status_text == "HOST DISCONNECTED", "connection loss latches visible failure state")
	equal(fatal_messages.size(), 1, "connection loss emits one fatal notification")
	equal(fatal_messages[0] if not fatal_messages.is_empty() else "", "HOST DISCONNECTED", "connection loss reports host disconnect")
	equal(config.last_error, "HOST DISCONNECTED", "connection loss records offline error state")
	config.last_error = ""
	game.queue_free()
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
		check(visible_rect.grow(2.0).encloses(button_rect), label + " Join can be scrolled fully into view" + geometry)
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
