class_name RiftEffects
extends Node3D
## Pooled-by-lifetime visual/audio effects. Meshes are tiny and always freed after a tween.

const STREAMS := {
	"rifle": preload("res://assets/audio/rifle.wav"),
	"hit": preload("res://assets/audio/hit.wav"),
	"kill": preload("res://assets/audio/kill.wav"),
	"reload": preload("res://assets/audio/reload.wav"),
	"respawn": preload("res://assets/audio/respawn.wav"),
	"countdown": preload("res://assets/audio/countdown.wav"),
	"empty": preload("res://assets/audio/empty.wav"),
	"ui": preload("res://assets/audio/ui.wav"),
}

var _tracer_mat: StandardMaterial3D
var _impact_mat: StandardMaterial3D

func _ready() -> void:
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.albedo_color = Color("fff2a8")
	_tracer_mat.emission_enabled = true
	_tracer_mat.emission = Color("ffd166")
	_tracer_mat.emission_energy_multiplier = 3.0
	_impact_mat = _tracer_mat.duplicate() as StandardMaterial3D
	_impact_mat.albedo_color = Color("20e3d4")
	_impact_mat.emission = Color("20e3d4")

func spawn_shot(origin: Vector3, endpoint: Vector3) -> void:
	var delta := endpoint - origin
	var length := delta.length()
	if length < 0.02:
		return
	var tracer := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.012
	mesh.bottom_radius = 0.012
	mesh.height = length
	mesh.radial_segments = 6
	mesh.rings = 1
	tracer.mesh = mesh
	tracer.material_override = _tracer_mat
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tracer)
	var direction := delta / length
	tracer.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, direction)), (origin + endpoint) * 0.5)
	var tween := create_tween()
	tween.tween_property(tracer, "transparency", 1.0, 0.11)
	tween.tween_callback(tracer.queue_free)
	spawn_impact(endpoint)

func spawn_impact(point: Vector3) -> void:
	var impact := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.055
	mesh.height = 0.11
	mesh.radial_segments = 8
	mesh.rings = 4
	impact.mesh = mesh
	impact.material_override = _impact_mat
	impact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	impact.position = point
	add_child(impact)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(impact, "scale", Vector3.ONE * 3.2, 0.16)
	tween.tween_property(impact, "transparency", 1.0, 0.16)
	tween.chain().tween_callback(impact.queue_free)

func play_sound(effect_name: String, at: Vector3 = Vector3.ZERO, positional: bool = false) -> void:
	if not STREAMS.has(effect_name):
		return
	# AudioStreamPlayer and AudioStreamPlayer3D are sibling Node types, not subtypes.
	var player: Variant
	if positional:
		var spatial := AudioStreamPlayer3D.new()
		spatial.position = at
		spatial.max_distance = 38.0
		spatial.unit_size = 2.5
		spatial.volume_db = -5.0
		player = spatial
	else:
		var nonspatial := AudioStreamPlayer.new()
		nonspatial.volume_db = -7.0
		player = nonspatial
	player.stream = STREAMS[effect_name]
	player.max_polyphony = 4
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)
	# Dummy/headless audio drivers may not emit finished promptly.
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if is_instance_valid(player):
			player.queue_free()
	)
