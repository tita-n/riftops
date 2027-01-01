extends SceneTree
## Independent process 1: measure authoritative remote movement over real ENet.

const Rules = preload("res://scripts/core/match_rules.gd")
const Motor = preload("res://scripts/game/character_motor.gd")
var main: Variant
var game: Variant
var verified: bool = false

func _initialize() -> void:
	create_timer(25.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("LAN_MOVEMENT_HOST_WATCHDOG timeout")
	quit(2)

func _run() -> void:
	var port := int(OS.get_environment("RIFT_TEST_PORT"))
	if port == 0:
		port = 46757
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.menu.callsign_edit.text = "MOVE_HOST"
	main.menu.primary_option.select(0)
	main.menu.port_edit.value = port
	main.menu.host_button.pressed.emit()
	game = main.game
	if game == null:
		printerr("LAN_MOVEMENT_HOST_FAIL session did not start")
		quit(1)
		return
	var remote_id := 0
	var start := Vector3.ZERO
	var have_start := false
	var maximum_height := 0.0
	var maximum_travel := 0.0
	var sprint_seen := false
	var jump_seen := false
	var crouch_seen := false
	var neutral_frames := 0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 20000:
		await physics_frame
		if remote_id == 0:
			for id in game.rules.players:
				if int(id) != 1:
					remote_id = int(id)
					break
			continue
		if not game.rules.players.has(remote_id):
			if verified:
				quit(0)
				return
			printerr("LAN_MOVEMENT_HOST_FAIL peer left before verification")
			quit(1)
			return
		var remote: PlayerState = game.rules.players[remote_id]
		if game.rules.phase != Rules.Phase.PLAYING:
			continue
		if not have_start:
			start = remote.position
			maximum_height = start.y
			have_start = true
		var offset := remote.position - start
		offset.y = 0.0
		maximum_travel = maxf(maximum_travel, offset.length())
		maximum_height = maxf(maximum_height, remote.position.y)
		if (remote.motor_flags & Motor.STATE_SPRINTING) != 0:
			sprint_seen = true
		if (remote.motor_flags & Motor.STATE_AIRBORNE) != 0:
			jump_seen = true
		if (remote.motor_flags & Motor.STATE_CROUCHING) != 0:
			crouch_seen = true
		var active := remote.motor_flags & (Motor.STATE_SPRINTING | Motor.STATE_AIRBORNE | Motor.STATE_CROUCHING)
		neutral_frames = neutral_frames + 1 if active == 0 else 0
		if not verified and sprint_seen and jump_seen and crouch_seen and neutral_frames >= 5:
			var height := maximum_height - start.y
			verified = maximum_travel > 2.0 and height > 0.5
			if verified:
				print("LAN_MOVEMENT_HOST_PASS peer=%d travel=%.4f jump_height=%.4f sprint=%s jump=%s crouch=%s position=%s" % [remote_id, maximum_travel, height, str(sprint_seen), str(jump_seen), str(crouch_seen), str(remote.position)])
				# Leave time for the client to measure its final reconciliation error.
				await create_timer(2.0).timeout
				quit(0)
				return
			else:
				printerr("LAN_MOVEMENT_HOST_FAIL insufficient travel=%.4f height=%.4f" % [maximum_travel, height])
				quit(1)
				return
	printerr("LAN_MOVEMENT_HOST_FAIL timeout travel=%.4f height=%.4f sprint=%s jump=%s crouch=%s neutral=%d" % [maximum_travel, maximum_height - start.y, str(sprint_seen), str(jump_seen), str(crouch_seen), neutral_frames])
	quit(1)
