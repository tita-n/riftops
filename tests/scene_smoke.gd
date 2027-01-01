extends SceneTree
## Headless solo scene/physics smoke test with real raycasts and match rules.

const Rules = preload("res://scripts/core/match_rules.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const ConfigScript = preload("res://scripts/autoload/game_config.gd")
var game: Variant
var failures: int = 0
var shots: int = 0
var hits: int = 0
var kills: int = 0
var hit_damage_sum: float = 0.0
var invalid_hit_events: int = 0

func _initialize() -> void:
	create_timer(50.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("SCENE_SMOKE_WATCHDOG timeout; test driver did not finish")
	quit(2)

func _run() -> void:
	var config: Variant = root.get_node("GameConfig")
	config.session_mode = ConfigScript.SessionMode.SOLO
	config.callsign = "SMOKE"
	config.primary_weapon = Catalog.DEFAULT_WEAPON
	game = load("res://scenes/game.tscn").instantiate()
	game.name = "Game"
	game.combat_event.connect(_on_combat_event)
	root.add_child(game)
	await process_frame
	_check(game.player_nodes.size() == 2, "solo scene creates two operatives")
	_check(game.arena.spawn_points.size() == 4, "arena exposes four spawn points")
	_check(game.player_nodes[1].camera.current, "local third-person camera is current")
	game.rules.countdown_left = 0.05
	for index in range(90):
		await physics_frame
		if game.rules.phase == Rules.Phase.PLAYING:
			break
	_check(game.rules.phase == Rules.Phase.PLAYING, "solo countdown reaches live play")
	game.rules.players[2].is_bot = false
	game.remote_inputs[2] = {}
	for index in range(60):
		await physics_frame
		if game.rules.players[1].weapon.equip_remaining <= 0.0:
			break
	_check(game.rules.players[1].weapon.equip_remaining <= 0.0,
		"initial equip completes in live scene")
	_arrange_combatants()
	for index in range(180):
		_aim_and_fire(true)
		await physics_frame
		if game.rules.players[1].score >= 1:
			break
	_check(game.rules.players[1].score == 1, "real physics raycasts award a kill point")
	_check(game.rules.players[2].deaths == 1, "real raycast elimination records death")
	var hits_to_kill := ceili(Rules.MAX_HEALTH / Catalog.ar7.damage)
	_check(
		shots >= hits_to_kill and hits >= hits_to_kill and kills >= 1,
		"shot/hit/kill events observed")
	_check(
		hits == hits_to_kill and is_equal_approx(hit_damage_sum, Rules.MAX_HEALTH),
		"first real AR-7 elimination applies four hits and 100 damage")
	_check(invalid_hit_events == 0, "real hit events carry bounded AR-7 damage and weapon identity")
	game.set_automation_input({"fire": false})
	for index in range(200):
		await physics_frame
		if game.rules.players[2].alive:
			break
	_check(game.rules.players[2].alive, "eliminated operative respawns in live scene")
	_check(is_equal_approx(game.rules.players[2].health, 100.0), "scene respawn restores health")
	# Set up one final real elimination at match point; no direct phase change is used.
	game.rules.players[1].score = Rules.SCORE_LIMIT - 1
	game.rules.players[2].health = 100.0
	game.rules.players[2].spawn_protection = 0.0
	_arrange_combatants()
	for index in range(150):
		_aim_and_fire(true)
		await physics_frame
		if game.rules.phase == Rules.Phase.COMPLETE:
			break
	_check(game.rules.phase == Rules.Phase.COMPLETE, "real elimination completes score-limit match")
	_check(
		hits == hits_to_kill * 2 and is_equal_approx(hit_damage_sum, Rules.MAX_HEALTH * 2.0),
		"both real AR-7 eliminations use four-hit damage")
	_check(game.rules.winner_id == 1, "scene match winner is authoritative")
	_check(game.hud.complete_overlay.visible, "match completion presents result overlay")
	print("SCENE_SMOKE_EVIDENCE shots=%d hits=%d kills=%d score=%d phase=%d" % [shots, hits, kills, game.rules.players[1].score, game.rules.phase])
	game._on_rematch()
	_check(game.rules.phase == Rules.Phase.COUNTDOWN, "rematch starts a fresh countdown")
	_check(game.rules.players[1].score == 0 and game.rules.players[2].score == 0, "rematch clears both scores")
	_check(not game.hud.complete_overlay.visible, "rematch hides the result overlay")
	if failures == 0:
		print("SCENE_SMOKE_RESULT PASS")
	else:
		printerr("SCENE_SMOKE_RESULT FAIL failures=%d" % failures)
	quit(0 if failures == 0 else 1)

func _arrange_combatants() -> void:
	var first: PlayerState = game.rules.players[1]
	var second: PlayerState = game.rules.players[2]
	first.position = Vector3(9, 0.05, 4)
	second.position = Vector3(9, 0.05, -4)
	first.yaw = 0.0
	second.yaw = 0.0
	first.pitch = 0.0
	second.pitch = 0.0
	first.spawn_protection = 0.0
	second.spawn_protection = 0.0
	game._sync_authority_nodes(true)

func _aim_and_fire(firing: bool) -> void:
	var shooter: PlayerState = game.rules.players[1]
	var target: PlayerState = game.rules.players[2]
	var offset := target.position - shooter.position
	if offset.length() < 0.01:
		return
	var direction := offset.normalized()
	var yaw := atan2(-direction.x, -direction.z)
	var pitch := atan2(direction.y, Vector2(direction.x, direction.z).length())
	game.set_automation_input({
		"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": pitch,
		"fire": firing, "reload": false,
		"aim_point": target.position + Vector3(0.0, 1.0, 0.0),
	})

func _on_combat_event(event: Dictionary) -> void:
	match event.get("type"):
		"shot":
			shots += 1
		"hit":
			hits += 1
			var damage := float(event.get("damage", -1.0))
			hit_damage_sum += damage
			if damage <= 0.0 or damage > Catalog.ar7.damage or str(event.get("weapon", "")) != "ar7":
				invalid_hit_events += 1
		"kill":
			kills += 1

func _check(condition: bool, message: String) -> void:
	if condition:
		print("SCENE_PASS: " + message)
	else:
		failures += 1
		printerr("SCENE_FAIL: " + message)
