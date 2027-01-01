extends SceneTree
## Render the actual imported Kestrel variants/controller with Compatibility/OpenGL.
## Captures are evidence of rendering, not a substitute for human art review.

const Presentation = preload("res://scripts/game/operator_presentation.gd")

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
	# Neutral camera-side inspection light keeps dark PBR gear legible without
	# changing the gameplay arena or claiming final art-direction acceptance.
	var inspection_fill := OmniLight3D.new()
	inspection_fill.position = Vector3(4.0, 3.0, 0.0)
	inspection_fill.light_color = Color("d9e6ee")
	inspection_fill.light_energy = 1.6
	inspection_fill.omni_range = 9.0
	stage.add_child(inspection_fill)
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

	var alpha := Presentation.new()
	alpha.configure("alpha")
	alpha.position = Vector3(-0.72, 0.0, 0.0)
	alpha.rotation.y = -0.16
	stage.add_child(alpha)
	var beta := Presentation.new()
	beta.configure("beta")
	beta.position = Vector3(0.72, 0.0, 0.0)
	beta.rotation.y = 0.16
	stage.add_child(beta)
	var crate_scene := load("res://assets/environments/shared/foundry_crate_pipeline.glb") as PackedScene
	_check(crate_scene != null, "Foundry crate GLB loads for rendering")
	_check(alpha.model != null and beta.model != null, "both Kestrel variants load for rendering")
	_check(alpha.weapon_root != null and beta.weapon_root != null, "both presentation controllers attach their rifles")
	if crate_scene == null or alpha.model == null or beta.model == null:
		_finish()
		return
	var crate := crate_scene.instantiate()
	crate.position = Vector3(0.0, 0.0, 1.65)
	crate.rotation_degrees.y = -18.0
	stage.add_child(crate)
	alpha.play_clip("aim", 0.0, true)
	beta.play_clip("aim", 0.0, true)
	if alpha.animation_player != null and beta.animation_player != null:
		alpha.animation_player.seek(0.25, true)
		beta.animation_player.seek(0.25, true)
		_check(true, "render stage plays imported aim clips on both variants")
	else:
		_check(false, "render stage has both AnimationPlayers")
	var camera := Camera3D.new()
	camera.position = Vector3(3.4, 2.3, -5.4)
	camera.fov = 50.0
	camera.near = 0.05
	camera.far = 100.0
	stage.add_child(camera)
	camera.look_at(Vector3(0.0, 1.0, 0.25))
	camera.current = true
	for index in range(10):
		await process_frame
	var captured := await _capture("asset-pipeline-render.png")
	_check(captured, "both imported skinned variants, attached weapons and crate render a nonblank frame")
	alpha.play_clip("walk", 0.0, true)
	beta.play_clip("sprint", 0.0, true)
	if alpha.animation_player != null and beta.animation_player != null:
		alpha.animation_player.seek(0.25, true)
		beta.animation_player.seek(0.325, true)
	for index in range(4):
		await process_frame
	# Opposed side poses prevent the X-separated variants from occluding one
	# another. Outward rifles keep both barrel profiles and hand sockets legible.
	alpha.position = Vector3(0.0, 0.0, -0.9)
	alpha.rotation.y = 0.0
	beta.position = Vector3(0.0, 0.0, 0.9)
	beta.rotation.y = PI
	crate.visible = false
	camera.position = Vector3(5.2, 2.1, 0.0)
	camera.look_at(Vector3(0.0, 1.0, 0.0))
	captured = await _capture("kestrel-locomotion-render.png", true)
	_check(captured, "imported walk and sprint poses render a nonblank frame")
	_finish()

func _of_class(node: Node, type_name: String) -> Array[Node]:
	var result: Array[Node] = []
	if node.is_class(type_name):
		result.append(node)
	for child in node.get_children():
		result.append_array(_of_class(child, type_name))
	return result

func _capture(file_name: String, emit_preview: bool = false) -> bool:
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
	if emit_preview and error == OK:
		_emit_preview(image, file_name)
	return error == OK and colors.size() >= 12

func _emit_preview(image: Image, file_name: String) -> void:
	## Azure artifact downloads are unavailable in the development sandbox.
	## Checks annotations truncate at 4096 characters, so keep chunks below that
	## limit and use WebP to preserve the full 960x540 review resolution.
	var preview := image.duplicate() as Image
	preview.resize(960, 540, Image.INTERPOLATE_BILINEAR)
	var quality := 0.55
	var payload := preview.save_webp_to_buffer(true, quality)
	while payload.size() > 21000 and quality > 0.20:
		quality = maxf(0.20, quality - 0.05)
		payload = preview.save_webp_to_buffer(true, quality)
	_check(not payload.is_empty(), "review preview WebP encoding succeeds")
	if payload.is_empty():
		return
	var preview_path := ProjectSettings.globalize_path("res://build/logs").path_join(file_name.get_basename() + "-preview.webp")
	var file := FileAccess.open(preview_path, FileAccess.WRITE)
	_check(file != null, "review preview WebP can be written")
	if file != null:
		file.store_buffer(payload)
		file.close()
	if OS.get_environment("GITHUB_ACTIONS") != "true":
		return
	var encoded := Marshalls.raw_to_base64(payload)
	_check(encoded.length() <= 28000, "review preview fits eight annotation chunks")
	if encoded.length() > 28000:
		return
	var chunk_size := 3500
	var chunk_count := ceili(float(encoded.length()) / float(chunk_size))
	var preview_id := file_name.get_basename()
	for index in range(chunk_count):
		var data := encoded.substr(index * chunk_size, chunk_size)
		print("::notice::RIFT-PREVIEW id=%s chunk=%d/%d encoding=webp-base64 data=%s" % [preview_id, index + 1, chunk_count, data])
	print("::notice::ASSET_RENDER_PREVIEW id=%s bytes=%d chunks=%d width=960 height=540 encoding=webp quality=%.2f" % [preview_id, payload.size(), chunk_count, quality])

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
