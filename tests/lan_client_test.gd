extends SceneTree
## Process 2 of the real ENet integration test. Uses the production Join button
## and Main session owner, then sends ordinary validated input over ENet.

const Rules = preload("res://scripts/core/match_rules.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
var main: Variant
var game: Variant
var shots: int = 0
var hits: int = 0
var kills: int = 0
var invalid_hit_events: int = 0

func _initialize() -> void:
	create_timer(40.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("LAN_CLIENT_TEST_WATCHDOG timeout; test driver did not finish")
	quit(2)

func _run() -> void:
	var port := int(OS.get_environment("RIFT_TEST_PORT"))
	if port == 0:
		port = 46757
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	root.add_child(main)
	main.menu.callsign_edit.text = "LAN_CLIENT"
	main.menu.primary_option.select(0)
	main.menu.address_edit.text = "127.0.0.1"
	main.menu.port_edit.value = port
	main.menu.join_button.pressed.emit()
	game = main.game
	if game == null:
		printerr("LAN_CLIENT_TEST_FAIL production client session did not start: %s" % main.menu.error_label.text)
		quit(1)
		return
	game.combat_event.connect(_on_combat_event)
	print("LAN_CLIENT_CONNECTING port=%d rpc_path=%s" % [port, game.get_path()])
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 24000:
		await physics_frame
		if main.game == null:
			printerr("LAN_CLIENT_TEST_FAIL client session closed unexpectedly: %s" % main.menu.error_label.text)
			quit(1)
			return
		if game.local_id > 0 and game.client_phase == Rules.Phase.PLAYING and game.client_states.has(1) and game.client_states.has(game.local_id):
			var local: PlayerState = game.client_states[game.local_id]
			if local.score == 0 and local.weapon.equip_remaining <= 0.0:
				_aim_and_fire()
			else:
				game.set_automation_input({"x": 0.0, "y": 0.0, "yaw": game.local_yaw, "pitch": game.local_pitch, "fire": false, "reload": false})
			if (
				local.score >= 1 and local.deaths >= 1
				and shots >= 8 and hits >= 8 and kills >= 2
				and invalid_hit_events == 0
			):
				var pass_format := (
					"LAN_CLIENT_TEST_PASS peer=%d score=%d deaths=%d shots=%d hits=%d "
					+ "kills=%d invalid_hits=%d weapon=%s ammo=%d"
				)
				print(pass_format % [
					game.local_id, local.score, local.deaths, shots, hits, kills,
					invalid_hit_events, local.active_weapon_id, local.weapon.ammo,
				])
				await create_timer(0.35).timeout
				quit(0)
				return
	var fail_format := (
		"LAN_CLIENT_TEST_FAIL timeout peer=%d states=%d phase=%d shots=%d hits=%d "
		+ "kills=%d invalid_hits=%d status=%s"
	)
	printerr(fail_format % [
		game.local_id, game.client_states.size(), game.client_phase, shots, hits, kills,
		invalid_hit_events, game.status_text,
	])
	quit(1)

func _aim_and_fire() -> void:
	var local: PlayerState = game.client_states[game.local_id]
	var host: PlayerState = game.client_states[1]
	var offset := host.position - local.position
	if offset.length() < 0.01:
		return
	var direction := offset.normalized()
	var yaw := atan2(-direction.x, -direction.z)
	var pitch := atan2(direction.y, Vector2(direction.x, direction.z).length())
	# Ordinary local input is serialised by RiftGame and sent through submit_input.
	# This driver never calls host damage methods or injects authoritative state.
	game.set_automation_input({
		"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": pitch,
		"fire": true, "reload": false,
		"aim_point": host.position + Vector3(0.0, 1.0, 0.0),
	})

func _on_combat_event(event: Dictionary) -> void:
	match event.get("type"):
		"shot":
			shots += 1
		"hit":
			hits += 1
			var damage := float(event.get("damage", -1.0))
			if damage <= 0.0 or damage > Catalog.ar7.damage or str(event.get("weapon", "")) != "ar7":
				invalid_hit_events += 1
		"kill":
			kills += 1
