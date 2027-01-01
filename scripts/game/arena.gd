class_name RiftArena
extends Node3D
## Constructs the complete collision-backed arena from lightweight primitive meshes.

var spawn_points: Array[Vector3] = [
	Vector3(-13.0, 0.05, -13.0),
	Vector3(13.0, 0.05, -13.0),
	Vector3(13.0, 0.05, 13.0),
	Vector3(-13.0, 0.05, 13.0),
]

var _floor_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _cover_mat: StandardMaterial3D
var _dark_mat: StandardMaterial3D
var _cyan_mat: StandardMaterial3D
var _orange_mat: StandardMaterial3D
var _grid_mat: StandardMaterial3D

func _ready() -> void:
	_make_materials()
	_build_environment()
	_build_arena()
	_build_cover()
	_build_spawn_pads()
	_build_skyline()

func _make_materials() -> void:
	_floor_mat = _material(Color("182536"), 0.35, 0.72)
	_wall_mat = _material(Color("101b2d"), 0.45, 0.58)
	_cover_mat = _material(Color("29415a"), 0.55, 0.42)
	_dark_mat = _material(Color("080e19"), 0.65, 0.38)
	_cyan_mat = _emissive(Color("20e3d4"), 1.8)
	_orange_mat = _emissive(Color("ff5b55"), 1.7)
	_grid_mat = _emissive(Color("1b6f78"), 0.65)

func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat

func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var mat := _material(color.darkened(0.45), 0.25, 0.4)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat

func _build_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("050a14")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("7894b8")
	environment.ambient_light_energy = 0.52
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = "KeyLight"
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_color = Color("d7ecff")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 42.0
	add_child(sun)

func _build_arena() -> void:
	_add_box(Vector3(0, -0.25, 0), Vector3(36, 0.5, 36), _floor_mat, true, "Floor")
	_add_box(Vector3(0, 1.5, -18.25), Vector3(37, 3, 0.5), _wall_mat, true, "NorthWall")
	_add_box(Vector3(0, 1.5, 18.25), Vector3(37, 3, 0.5), _wall_mat, true, "SouthWall")
	_add_box(Vector3(-18.25, 1.5, 0), Vector3(0.5, 3, 36), _wall_mat, true, "WestWall")
	_add_box(Vector3(18.25, 1.5, 0), Vector3(0.5, 3, 36), _wall_mat, true, "EastWall")

	for coordinate in range(-16, 17, 4):
		_add_box(Vector3(coordinate, 0.012, 0), Vector3(0.025, 0.018, 34), _grid_mat, false)
		_add_box(Vector3(0, 0.012, coordinate), Vector3(34, 0.018, 0.025), _grid_mat, false)

	for x in [-17.7, 17.7]:
		for z in [-17.7, 17.7]:
			_add_box(Vector3(x, 2.1, z), Vector3(0.8, 4.2, 0.8), _dark_mat, true)
			_add_box(Vector3(x, 3.5, z), Vector3(0.86, 0.12, 0.86), _cyan_mat if x * z > 0 else _orange_mat, false)
			var light := OmniLight3D.new()
			light.position = Vector3(x * 0.52, 4.8, z * 0.52)
			light.light_color = Color("20e3d4") if x * z > 0 else Color("ff5b55")
			light.light_energy = 1.25
			light.omni_range = 11.0
			light.shadow_enabled = false
			add_child(light)

func _build_cover() -> void:
	var covers := [
		[Vector3(0, 0.65, 0), Vector3(3.2, 1.3, 1.2)],
		[Vector3(-6, 0.75, -5), Vector3(2.4, 1.5, 2.4)],
		[Vector3(6, 0.75, 5), Vector3(2.4, 1.5, 2.4)],
		[Vector3(-6, 0.75, 6), Vector3(2.4, 1.5, 2.4)],
		[Vector3(6, 0.75, -6), Vector3(2.4, 1.5, 2.4)],
		[Vector3(-12, 0.9, 0), Vector3(1.2, 1.8, 4.0)],
		[Vector3(12, 0.9, 0), Vector3(1.2, 1.8, 4.0)],
		[Vector3(0, 0.9, -10), Vector3(4.0, 1.8, 1.2)],
		[Vector3(0, 0.9, 10), Vector3(4.0, 1.8, 1.2)],
	]
	for index in covers.size():
		var data: Array = covers[index]
		var position: Vector3 = data[0]
		var size: Vector3 = data[1]
		_add_box(position, size, _cover_mat, true, "Cover%d" % index)
		var stripe_mat := _cyan_mat if index % 2 == 0 else _orange_mat
		_add_box(position + Vector3(0, size.y * 0.5 + 0.025, 0), Vector3(size.x * 0.72, 0.05, size.z * 0.72), stripe_mat, false)
		_add_box(position + Vector3(0, 0.05, -size.z * 0.5 - 0.018), Vector3(size.x * 0.72, 0.12, 0.035), stripe_mat, false)

func _build_spawn_pads() -> void:
	for index in spawn_points.size():
		var point := spawn_points[index]
		var pad := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 1.25
		mesh.bottom_radius = 1.25
		mesh.height = 0.055
		mesh.radial_segments = 32
		pad.mesh = mesh
		pad.material_override = _cyan_mat if index % 2 == 0 else _orange_mat
		pad.position = Vector3(point.x, 0.025, point.z)
		add_child(pad)
		var marker := Label3D.new()
		marker.text = "0%d" % (index + 1)
		marker.font_size = 48
		marker.pixel_size = 0.006
		marker.modulate = Color("d9fbff")
		marker.outline_size = 6
		marker.position = Vector3(point.x, 0.07, point.z)
		marker.rotation_degrees.x = -90.0
		add_child(marker)

func _build_skyline() -> void:
	# Exterior silhouettes add depth without increasing playable physics complexity.
	for side in [-1, 1]:
		for index in range(6):
			var height := 5.0 + float((index * 7) % 9)
			var x := float(side * (23 + (index % 2) * 3))
			var z := -15.0 + index * 6.0
			_add_box(Vector3(x, height * 0.5 - 0.5, z), Vector3(3.0, height, 3.2), _dark_mat, false)
			_add_box(Vector3(x - side * 1.53, height * 0.72, z), Vector3(0.035, 0.18, 2.1), _grid_mat, false)

func _add_box(position: Vector3, size: Vector3, material: Material, collides: bool, node_name: String = "") -> Node3D:
	var parent: Node3D = StaticBody3D.new() if collides else Node3D.new()
	if not node_name.is_empty():
		parent.name = node_name
	parent.position = position
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	parent.add_child(visual)
	if collides:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		parent.add_child(collision)
	add_child(parent)
	return parent

func get_spawn_points() -> Array[Vector3]:
	return spawn_points.duplicate()
