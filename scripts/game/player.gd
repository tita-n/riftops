class_name RiftPlayer
extends CharacterBody3D
## Shared host/client operative controller and third-person presentation.
## RiftCharacterMotor owns movement rules; this body owns collision and move_and_slide.

const OperatorPresentation = preload("res://scripts/game/operator_presentation.gd")
const Motor = preload("res://scripts/game/character_motor.gd")
const Protocol = preload("res://scripts/core/protocol.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.25
const CAPSULE_RADIUS: float = 0.42
const CAMERA_FOCUS_DISTANCE: float = 10.0
const HIP_SHOULDER_OFFSET: float = 0.95
const AIM_SHOULDER_OFFSET: float = 1.15

var player_id: int = -1
var callsign: String = "OPERATIVE"
var is_local: bool = false
var accent: Color = Color("20e3d4")
var aim_yaw: float = 0.0
var aim_pitch: float = 0.0
var active_weapon_id: StringName = Catalog.DEFAULT_WEAPON
var network_interpolation: bool = false
var target_position: Vector3 = Vector3.ZERO
var target_yaw: float = 0.0
var target_pitch: float = 0.0
var motor: RiftCharacterMotor = Motor.new()
var motor_flags: int = 0

var visual_root: Node3D
var weapon_pivot: Node3D
var muzzle: Marker3D
var muzzle_flash: MeshInstance3D
var operator_presentation: RiftOperatorPresentation
var camera_rig: SpringArm3D
var camera_motion: Node3D
var camera: Camera3D
var name_label: Label3D
var shield: MeshInstance3D
var collision: CollisionShape3D
var _visor_mat: StandardMaterial3D
var _shield_mat: StandardMaterial3D
var _recoil: float = 0.0
var _flash_remaining: float = 0.0
var _walk_time: float = 0.0
var _shake_time: float = 0.0
var _alive: bool = true
var _protected: bool = false
var _last_label: String = ""
var _previous_health: float = 100.0
var _was_reloading: bool = false
var _using_imported_presentation: bool = false

func configure(id: int, display_name: String, local: bool, color: Color) -> void:
	player_id = id
	callsign = display_name
	is_local = local
	accent = color

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(46.0)
	safe_margin = 0.02
	_build_collision()
	_build_model()
	_build_operator_presentation()
	_build_camera()
	set_aim(aim_yaw, aim_pitch)
	set_alive(true)

func _build_collision() -> void:
	collision = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = STAND_HEIGHT
	collision.shape = capsule
	collision.position.y = STAND_HEIGHT * 0.5
	add_child(collision)

func _build_model() -> void:
	visual_root = Node3D.new()
	visual_root.name = "OperativeMesh"
	add_child(visual_root)
	var armor := _material(Color("1b2b3d"), 0.55, 0.42)
	var armor_light := _material(accent.darkened(0.45), 0.45, 0.38)
	var dark := _material(Color("070d16"), 0.7, 0.3)
	_visor_mat = _emissive(accent, 2.2)
	for x in [-0.21, 0.21]:
		_mesh(visual_root, _capsule(0.13, 0.68), dark, Vector3(x, 0.39, 0))
		_mesh(visual_root, _box_mesh(Vector3(0.28, 0.18, 0.42)), armor, Vector3(x, 0.10, -0.07))
	_mesh(visual_root, _box_mesh(Vector3(0.82, 0.72, 0.44)), armor, Vector3(0, 1.12, 0))
	_mesh(visual_root, _box_mesh(Vector3(0.58, 0.34, 0.08)), armor_light, Vector3(0, 1.18, -0.25))
	_mesh(visual_root, _box_mesh(Vector3(0.26, 0.08, 0.035)), _visor_mat, Vector3(0, 1.20, -0.30))
	for x in [-0.49, 0.49]:
		_mesh(visual_root, _sphere(0.20), armor_light, Vector3(x, 1.37, 0))
	_mesh(visual_root, _capsule(0.10, 0.28), dark, Vector3(0, 1.48, 0))
	_mesh(visual_root, _sphere(0.27), armor, Vector3(0, 1.70, 0))
	_mesh(visual_root, _box_mesh(Vector3(0.40, 0.13, 0.08)), _visor_mat, Vector3(0, 1.72, -0.245))
	weapon_pivot = Node3D.new()
	weapon_pivot.name = "WeaponPivot"
	weapon_pivot.position = Vector3(0.34, 1.27, -0.12)
	visual_root.add_child(weapon_pivot)
	_mesh(weapon_pivot, _box_mesh(Vector3(0.18, 0.20, 0.72)), dark, Vector3(0, 0, -0.35))
	_mesh(weapon_pivot, _box_mesh(Vector3(0.10, 0.10, 0.48)), armor_light, Vector3(0, 0.02, -0.78))
	_mesh(weapon_pivot, _box_mesh(Vector3(0.12, 0.28, 0.16)), armor, Vector3(0, -0.20, -0.20))
	_mesh(weapon_pivot, _box_mesh(Vector3(0.035, 0.055, 0.26)), _visor_mat, Vector3(0.10, 0.06, -0.38))
	muzzle = Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0.02, -1.04)
	weapon_pivot.add_child(muzzle)
	muzzle_flash = _mesh(muzzle, _sphere(0.09), _emissive(Color("fff2a8"), 4.0), Vector3.ZERO)
	muzzle_flash.visible = false
	name_label = Label3D.new()
	name_label.name = "Callsign"
	name_label.position = Vector3(0, 2.18, 0)
	name_label.font_size = 42
	name_label.pixel_size = 0.005
	name_label.outline_size = 7
	name_label.modulate = accent.lightened(0.35)
	name_label.outline_modulate = Color("050a14")
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.no_depth_test = false
	add_child(name_label)
	_shield_mat = _emissive(accent, 0.8)
	_shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_mat.albedo_color = Color(accent, 0.10)
	_shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shield = _mesh(self, _sphere(0.78), _shield_mat, Vector3(0, 0.95, 0))
	shield.scale = Vector3(1.0, 1.25, 1.0)
	shield.visible = false
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_operator_presentation() -> void:
	operator_presentation = OperatorPresentation.new()
	operator_presentation.name = "KestrelPresentation"
	operator_presentation.configure("alpha" if player_id == 1 else "beta")
	add_child(operator_presentation)
	_using_imported_presentation = is_instance_valid(operator_presentation.model) and is_instance_valid(operator_presentation.animation_player)
	visual_root.visible = not _using_imported_presentation
	if is_instance_valid(muzzle_flash):
		muzzle_flash.visible = false

