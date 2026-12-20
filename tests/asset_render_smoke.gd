extends SceneTree
## Render the actual imported P1.1 GLBs with Compatibility/OpenGL under Xvfb.
## This capture is evidence of rendering, not a substitute for human art review.

var failures: int = 0

func _initialize() -> void:
	create_timer(40.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("ASSET_RENDER_WATCHDOG timeout")
	quit(2)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/logs"))
	root.size = Vector2i(960, 540)
	var stage := Node3D.new()
	stage.name = "AssetPipelineProof"
	root.add_child(stage)
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("101820")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("8ca8b5")
	environment.ambient_light_energy = 0.65
	world_environment.environment = environment
	stage.add_child(world_environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32.0, -28.0, 0.0)
	key.light_color = Color("e8f0f3")
	key.light_energy = 1.35
	stage.add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-2.5, 2.8, -1.5)
	fill.light_color = Color("26d9e8")
	fill.light_energy = 1.1
	fill.omni_range = 7.0
	stage.add_child(fill)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200.0, 200.0)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("293743")
	floor_material.roughness = 0.88
	floor_mesh.material_override = floor_material
	floor_mesh.position.y = -0.025
	stage.add_child(floor_mesh)

	var character_scene := load("res://assets/characters/kestrel/kestrel_pipeline.glb") as PackedScene
	var weapon_scene := load("res://assets/weapons/ar7/ar7_pipeline.glb") as PackedScene
	var crate_scene := load("res://assets/environments/shared/foundry_crate_pipeline.glb") as PackedScene
	_check(character_scene != null and weapon_scene != null and crate_scene != null, "all proof GLBs load for rendering")
	if character_scene == null or weapon_scene == null or crate_scene == null:
		_finish()
		return
	var character := character_scene.instantiate()
	character.position = Vector3(-0.85, 0.0, 0.0)
	stage.add_child(character)
	var weapon := weapon_scene.instantiate()
	weapon.position = Vector3(0.85, 1.15, -0.15)
	weapon.rotation_degrees = Vector3(0.0, -22.0, -8.0)
	stage.add_child(weapon)
	var crate := crate_scene.instantiate()
	crate.position = Vector3(0.7, 0.0, 1.65)
	crate.rotation_degrees.y = -18.0
	stage.add_child(crate)
	var players := _of_class(character, "AnimationPlayer")
	if players.size() == 1:
		var player := players[0] as AnimationPlayer
		if player.get_animation_list().has("walk"):
			player.play("walk")
			player.seek(0.25, true)
			_check(true, "render stage plays imported walk clip")
		else:
			_check(false, "render stage has walk clip")
	else:
		_check(false, "render stage has AnimationPlayer")
	var camera := Camera3D.new()
	camera.position = Vector3(3.0, 2.15, -4.4)
	camera.fov = 52.0
	camera.near = 0.05
	camera.far = 100.0
	stage.add_child(camera)
	camera.look_at(Vector3(0.0, 0.95, 0.25))
	camera.current = true
	for index in range(10):
		await process_frame
	var captured := await _capture("asset-pipeline-render.png")
	_check(captured, "imported skinned character, weapon and crate render a nonblank frame")
	_finish()

func _of_class(node: Node, type_name: String) -> Array[Node]:
	var result: Array[Node] = []
	if node.is_class(type_name):
		result.append(node)
	for child in node.get_children():
		result.append_array(_of_class(child, type_name))
	return result

func _capture(file_name: String) -> bool:
	await RenderingServer.frame_post_draw
	var texture := root.get_texture()
	if texture == null:
		return false
	var image := texture.get_image()
	if image == null or image.is_empty():
		return false
	var path := ProjectSettings.globalize_path("res://build/logs").path_join(file_name)
	var error := image.save_png(path)
	var colors: Dictionary = {}
	for y in range(0, image.get_height(), 12):
		for x in range(0, image.get_width(), 12):
			colors[image.get_pixel(x, y).to_rgba32()] = true
	print("ASSET_RENDER_EVIDENCE file=%s size=%dx%d sampled_colors=%d save_error=%s" % [file_name, image.get_width(), image.get_height(), colors.size(), error_string(error)])
	return error == OK and colors.size() >= 12

func _check(condition: bool, message: String) -> void:
	if condition:
		print("ASSET_RENDER_PASS: " + message)
	else:
		failures += 1
		printerr("ASSET_RENDER_FAIL: " + message)

func _finish() -> void:
	if failures == 0:
		print("ASSET_RENDER_RESULT PASS")
	else:
		printerr("ASSET_RENDER_RESULT FAIL failures=%d" % failures)
	quit(0 if failures == 0 else 1)
