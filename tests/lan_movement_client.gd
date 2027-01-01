extends SceneTree
## Independent process 2: ordinary predicted input, then snapshot reconciliation.

const Rules = preload("res://scripts/core/match_rules.gd")
const Motor = preload("res://scripts/game/character_motor.gd")
var main: Variant
var game: Variant

func _initialize() -> void:
	create_timer(25.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("LAN_MOVEMENT_CLIENT_WATCHDOG timeout")
	quit(2)

func _run() -> void:
	var port := int(OS.get_environment("RIFT_TEST_PORT"))
	if port == 0:
		port = 46757
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.menu.callsign_edit.text = "MOVE_CLIENT"
	main.menu.primary_option.select(0)
	main.menu.address_edit.text = "127.0.0.1"
	main.menu.port_edit.value = port
	main.menu.join_button.pressed.emit()
	game = main.game
	if game == null:
		printerr("LAN_MOVEMENT_CLIENT_FAIL session did not start")
		quit(1)
		return
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 20000:
		await physics_frame
		if game.local_id <= 0 or game.client_phase != Rules.Phase.PLAYING or not game.client_states.has(game.local_id):
			continue
		var local: PlayerState = game.client_states[game.local_id]
		var node: RiftPlayer = game.player_nodes.get(game.local_id)
		if node == null:
			continue
		var start_authoritative := local.position
		var start_predicted := node.global_position
		var direction := -start_predicted
		direction.y = 0.0
		direction = direction.normalized()
		var yaw := atan2(-direction.x, -direction.z)
		var maximum_height := start_predicted.y
		var maximum_travel := 0.0
		var crouch_seen := false
		for frame in range(90):
			var packet := {"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": 0.0, "fire": false, "reload": false}
			if frame < 60:
				packet["y"] = -1.0
				packet["sprint"] = true
				packet["jump"] = frame >= 25 and frame < 28
			elif frame < 75:
				packet["crouch"] = true
			game.set_automation_input(packet)
			await physics_frame
			maximum_height = maxf(maximum_height, node.global_position.y)
			var offset := node.global_position - start_predicted
			offset.y = 0.0
			maximum_travel = maxf(maximum_travel, offset.length())
			crouch_seen = crouch_seen or node.motor.crouching
		game.set_automation_input({"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": 0.0, "fire": false, "reload": false})
		for frame in range(12):
			await physics_frame
		var height := maximum_height - start_predicted.y
		var correction := node.global_position.distance_to(local.position)
		var passed := maximum_travel > 2.0 and height > 0.5 and crouch_seen and correction < 0.75
		if passed:
			print("LAN_MOVEMENT_CLIENT_PASS peer=%d predicted_travel=%.4f predicted_jump=%.4f crouch=%s correction=%.4f authoritative_position=%s predicted_position=%s" % [game.local_id, maximum_travel, height, str(crouch_seen), correction, str(local.position), str(node.global_position)])
			await create_timer(0.5).timeout
			quit(0)
		else:
			printerr("LAN_MOVEMENT_CLIENT_FAIL travel=%.4f height=%.4f crouch=%s correction=%.4f" % [maximum_travel, height, str(crouch_seen), correction])
			quit(1)
		return
	printerr("LAN_MOVEMENT_CLIENT_FAIL timeout status=%s" % game.status_text)
	quit(1)