func _build_camera() -> void:
	camera_rig = SpringArm3D.new()
	camera_rig.name = "ThirdPersonCamera"
	camera_rig.position = Vector3(HIP_SHOULDER_OFFSET, 1.50, 0)
	camera_rig.spring_length = 4.6
	camera_rig.margin = 0.22
	camera_rig.collision_mask = 1
	add_child(camera_rig)
	# SpringArm positions its direct children. Keep shake on a nested camera so
	# writing a local shake offset cannot reset the arm's collision-driven Z.
	camera_motion = Node3D.new()
	camera_motion.name = "CameraMotion"
	camera_rig.add_child(camera_motion)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 72.0
	camera.near = 0.08
	camera.far = 140.0
	camera.current = is_local
	camera_motion.add_child(camera)

func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat

func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var mat := _material(color.darkened(0.35), 0.25, 0.35)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat

func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return mesh

func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh

func _mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance

func set_aim(yaw: float, pitch: float) -> void:
	aim_yaw = wrapf(yaw, -PI, PI)
	aim_pitch = clampf(pitch, Protocol.MIN_PITCH, Protocol.MAX_PITCH)
	rotation.y = aim_yaw
	if is_instance_valid(camera_rig):
		camera_rig.rotation.x = aim_pitch
	if is_instance_valid(weapon_pivot):
		weapon_pivot.rotation.x = aim_pitch

func set_network_target(position_value: Vector3, yaw: float, pitch: float) -> void:
	target_position = position_value
	target_yaw = wrapf(yaw, -PI, PI)
	target_pitch = clampf(pitch, Protocol.MIN_PITCH, Protocol.MAX_PITCH)
	network_interpolation = true
	if global_position.distance_to(target_position) > 5.0:
		global_position = target_position
		set_aim(target_yaw, target_pitch)

func apply_motor_state(flags: int, remaining: float, cooldown: float) -> void:
	var was_crouching := motor.crouching
	motor.restore(flags, remaining, cooldown)
	motor_flags = flags
	if was_crouching != motor.crouching:
		_update_collision_stance()

