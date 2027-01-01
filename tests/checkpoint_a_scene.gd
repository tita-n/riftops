extends SceneTree
## Checkpoint A real-scene physics checks: camera point selection, host muzzle
## hitscan, weapon damage/fire modes, and world-cover rejection.

const Rules = preload("res://scripts/core/match_rules.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const ConfigScript = preload("res://scripts/autoload/game_config.gd")

var game: Variant
var failures: int = 0
var shots: Array[Dictionary] = []
var hit_events: Array[Dictionary] = []
var last_origin_error: float = -1.0

func _initialize() -> void:
	create_timer(50.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("CHECKPOINT_A_SCENE_WATCHDOG timeout")
	quit(2)

func _run() -> void:
	var config: Variant = root.get_node("GameConfig")
	config.session_mode = ConfigScript.SessionMode.SOLO
	config.callsign = "CHECK_A"
	config.primary_weapon = Catalog.vx9.id
	game = load("res://scenes/game.tscn").instantiate()
	game.name = "CheckpointAGame"
	game.combat_event.connect(_on_combat_event)
	root.add_child(game)
	await process_frame
	game.rules.players[2].is_bot = false
	game.remote_inputs[2] = {}
	game.rules.countdown_left = 0.05
	for index in range(90):
		await physics_frame
		if game.rules.phase == Rules.Phase.PLAYING:
			break
	_check(game.rules.phase == Rules.Phase.PLAYING, "scene reaches live play")
	var shooter: PlayerState = game.rules.players[1]
	var target: PlayerState = game.rules.players[2]
	equal(shooter.primary_weapon_id, &"vx9", "menu/configuration selects VX-9 primary")
	approx(shooter.weapon.equip_remaining, 0.35, "live scene starts VX-9 equip")
	for index in range(60):
		await physics_frame
		if shooter.weapon.equip_remaining <= 0.0:
			break
	_check(shooter.weapon.equip_remaining <= 0.0, "VX-9 initial equip completes")
	_place_combatants(Vector3(9, 0.05, 4), Vector3(9, 0.05, -4))
	for index in range(3):
		await physics_frame
	# Stage one is a real camera physics ray, not a direction copied from input.
	var node: RiftPlayer = game.player_nodes[1]
	var camera := node.camera
	camera.global_position = Vector3(9, 1.5, 4)
	camera.look_at(target.position + Vector3(0, 1, 0), Vector3.UP)
	var camera_point := node.get_camera_aim_point(80.0)
	_check(camera_point.distance_to(target.position + Vector3(0, 1, 0)) < 1.0,
		"camera ray selects target point (point=%s target=%s camera=%s)" % [
			str(camera_point), str(target.position + Vector3(0, 1, 0)), str(camera.global_position),
		])
	node._update_camera(1.0)
	for index in range(3):
		await physics_frame
	# Stage two must use the host muzzle even if a test input carries a fake origin.
	_combat_input(target, true)
	game.automation_input["origin"] = Vector3(999, 999, 999)
	var shot_count := shots.size()
	for index in range(40):
		await physics_frame
		if shots.size() > shot_count:
			break
	_combat_input(target, false)
	_check(shots.size() > shot_count, "VX-9 emits a real physics shot")
	_check(last_origin_error >= 0.0 and last_origin_error < 0.0001,
		"shot origin equals authoritative host muzzle")
	_check(not shots.is_empty() and shots[-1].get("origin") != Vector3(999, 999, 999),
		"client-supplied origin is not trusted")
	var damage_format := (
		"real VX-9 hit applies 21 damage (health=%.1f shots=%d hits=%d "
		+ "last_end=%s target=%s muzzle=%s)"
	)
	approx(target.health, 79.0, damage_format % [
		target.health, shots.size(), hit_events.size(),
		str(shots[-1].get("end", Vector3.ZERO)) if not shots.is_empty() else "none",
		str(target.position), str(node.get_authoritative_muzzle_position(shooter.active_weapon_id)),
	])
	# Switch through the same automation edge path used by Tab/SWITCH.
	game.set_automation_input({"switch": true})
	await physics_frame
	game.set_automation_input({"switch": false})
	for index in range(30):
		await physics_frame
		if shooter.active_weapon_id == &"p11":
			break
	equal(shooter.active_weapon_id, &"p11", "host consumes SWITCH to P-11")
	for index in range(40):
		await physics_frame
		if shooter.weapon.equip_remaining <= 0.0:
			break
	_check(shooter.weapon.equip_remaining <= 0.0, "P-11 switch equip completes")
	_place_combatants(Vector3(9, 0.05, 4), Vector3(9, 0.05, -4))
	target.health = 100.0
	target.spawn_protection = 0.0
	shot_count = shots.size()
	_combat_input(target, true)
	for index in range(40):
		await physics_frame
		if shots.size() > shot_count:
			break
	_combat_input(target, false)
	await physics_frame
	approx(target.health, 71.0, "real P-11 press applies 29 damage")
	equal(shooter.weapon.ammo, 14, "P-11 press consumes one round")
	# A held semi-auto trigger may fire once on a new press, never repeatedly.
	shot_count = shots.size()
	_combat_input(target, true)
	for index in range(40):
		await physics_frame
		if shots.size() > shot_count:
			break
	var held_health := target.health
	var held_ammo := shooter.weapon.ammo
	for index in range(30):
		await physics_frame
	approx(target.health, held_health, "held P-11 trigger does not repeat damage")
	equal(shooter.weapon.ammo, held_ammo, "held P-11 trigger does not consume extra ammo")
	_combat_input(target, false)
	await physics_frame
	# Ordinary cover is between the host muzzle and the selected target point.
	_place_combatants(Vector3(0, 0.05, -7), Vector3(0, 0.05, -13))
	target.health = 100.0
	target.spawn_protection = 0.0
	shooter.weapon.equip_remaining = 0.0
	var muzzle := node.get_authoritative_muzzle_position(shooter.active_weapon_id)
	_check(not game._muzzle_is_blocked(node, muzzle), "ordinary cover is not at the muzzle")
	var ammo_before := shooter.weapon.ammo
	var health_before := target.health
	shot_count = shots.size()
	shooter.aim_point = target.position + Vector3(0, 1, 0)
	shooter.aim_point_valid = true
	game._authoritative_fire(1, true)
	equal(shooter.weapon.ammo, ammo_before - 1, "cover impact consumes one fired round")
	approx(target.health, health_before, "cover blocks target damage")
	equal(shots.size(), shot_count + 1, "cover impact emits a shot event")
	_check(not shots.is_empty() and int(shots[-1].get("target", -1)) == -1,
		"cover impact does not identify a player hit")
	# Put the computed muzzle inside the z=10 cover while the body remains outside.
	_place_combatants(Vector3(-0.34, 0.05, 11.16), Vector3(-0.34, 0.05, 7))
	shooter.weapon.equip_remaining = 0.0
	muzzle = node.get_authoritative_muzzle_position(shooter.active_weapon_id)
	_check(game._muzzle_is_blocked(node, muzzle), "embedded muzzle is rejected by shape query")
	ammo_before = shooter.weapon.ammo
	health_before = target.health
	shot_count = shots.size()
	shooter.aim_point = target.position + Vector3(0, 1, 0)
	shooter.aim_point_valid = true
	game._authoritative_fire(1, true)
	equal(shooter.weapon.ammo, ammo_before, "through-cover muzzle cannot consume ammo")
	approx(target.health, health_before, "through-cover muzzle cannot damage target")
	equal(shots.size(), shot_count, "through-cover muzzle emits no shot")
	var evidence_format := (
		"CHECKPOINT_A_SCENE_EVIDENCE shots=%d failures=%d vx9_damage=21 "
		+ "p11_damage=29 cover=blocked muzzle=blocked"
	)
	print(evidence_format % [shots.size(), failures])
	if failures == 0:
		print("CHECKPOINT_A_SCENE_RESULT PASS")
	else:
		printerr("CHECKPOINT_A_SCENE_RESULT FAIL failures=%d" % failures)
	quit(0 if failures == 0 else 1)

func _place_combatants(first_position: Vector3, second_position: Vector3) -> void:
	var first: PlayerState = game.rules.players[1]
	var second: PlayerState = game.rules.players[2]
	first.position = first_position
	second.position = second_position
	var direction := (second_position - first_position).normalized()
	first.yaw = atan2(-direction.x, -direction.z)
	first.pitch = 0.0
	second.yaw = first.yaw + PI
	second.pitch = 0.0
	first.spawn_protection = 0.0
	second.spawn_protection = 0.0
	game._sync_authority_nodes(true)

func _combat_input(target: PlayerState, firing: bool) -> void:
	var shooter: PlayerState = game.rules.players[1]
	var direction := (target.position - shooter.position).normalized()
	var yaw := atan2(-direction.x, -direction.z)
	var pitch := atan2(direction.y, Vector2(direction.x, direction.z).length())
	game.set_automation_input({
		"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": pitch,
		"fire": firing, "reload": false,
		"aim_point": target.position + Vector3(0, 1, 0),
	})

func _on_combat_event(event: Dictionary) -> void:
	if event.get("type") == "hit":
		hit_events.append(event.duplicate(true))
	if event.get("type") != "shot":
		return
	shots.append(event.duplicate(true))
	var attacker_id := int(event.get("attacker", -1))
	var node: RiftPlayer = game.player_nodes.get(attacker_id)
	var state: PlayerState = game.rules.players.get(attacker_id)
	if node != null and state != null:
		var expected := node.get_authoritative_muzzle_position(state.active_weapon_id)
		last_origin_error = event.get("origin", Vector3.ZERO).distance_to(expected)

func _check(condition: bool, message: String) -> void:
	if condition:
		print("CHECKPOINT_A_SCENE_PASS: " + message)
	else:
		failures += 1
		printerr("CHECKPOINT_A_SCENE_FAIL: " + message)

func equal(actual: Variant, expected: Variant, message: String) -> void:
	_check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])

func approx(actual: float, expected: float, message: String, epsilon: float = 0.001) -> void:
	_check(absf(actual - expected) <= epsilon,
		"%s (expected %.4f, got %.4f)" % [message, expected, actual])
