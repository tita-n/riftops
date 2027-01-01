extends SceneTree
## Real CharacterBody3D verification for P1.3 speeds, jump, stance collision and slide.

const Rules = preload("res://scripts/core/match_rules.gd")
const Protocol = preload("res://scripts/core/protocol.gd")
const Motor = preload("res://scripts/game/character_motor.gd")
const ConfigScript = preload("res://scripts/autoload/game_config.gd")
const DT: float = 1.0 / 60.0

var game: Variant
var failures: int = 0
var evidence: Dictionary = {}

func _initialize() -> void:
	create_timer(60.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("MOTOR_SMOKE_WATCHDOG timeout")
	quit(2)

func _run() -> void:
	var config: Variant = root.get_node("GameConfig")
	config.session_mode = ConfigScript.SessionMode.SOLO
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.rules.countdown_left = 0.05
	for index in range(90):
		await physics_frame
		if game.rules.phase == Rules.Phase.PLAYING:
			break
	_check(game.rules.phase == Rules.Phase.PLAYING, "motor scene reaches live play")
	game.rules.players[2].is_bot = false
	game.remote_inputs[2] = {}
	await _measure_speed(0, Motor.NORMAL_SPEED, "run")
	await _measure_speed(Protocol.ACTION_SPRINT, Motor.SPRINT_SPEED, "sprint")
	await _measure_speed(Protocol.ACTION_AIM | Protocol.ACTION_SPRINT, Motor.AIM_SPEED, "aim")
	await _measure_speed(Protocol.ACTION_CROUCH, Motor.CROUCH_SPEED, "crouch")
	await _measure_jump()
	await _measure_slide()
	await _measure_ceiling()
	await _measure_camera()
	print("MOTOR_SMOKE_EVIDENCE run=%s sprint=%s aim=%s crouch=%s jump_m=%s slide_initial_duration_cooldown=%s ceiling=%s camera=%s result=%s failures=%d" % [
		evidence.get("run", "missing"), evidence.get("sprint", "missing"), evidence.get("aim", "missing"),
		evidence.get("crouch", "missing"), evidence.get("jump", "missing"), evidence.get("slide", "missing"),
		evidence.get("ceiling", "missing"), evidence.get("camera", "missing"), "PASS" if failures == 0 else "FAIL", failures])
	print("MOTOR_SMOKE_RESULT %s failures=%d" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)

func _yaw_to_center(at: Vector3) -> float:
	var direction := Vector3(0, 0, 0) - at
	direction.y = 0.0
	direction = direction.normalized()
	return atan2(-direction.x, -direction.z)

func _place_local() -> float:
	# Opposite the solo bot's farthest spawn (13,13); the old (15,15) lane
	# correctly collided with that player after roughly two metres.
	var at := Vector3(15, 0.05, -15)
	var yaw := _yaw_to_center(at)
	var state: PlayerState = game.rules.players[1]
	state.position = at
	state.yaw = yaw
	state.pitch = 0.0
	state.motor_flags = 0
	state.slide_remaining = 0.0
	state.slide_cooldown = 0.0
	game._sync_authority_nodes(true)
	return yaw

func _automation(yaw: float, flags: int = 0, moving: bool = true) -> Dictionary:
	return {
		"x": 0.0, "y": -1.0 if moving else 0.0, "yaw": yaw, "pitch": 0.0,
		"fire": false, "reload": false,
		"sprint": (flags & Protocol.ACTION_SPRINT) != 0,
		"crouch": (flags & Protocol.ACTION_CROUCH) != 0,
		"aim": (flags & Protocol.ACTION_AIM) != 0,
	}

func _measure_speed(flags: int, target: float, expected_clip: String) -> void:
	var yaw := _place_local()
	game.set_automation_input(_automation(yaw, flags))
	for index in range(45):
		await physics_frame
	var node: RiftPlayer = game.player_nodes[1]
	var start := node.global_position
	for index in range(30):
		await physics_frame
	var displacement := node.global_position - start
	displacement.y = 0.0
	var measured := displacement.length() / (30.0 * DT)
	var instantaneous := Vector2(node.velocity.x, node.velocity.z).length()
	var context := _context(node)
	_check(absf(measured - target) < 0.20, "%s measured displacement speed %.3f target %.3f %s" % [expected_clip, measured, target, context])
	_check(absf(instantaneous - target) < 0.05, "%s instantaneous speed %.3f %s" % [expected_clip, instantaneous, context])
	_check(node.operator_presentation.base_clip == expected_clip, "%s drives imported animation (got %s) %s" % [expected_clip, node.operator_presentation.base_clip, context])
	evidence[expected_clip] = "%.4f/%.4f" % [measured, instantaneous]
	print("MOTOR_SPEED clip=%s measured=%.4f instantaneous=%.4f target=%.4f" % [expected_clip, measured, instantaneous, target])

func _measure_jump() -> void:
	var yaw := _place_local()
	game.set_automation_input(_automation(yaw, 0, false))
	for index in range(6):
		await physics_frame
	var node: RiftPlayer = game.player_nodes[1]
	var start_y := node.global_position.y
	var packet := _automation(yaw, 0, false)
	packet["jump"] = true
	game.set_automation_input(packet)
	await physics_frame
	await physics_frame
	packet["jump"] = false
	game.set_automation_input(packet)
	var maximum := start_y
	for index in range(120):
		await physics_frame
		maximum = maxf(maximum, node.global_position.y)
		if index > 15 and node.is_on_floor():
			break
	var height := maximum - start_y
	_check(height > 0.95 and height < 1.20, "real jump height %.4f m is approximately 1.1 m" % height)
	_check(node.is_on_floor(), "real jump lands back on floor")
	evidence["jump"] = "%.4f" % height
	print("MOTOR_JUMP height=%.4f landed=%s" % [height, str(node.is_on_floor())])

func _measure_slide() -> void:
	var yaw := _place_local()
	var packet := _automation(yaw, Protocol.ACTION_SPRINT)
	game.set_automation_input(packet)
	for index in range(35):
		await physics_frame
	var node: RiftPlayer = game.player_nodes[1]
	packet["slide"] = true
	game.set_automation_input(packet)
	var initial_speed := 0.0
	var slide_frames := 0
	for index in range(2):
		await physics_frame
		if node.motor.sliding:
			slide_frames += 1
			initial_speed = maxf(initial_speed, Vector2(node.velocity.x, node.velocity.z).length())
	packet["slide"] = false
	game.set_automation_input(packet)
	_check(node.motor.sliding, "real slide enters sliding state")
	_check(initial_speed > 7.4 and initial_speed <= 8.05, "real slide initial speed %.4f m/s %s" % [initial_speed, _context(node)])
	var capsule := node.collision.shape as CapsuleShape3D
	_check(node.motor.crouching and is_equal_approx(capsule.height, RiftPlayer.CROUCH_HEIGHT), "real slide shortens collision capsule")
	while node.motor.sliding and slide_frames < 60:
		await physics_frame
		slide_frames += 1
	var duration := slide_frames * DT
	_check(duration > 0.45 and duration < 0.75, "real slide duration %.4f s" % duration)
	_check(node.motor.slide_cooldown > 1.0, "real slide starts post-slide cooldown")
	evidence["slide"] = "%.4f/%.4f/%.4f" % [initial_speed, duration, node.motor.slide_cooldown]
	print("MOTOR_SLIDE initial=%.4f duration=%.4f cooldown=%.4f" % [initial_speed, duration, node.motor.slide_cooldown])

func _measure_ceiling() -> void:
	var failures_before := failures
	var yaw := _place_local()
	var packet := _automation(yaw, Protocol.ACTION_CROUCH, false)
	game.set_automation_input(packet)
	for index in range(8):
		await physics_frame
	var node: RiftPlayer = game.player_nodes[1]
	var capsule := node.collision.shape as CapsuleShape3D
	_check(node.motor.crouching and is_equal_approx(capsule.height, RiftPlayer.CROUCH_HEIGHT), "crouch shortens real collision capsule")
	var ceiling := StaticBody3D.new()
	ceiling.collision_layer = 1
	ceiling.collision_mask = 0
	ceiling.position = node.global_position + Vector3(0, 1.50, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 0.30, 3)
	shape.shape = box
	ceiling.add_child(shape)
	game.arena.add_child(ceiling)
	await physics_frame
	await physics_frame
	packet["crouch"] = false
	game.set_automation_input(packet)
	for index in range(10):
		await physics_frame
	_check(node.motor.crouching and not node.can_stand(), "low ceiling keeps player crouched")
	_check(is_equal_approx(capsule.height, RiftPlayer.CROUCH_HEIGHT), "blocked standing retains short capsule")
	ceiling.queue_free()
	await physics_frame
	await physics_frame
	for index in range(10):
		await physics_frame
	_check(not node.motor.crouching and node.can_stand(), "removing ceiling permits standing")
	_check(is_equal_approx(capsule.height, RiftPlayer.STAND_HEIGHT), "standing restores full capsule")
	evidence["ceiling"] = "PASS" if failures == failures_before else "FAIL"

func _measure_camera() -> void:
	var failures_before := failures
	var yaw := _place_local()
	game.set_automation_input(_automation(yaw, Protocol.ACTION_AIM, false))
	for index in range(35):
		await physics_frame
	var node: RiftPlayer = game.player_nodes[1]
	_check(node.camera_rig.position.x > 0.75, "aim camera moves to shoulder offset %.3f" % node.camera_rig.position.x)
	_check(absf(node.camera_rig.spring_length - 2.8) < 0.08, "aim camera shortens spring to %.3f" % node.camera_rig.spring_length)
	_check(absf(node.camera.fov - 58.0) < 0.2, "aim camera narrows FOV to %.3f" % node.camera.fov)
	# An unobstructed arm must actually extend its nested camera, not merely
	# report a spring length while per-frame shake resets the camera to its origin.
	var state: PlayerState = game.rules.players[1]
	state.position = Vector3(9, 0.05, 4)
	state.yaw = 0.0
	state.pitch = 0.0
	var target_state: PlayerState = game.rules.players[2]
	target_state.position = Vector3(9, 0.05, -4)
	target_state.yaw = PI
	target_state.pitch = 0.0
	game._sync_authority_nodes(true)
	game.set_automation_input(_automation(0.0, 0, false))
	for index in range(20):
		await physics_frame
	var open_distance := node.camera.global_position.distance_to(node.camera_rig.global_position)
	_check(node.camera_rig.get_hit_length() > 4.0 and open_distance > 3.5,
		"open SpringArm extends camera distance=%.4f hit=%.4f" % [open_distance, node.camera_rig.get_hit_length()])
	var target_node: RiftPlayer = game.player_nodes[2]
	var local_screen := node.camera.unproject_position(node.global_position + Vector3(0, 1.2, 0))
	var target_screen := node.camera.unproject_position(target_node.global_position + Vector3(0, 1.2, 0))
	var screen_center := node.get_viewport().get_visible_rect().size * 0.5
	var screen_separation := absf(target_screen.x - local_screen.x)
	_check(screen_separation > 50.0,
		"shoulder/focus camera separates operative and target by %.2f px" % screen_separation)
	var target_error := target_screen.distance_to(screen_center)
	_check(target_error < 20.0,
		"camera focus places lane target near crosshair local=%s target=%s center=%s" % [local_screen, target_screen, screen_center])
	# Face north with the south wall directly behind the third-person spring.
	state.position = Vector3(0, 0.05, 17)
	state.yaw = 0.0
	state.pitch = 0.0
	game._sync_authority_nodes(true)
	game.set_automation_input(_automation(0.0, 0, false))
	for index in range(20):
		await physics_frame
	_check(node.camera.global_position.z < 17.95, "SpringArm wall collision keeps camera at z=%.4f" % node.camera.global_position.z)
	_check(node.camera_rig.get_hit_length() < 4.5, "SpringArm reports shortened wall hit length %.4f" % node.camera_rig.get_hit_length())
	var wall_distance := node.camera.global_position.distance_to(node.camera_rig.global_position)
	_check(wall_distance > 0.25 and wall_distance < 4.5,
		"wall-shortened SpringArm retains positive camera distance=%.4f" % wall_distance)
	var camera_result := "PASS" if failures == failures_before else "FAIL"
	evidence["camera"] = "%s(open=%.3f,wall=%.3f,sep=%.2f,target=%.2f)" % [camera_result, open_distance, wall_distance, screen_separation, target_error]

func _context(node: RiftPlayer) -> String:
	var state: PlayerState = game.rules.players[1]
	return "pos=%s state_pos=%s vel=%s phase=%d alive=%s/%s menu=%s move=%s flags=%d/%d floor=%s disabled=%s" % [
		str(node.global_position), str(state.position), str(node.velocity), game.rules.phase,
		str(state.alive), str(node._alive), str(game.hud.is_menu_open()), str(game.local_move),
		game.local_action_flags, node.motor_flags, str(node.is_on_floor()), str(node.collision.disabled)]

func _check(condition: bool, message: String) -> void:
	if condition:
		print("MOTOR_PASS: " + message)
	else:
		failures += 1
		printerr("MOTOR_FAIL: " + message)