func set_state_visual(state: PlayerState) -> void:
	active_weapon_id = state.active_weapon_id
	if is_instance_valid(muzzle):
		muzzle.position = state.weapon.definition.muzzle_offset
	set_alive(state.alive)
	set_protected(state.spawn_protection > 0.0 and state.alive)
	if network_interpolation:
		apply_motor_state(state.motor_flags, state.slide_remaining, state.slide_cooldown)
	if is_instance_valid(operator_presentation):
		if state.health < _previous_health and state.alive:
			operator_presentation.play_hit()
		_previous_health = state.health
		if state.weapon.reload_remaining > 0.0 and not _was_reloading:
			operator_presentation.play_reload()
		_was_reloading = state.weapon.reload_remaining > 0.0
	var label_text := "%s  %d HP" % [state.callsign, ceili(state.health)]
	if not state.alive:
		label_text = "%s  DOWN %.1f" % [state.callsign, state.respawn_remaining]
	if label_text != _last_label:
		_last_label = label_text
		if is_instance_valid(name_label):
			name_label.text = label_text

func set_alive(value: bool) -> void:
	_alive = value
	if not value:
		motor.reset()
		motor_flags = 0
	if is_instance_valid(visual_root):
		visual_root.visible = value and not _using_imported_presentation
	if is_instance_valid(operator_presentation):
		operator_presentation.set_alive(value)
	if is_instance_valid(name_label):
		name_label.visible = value and not is_local
	if is_instance_valid(collision):
		collision.set_deferred("disabled", not value)
	if not value:
		set_protected(false)

func set_protected(value: bool) -> void:
	_protected = value
	if is_instance_valid(shield):
		shield.visible = value and _alive

func teleport(at: Vector3, yaw: float = aim_yaw, pitch: float = aim_pitch) -> void:
	global_position = at
	velocity = Vector3.ZERO
	network_interpolation = false
	motor.reset()
	motor_flags = 0
	_update_collision_stance()
	set_aim(yaw, pitch)
	reset_physics_interpolation()

func can_stand() -> bool:
	if not is_inside_tree() or not is_instance_valid(collision):
		return true
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var standing := CapsuleShape3D.new()
	# Shrink the query slightly so ordinary floor/wall contact is not treated as a ceiling.
	standing.radius = CAPSULE_RADIUS - 0.02
	standing.height = STAND_HEIGHT - 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing
	query.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0, STAND_HEIGHT * 0.5, 0))
	query.collision_mask = 1
	query.exclude = [get_rid()]
	return space.intersect_shape(query, 1).is_empty()

func _update_collision_stance() -> void:
	if not is_instance_valid(collision):
		return
	var capsule := collision.shape as CapsuleShape3D
	if capsule == null:
		return
	var height := CROUCH_HEIGHT if motor.crouching else STAND_HEIGHT
	capsule.height = height
	collision.position.y = height * 0.5

func move_with_input(move: Vector2, yaw: float, delta: float, can_move: bool, input: Dictionary = {}) -> void:
	set_aim(yaw, aim_pitch)
	var bounded := move.limit_length(1.0)
	var local_direction := Vector3(bounded.x, 0.0, bounded.y)
	var world_direction := global_transform.basis * local_direction
	world_direction.y = 0.0
	if world_direction.length_squared() > 1.0:
		world_direction = world_direction.normalized()
	var was_crouching := motor.crouching
	var stand_allowed := can_stand() if motor.crouching else true
	velocity = motor.plan(world_direction, velocity, is_on_floor(), delta, can_move and _alive,
		int(input.get("flags", 0)), int(input.get("edges", 0)), stand_allowed)
	if was_crouching != motor.crouching:
		_update_collision_stance()
	move_and_slide()
	motor.after_move(is_on_floor())
	motor_flags = motor.snapshot_flags(is_on_floor())

func get_aim_direction() -> Vector3:
	var horizontal := cos(aim_pitch)
	return Vector3(-sin(aim_yaw) * horizontal, sin(aim_pitch), -cos(aim_yaw) * horizontal).normalized()

func get_authoritative_muzzle_position(weapon_id: StringName = Catalog.DEFAULT_WEAPON) -> Vector3:
	## Derived only from the host-owned body transform, aim and immutable definition.
	## Cosmetic recoil, walk bob, imported art and remote transforms cannot move it.
	var definition: RiftWeaponDefinition = Catalog.get_definition(weapon_id)
	if definition == null:
		definition = Catalog.default_definition()
	var pivot_offset := Vector3(0.34, 1.27, -0.12)
	var pitch_basis := Basis.from_euler(Vector3(aim_pitch, 0.0, 0.0))
	return global_transform * (pivot_offset + pitch_basis * definition.muzzle_offset)

