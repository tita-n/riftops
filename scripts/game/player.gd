class_name RiftPlayer
extends CharacterBody3D
## Shared host/client operative controller and third-person presentation.
## Imported Kestrel animation is presentation-only; collision and authority stay here.

const OperatorPresentation = preload("res://scripts/game/operator_presentation.gd")
const SPEED: float = 5.4
const ACCELERATION: float = 16.0
const GRAVITY: float = 18.0

var player_id: int = -1
var callsign: String = "OPERATIVE"
var is_local: bool = false
var accent: Color = Color("20e3d4")
var aim_yaw: float = 0.0
var aim_pitch: float = 0.0
var network_interpolation: bool = false
var target_position: Vector3 = Vector3.ZERO
var target_yaw: float = 0.0
var target_pitch: float = 0.0

var visual_root: Node3D
var weapon_pivot: Node3D
var muzzle: Marker3D
var muzzle_flash: MeshInstance3D
var operator_presentation: RiftOperatorPresentation
var camera_rig: SpringArm3D
var camera: Camera3D
var name_label: Label3D
var shield: MeshInstance3D
var collision: CollisionShape3D
var _visor_mat: StandardMaterial3D
var _shield_mat: StandardMaterial3D
var _recoil: float = 0.0
var _flash_remaining: float = 0.0
var _walk_time: float = 0.0
var _alive: bool = true
var _protected: bool = false
var _last_label: String = ""
var _previous_health: float = 100.0
var _was_reloading: bool = false
var _crouching_visual: bool = false
var _sliding_visual: bool = false
var _aiming_visual: bool = false
var _sprinting_visual: bool = false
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
	capsule.radius = 0.42
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.9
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
	# The original primitives remain a deterministic fallback and visual
	# reference until imported art has passed rendered/physical-device review.
	_using_imported_presentation = is_instance_valid(operator_presentation.model) and is_instance_valid(operator_presentation.animation_player)
	visual_root.visible = not _using_imported_presentation
	if is_instance_valid(muzzle_flash):
		muzzle_flash.visible = false

func _build_camera() -> void:
	camera_rig = SpringArm3D.new()
	camera_rig.name = "ThirdPersonCamera"
	camera_rig.position = Vector3(0, 1.45, 0)
	camera_rig.spring_length = 4.6
	camera_rig.margin = 0.22
	camera_rig.collision_mask = 1
	add_child(camera_rig)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 72.0
	camera.near = 0.08
	camera.far = 140.0
	camera.current = is_local
	camera_rig.add_child(camera)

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
	aim_pitch = clampf(pitch, -1.15, 1.15)
	rotation.y = aim_yaw
	if is_instance_valid(camera_rig):
		camera_rig.rotation.x = aim_pitch
	if is_instance_valid(weapon_pivot):
		weapon_pivot.rotation.x = aim_pitch

func set_network_target(position_value: Vector3, yaw: float, pitch: float) -> void:
	target_position = position_value
	target_yaw = wrapf(yaw, -PI, PI)
	target_pitch = clampf(pitch, -1.15, 1.15)
	network_interpolation = true
	if global_position.distance_to(target_position) > 5.0:
		global_position = target_position
		set_aim(target_yaw, target_pitch)

func set_state_visual(state: PlayerState) -> void:
	set_alive(state.alive)
	set_protected(state.spawn_protection > 0.0 and state.alive)
	if is_instance_valid(operator_presentation):
		if state.health < _previous_health and state.alive:
			operator_presentation.play_hit()
		_previous_health = state.health
		if state.reload_remaining > 0.0 and not _was_reloading:
			operator_presentation.play_reload()
		_was_reloading = state.reload_remaining > 0.0
	var label_text := "%s  %d HP" % [state.callsign, ceili(state.health)]
	if not state.alive:
		label_text = "%s  DOWN %.1f" % [state.callsign, state.respawn_remaining]
	if label_text != _last_label:
		_last_label = label_text
		if is_instance_valid(name_label):
			name_label.text = label_text

func set_alive(value: bool) -> void:
	_alive = value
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
	set_aim(yaw, pitch)
	reset_physics_interpolation()

func move_with_input(move: Vector2, yaw: float, delta: float, can_move: bool) -> void:
	set_aim(yaw, aim_pitch)
	if not can_move or not _alive:
		velocity = Vector3.ZERO
		return
	var bounded := move.limit_length(1.0)
	var local_direction := Vector3(bounded.x, 0.0, bounded.y)
	var world_direction := global_transform.basis * local_direction
	world_direction.y = 0.0
	if world_direction.length() > 1.0:
		world_direction = world_direction.normalized()
	var target_velocity := world_direction * SPEED
	velocity.x = move_toward(velocity.x, target_velocity.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, ACCELERATION * delta)
	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

func get_aim_direction() -> Vector3:
	var horizontal := cos(aim_pitch)
	return Vector3(-sin(aim_yaw) * horizontal, sin(aim_pitch), -cos(aim_yaw) * horizontal).normalized()

func get_muzzle_position() -> Vector3:
	# Authoritative hitscan origin remains unchanged during the art milestone.
	return muzzle.global_position if is_instance_valid(muzzle) else global_position + Vector3(0, 1.3, 0)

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
	if is_instance_valid(muzzle_flash):
		muzzle_flash.visible = _flash_remaining > 0.0 and _alive and not _using_imported_presentation
	if is_instance_valid(weapon_pivot):
		weapon_pivot.position.z = -0.12 + _recoil * 0.09
	var speed_ratio := clampf(Vector2(velocity.x, velocity.z).length() / SPEED, 0.0, 1.0)
	_walk_time += delta * speed_ratio
	if is_instance_valid(visual_root):
		visual_root.position.y = sin(_walk_time * 11.0) * 0.025 * speed_ratio
		visual_root.visible = _alive and not _using_imported_presentation
	if is_instance_valid(operator_presentation):
		operator_presentation.update_locomotion(speed_ratio, _sprinting_visual, _aiming_visual, _crouching_visual, _sliding_visual, not is_on_floor())
	if is_instance_valid(shield) and shield.visible:
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.035
		shield.scale = Vector3(pulse, 1.25 * pulse, pulse)
