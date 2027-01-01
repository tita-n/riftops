extends SceneTree
## Independent process 2: predicted sprint/turn/stop input and snapshot reconciliation.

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
		# Let the initial snapshot and equip transition settle before measuring.
		game.set_automation_input({"x": 0.0, "y": 0.0, "fire": false, "reload": false})
		for frame in range(12):
			await physics_frame
		var start_predicted := node.global_position
		var previous_authoritative := local.position
		var direction := -start_predicted
		direction.y = 0.0
		direction = direction.normalized()
		var base_yaw := atan2(-direction.x, -direction.z)
		var maximum_height := start_predicted.y
		var maximum_travel := 0.0
		var crouch_seen := false
		var route_corrections: Array[float] = []
		var one_tick_lag: Array[float] = []
		var segment_corrections: Dictionary = {"sprint": [], "turn": [], "stop": []}
		# 45 sprint frames, 30 turning frames (including jump/crouch coverage),
		# then 30 stopped frames. Every frame contributes a correction sample.
		for frame in range(105):
			var segment := "sprint" if frame < 45 else ("turn" if frame < 75 else "stop")
			var yaw := base_yaw
			if frame >= 45 and frame < 75:
				yaw += maxf(0.0, float(frame - 45)) * 0.035
			var packet := {
				"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": 0.0,
				"fire": false, "reload": false,
			}
			if frame < 75:
				packet["y"] = -1.0
				packet["sprint"] = true
				packet["jump"] = frame >= 20 and frame < 23
				packet["crouch"] = frame >= 60 and frame < 75
			game.set_automation_input(packet)
			await physics_frame
			var correction := node.global_position.distance_to(local.position)
			route_corrections.append(correction)
			segment_corrections[segment].append(correction)
			# This is a one-physics-frame lag proxy: compare the current predicted
			# position with the previous frame's latest authoritative snapshot.
			one_tick_lag.append(node.global_position.distance_to(previous_authoritative))
			previous_authoritative = local.position
			maximum_height = maxf(maximum_height, node.global_position.y)
			var offset := node.global_position - start_predicted
			offset.y = 0.0
			maximum_travel = maxf(maximum_travel, offset.length())
			crouch_seen = crouch_seen or node.motor.crouching
		game.set_automation_input({
			"x": 0.0, "y": 0.0, "yaw": base_yaw, "pitch": 0.0,
			"fire": false, "reload": false,
		})
		for frame in range(12):
			await physics_frame
		var height := maximum_height - start_predicted.y
		var final_correction := node.global_position.distance_to(local.position)
		var stats := _summarize(route_corrections)
		var lag_stats := _summarize(one_tick_lag)
		var passed: bool = (
			maximum_travel > 2.0 and height > 0.5
			and crouch_seen and final_correction < 0.75
		)
		if passed:
			var pass_format := (
				"LAN_MOVEMENT_CLIENT_PASS peer=%d predicted_travel=%.4f "
				+ "predicted_jump=%.4f crouch=%s correction=%.4f median=%.4f "
				+ "p95=%.4f max=%.4f one_tick_median=%.4f one_tick_p95=%.4f "
				+ "one_tick_max=%.4f samples=%d authoritative_position=%s "
				+ "predicted_position=%s"
			)
			print(pass_format % [
				game.local_id, maximum_travel, height, str(crouch_seen), final_correction,
				float(stats["median"]), float(stats["p95"]), float(stats["max"]),
				float(lag_stats["median"]), float(lag_stats["p95"]), float(lag_stats["max"]),
				route_corrections.size(), str(local.position), str(node.global_position),
			])
			for segment in ["sprint", "turn", "stop"]:
				var values: Array = segment_corrections[segment]
				var segment_stats := _summarize(values)
				print("LAN_MOVEMENT_SEGMENT segment=%s median=%.4f p95=%.4f max=%.4f samples=%d" % [
					segment, float(segment_stats["median"]), float(segment_stats["p95"]),
					float(segment_stats["max"]), values.size(),
				])
			await create_timer(0.5).timeout
			quit(0)
		else:
			var fail_format := (
				"LAN_MOVEMENT_CLIENT_FAIL travel=%.4f height=%.4f crouch=%s "
				+ "correction=%.4f median=%.4f p95=%.4f max=%.4f"
			)
			printerr(fail_format % [
				maximum_travel, height, str(crouch_seen), final_correction,
				float(stats["median"]), float(stats["p95"]), float(stats["max"]),
			])
			quit(1)
		return
	printerr("LAN_MOVEMENT_CLIENT_FAIL timeout status=%s" % game.status_text)
	quit(1)

func _summarize(values: Array) -> Dictionary:
	if values.is_empty():
		return {"median": 0.0, "p95": 0.0, "max": 0.0}
	var ordered: Array = values.duplicate()
	ordered.sort()
	var middle := int(ordered.size() / 2)
	var median: float = (
		ordered[middle] if ordered.size() % 2 == 1
		else (ordered[middle - 1] + ordered[middle]) * 0.5
	)
	var p95_index := clampi(ceili(float(ordered.size()) * 0.95) - 1, 0, ordered.size() - 1)
	return {"median": median, "p95": ordered[p95_index], "max": ordered[-1]}