func get_muzzle_position() -> Vector3:
	return get_authoritative_muzzle_position(active_weapon_id)

func get_camera_aim_point(max_range: float) -> Vector3:
	## Stage one: the actual camera ray chooses a point. Stage two is performed by
	## the host from its own muzzle; this function never chooses a hitscan origin.
	var fallback := get_authoritative_muzzle_position(active_weapon_id) \
		+ get_aim_direction() * max_range
	if not is_instance_valid(camera) or not camera.is_inside_tree():
		return fallback
	var space := get_world_3d().direct_space_state
	if space == null:
		return fallback
	var origin := camera.global_position
	var endpoint := origin - camera.global_basis.z * max_range
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint, 3)
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var result := space.intersect_ray(query)
	return result.get("position", endpoint) if not result.is_empty() else endpoint

func get_visual_muzzle_position() -> Vector3:
	if is_instance_valid(operator_presentation):
		return operator_presentation.get_muzzle_position(get_muzzle_position())
	return get_muzzle_position()

func play_shot() -> void:
	_recoil = 1.0
	_flash_remaining = 0.045
	if is_instance_valid(operator_presentation):
		operator_presentation.play_shot()
	if is_instance_valid(muzzle_flash):
		muzzle_flash.visible = not _using_imported_presentation

func _process(delta: float) -> void:
	if network_interpolation:
		var weight := 1.0 - exp(-14.0 * delta)
		global_position = global_position.lerp(target_position, weight)
		set_aim(lerp_angle(aim_yaw, target_yaw, weight), lerpf(aim_pitch, target_pitch, weight))
	_recoil = maxf(0.0, _recoil - delta * 9.0)
	_flash_remaining = maxf(0.0, _flash_remaining - delta)
	_shake_time += delta * 38.0
	if is_instance_valid(muzzle_flash):
		muzzle_flash.visible = _flash_remaining > 0.0 and _alive and not _using_imported_presentation
	if is_instance_valid(weapon_pivot):
		weapon_pivot.position.z = -0.12 + _recoil * 0.09
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var speed_ratio := clampf(planar_speed / Motor.NORMAL_SPEED, 0.0, 1.0)
	_walk_time += delta * speed_ratio
	if is_instance_valid(visual_root):
		visual_root.position.y = sin(_walk_time * 11.0) * 0.025 * speed_ratio
		visual_root.visible = _alive and not _using_imported_presentation
	if is_instance_valid(operator_presentation):
		operator_presentation.update_locomotion(speed_ratio, motor.sprinting, motor.aiming,
			motor.crouching, motor.sliding, not is_on_floor() and _alive)
	_update_camera(delta)
	if is_instance_valid(name_label):
		name_label.position.y = lerpf(name_label.position.y, 1.60 if motor.crouching else 2.18, 1.0 - exp(-12.0 * delta))
	if is_instance_valid(shield) and shield.visible:
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.035
		shield.scale = Vector3(pulse, 1.25 * pulse, pulse)

func _update_camera(delta: float) -> void:
	if not is_instance_valid(camera_rig) or not is_instance_valid(camera):
		return
	var weight := 1.0 - exp(-10.0 * delta)
	var shoulder := AIM_SHOULDER_OFFSET if motor.aiming else HIP_SHOULDER_OFFSET
	var height := 1.18 if motor.crouching else 1.50
	camera_rig.position = camera_rig.position.lerp(Vector3(shoulder, height, 0), weight)
	camera_rig.spring_length = lerpf(camera_rig.spring_length, 2.8 if motor.aiming else 4.6, weight)
	camera.fov = lerpf(camera.fov, 58.0 if motor.aiming else 72.0, weight)
	var shake := _recoil * (0.006 if motor.aiming else 0.012)
	camera.position = Vector3(sin(_shake_time * 1.7) * shake, cos(_shake_time) * shake, 0.0)
	# Converge only the presentation camera on the existing authoritative aim
	# line. This keeps the shoulder-mounted operative from covering the target;
	# hitscan direction and network authority still come from PlayerState.
	var focus_position := global_position + Vector3(0.0, 1.25, 0.0) + get_aim_direction() * CAMERA_FOCUS_DISTANCE
	camera.look_at(focus_position, Vector3.UP)
