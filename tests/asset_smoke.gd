extends SceneTree
## Actual Godot import/resource/skeletal playback checks for the original assets.
## Run after editor import; binary validation alone is not runtime evidence.

const Presentation = preload("res://scripts/game/operator_presentation.gd")
const REQUIRED_CLIPS: Array[String] = ["idle", "walk", "run", "sprint", "jump", "crouch", "slide", "aim", "fire", "reload", "equip", "hit", "death", "respawn"]

var failures: int = 0
var evidence: Dictionary = {}

func _initialize() -> void:
	create_timer(45.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("ASSET_SMOKE_WATCHDOG timeout")
	quit(2)

func _run() -> void:
	var variant_evidence: Dictionary = {}
	var total_character_meshes: int = 0
	for variant in ["pipeline", "alpha", "beta"]:
		var path := "res://assets/characters/kestrel/kestrel_%s.glb" % variant
		var character_scene := load(path) as PackedScene
		_check(character_scene != null, variant + " Kestrel GLB imports as a PackedScene")
		if character_scene == null:
			continue
		var character := character_scene.instantiate()
		root.add_child(character)
		await process_frame
		var skeletons := _of_class(character, "Skeleton3D")
		var players := _of_class(character, "AnimationPlayer")
		var meshes := _of_class(character, "MeshInstance3D")
		total_character_meshes += meshes.size()
		_check(skeletons.size() == 1, variant + " imports one Skeleton3D")
		_check(players.size() == 1, variant + " imports one AnimationPlayer")
		_check(meshes.size() > 0, variant + " imports render meshes")
		var pose_changed := false
		var clip_pose_evidence: Dictionary = {}
		var clip_count := 0
		var bone_count := 0
		if skeletons.size() == 1 and players.size() == 1:
			var skeleton := skeletons[0] as Skeleton3D
			var player := players[0] as AnimationPlayer
			bone_count = skeleton.get_bone_count()
			_check(bone_count == 22, variant + " skeleton retains the shared 22-joint set")
			var animation_names := player.get_animation_list()
			clip_count = animation_names.size()
			for clip in REQUIRED_CLIPS:
				_check(animation_names.has(clip), variant + " clip survives import: " + clip)
				if animation_names.has(clip):
					var animation := player.get_animation(clip)
					var track_count: int = animation.get_track_count() if animation != null else -1
					var duration: float = animation.length if animation != null else -1.0
					_check(animation != null and track_count > 0 and duration > 0.0, variant + " clip has tracks and duration: %s tracks=%d duration=%.3f" % [clip, track_count, duration])
					if animation != null and track_count > 0 and duration > 0.0:
						player.stop()
						player.speed_scale = 1.0
						player.play(clip)
						player.seek(0.0, true)
						await process_frame
						var start_poses := _bone_poses(skeleton)
						player.seek(duration * 0.25, true)
						await process_frame
						var sampled_poses := _bone_poses(skeleton)
						var changed := start_poses != sampled_poses
						clip_pose_evidence[clip] = changed
						_check(changed, variant + " clip changes the actual Skeleton3D pose: " + clip)
						if clip == "walk":
							pose_changed = changed
				player.stop()
			var bone_index := skeleton.find_bone("shin.L")
			_check(bone_index >= 0, variant + " named shin.L bone survives import")
		_check(_has_named(character, "weapon_primary_grip"), variant + " primary hand attachment survives import")
		_check(_has_named(character, "weapon_support_grip"), variant + " support hand attachment survives import")
		_check(_materials_have_pbr(meshes), variant + " imported character materials retain PBR texture maps")
		variant_evidence[variant] = {"bones": bone_count, "clips": clip_count, "meshes": meshes.size(), "walk_pose_changed": pose_changed, "clip_pose_changed": clip_pose_evidence}
		character.queue_free()
		await process_frame
	evidence["variants"] = variant_evidence
	evidence["character_meshes"] = total_character_meshes
	evidence["required_clips"] = REQUIRED_CLIPS

	var controller_evidence: Dictionary = {}
	for variant in ["alpha", "beta"]:
		var presentation := Presentation.new()
		presentation.configure(variant)
		root.add_child(presentation)
		await process_frame
		_check(presentation.model != null and presentation.skeleton != null and presentation.animation_player != null, variant + " presentation controller instantiates imported rig")
		_check(presentation.weapon_root != null and presentation.muzzle_marker != null, variant + " presentation attaches rifle and finds muzzle")
		presentation.play_clip("aim", 0.0, true)
		if presentation.animation_player != null:
			presentation.animation_player.seek(0.0, true)
		await process_frame
		var aim_primary_error := _socket_error(presentation, "weapon_primary_grip", "weapon_primary_grip")
		var aim_support_error := _socket_error(presentation, "weapon_support_grip", "weapon_support_grip")
		_check(aim_primary_error < 0.02, variant + " primary grip meets right hand socket: %.5f m" % aim_primary_error)
		_check(aim_support_error < 0.025, variant + " support grip meets left hand socket: %.5f m" % aim_support_error)
		var loops_valid := true
		for clip in Presentation.LOOP_CLIPS:
			if presentation.has_clip(clip):
				loops_valid = loops_valid and presentation.animation_player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR
		_check(loops_valid, variant + " controller explicitly configures locomotion loop modes")
		presentation.update_locomotion(1.0, false, false, false, false, false)
		_check(presentation.current_clip == "run", variant + " normal full-speed movement selects run, not sprint")
		presentation.update_locomotion(1.0, true, false, false, false, false)
		_check(presentation.current_clip == "sprint", variant + " explicit sprint state selects sprint")
		presentation.play_shot()
		_check(presentation.current_clip == "fire", variant + " shot feedback selects fire clip")
		presentation.play_reload()
		_check(presentation.current_clip == "reload", variant + " reload feedback selects reload clip")
		# Measure the authored mid-reload pose without a nearly-zero-weight blend
		# from the preceding fire pose; real playback completes this blend in 0.08 s.
		presentation.play_clip("reload", 0.0, true)
		if presentation.animation_player != null:
			presentation.animation_player.seek(0.55, true)
		await process_frame
		var reload_magazine_error := _socket_error(presentation, "weapon_support_grip", "weapon_magazine")
		_check(reload_magazine_error < 0.025, variant + " support hand meets magazine during reload: %.5f m" % reload_magazine_error)
		presentation.set_alive(false)
		_check(presentation.current_clip == "death" and presentation.weapon_root != null and not presentation.weapon_root.visible, variant + " elimination selects death and releases rifle")
		presentation.set_alive(true)
		_check(presentation.current_clip == "respawn" and presentation.animation_player.speed_scale == 1.0 and presentation.weapon_root != null and not presentation.weapon_root.visible, variant + " respawn restarts animation with rifle stowed")
		presentation._process(1.0)
		_check(presentation.current_clip == "idle" and presentation.weapon_root != null and presentation.weapon_root.visible, variant + " completed respawn restores idle and rifle")
		var imported_clip_count: int = presentation.animation_player.get_animation_list().size() if presentation.animation_player != null else 0
		controller_evidence[variant] = {"clips": imported_clip_count, "weapon_attached": presentation.weapon_root != null, "muzzle_attached": presentation.muzzle_marker != null, "aim_primary_error": aim_primary_error, "aim_support_error": aim_support_error, "reload_magazine_error": reload_magazine_error}
		presentation.queue_free()
		await process_frame
	evidence["controllers"] = controller_evidence

	var weapon_scene := load("res://assets/weapons/ar7/ar7_pipeline.glb") as PackedScene
	_check(weapon_scene != null, "AR-7 GLB imports as a PackedScene")
	if weapon_scene != null:
		var weapon := weapon_scene.instantiate()
		root.add_child(weapon)
		await process_frame
		for marker in ["weapon_primary_grip", "weapon_support_grip", "weapon_muzzle", "weapon_ejection", "weapon_magazine"]:
			_check(_has_named(weapon, marker), "AR-7 marker " + marker)
		var weapon_meshes := _of_class(weapon, "MeshInstance3D")
		_check(weapon_meshes.size() > 0 and _materials_have_pbr(weapon_meshes), "AR-7 mesh and PBR materials import")
		evidence["weapon_meshes"] = weapon_meshes.size()
		weapon.queue_free()
		await process_frame

	var crate_scene := load("res://assets/environments/shared/foundry_crate_pipeline.glb") as PackedScene
	_check(crate_scene != null, "Foundry crate GLB imports as a PackedScene")
	if crate_scene != null:
		var crate := crate_scene.instantiate()
		root.add_child(crate)
		await process_frame
		var crate_meshes := _of_class(crate, "MeshInstance3D")
		_check(crate_meshes.size() > 0 and _materials_have_pbr(crate_meshes), "Foundry crate mesh and PBR materials import")
		evidence["crate_meshes"] = crate_meshes.size()
		crate.queue_free()
		await process_frame

	var audio := load("res://assets/audio/rifle.wav") as AudioStreamWAV
	_check(audio != null and audio.data.size() > 0 and audio.get_length() > 0.0, "original WAV imports as playable AudioStreamWAV")
	if audio != null:
		evidence["audio_bytes"] = audio.data.size()
		evidence["audio_seconds"] = audio.get_length()
	var alpha: Dictionary = controller_evidence.get("alpha", {})
	var beta: Dictionary = controller_evidence.get("beta", {})
	print("ASSET_SMOKE_ATTACHMENTS alpha_aim=%.7f/%.7f beta_aim=%.7f/%.7f alpha_reload=%.7f beta_reload=%.7f" % [
		float(alpha.get("aim_primary_error", 999.0)), float(alpha.get("aim_support_error", 999.0)),
		float(beta.get("aim_primary_error", 999.0)), float(beta.get("aim_support_error", 999.0)),
		float(alpha.get("reload_magazine_error", 999.0)), float(beta.get("reload_magazine_error", 999.0))])
	print("ASSET_SMOKE_EVIDENCE ", JSON.stringify(evidence))
	_finish()

func _socket_error(presentation, socket_name: String, weapon_marker: String) -> float:
	var socket := presentation.attachment(socket_name) as Node3D
	var marker := presentation.weapon_attachment(weapon_marker) as Node3D
	if socket == null or marker == null:
		return 999.0
	return socket.global_position.distance_to(marker.global_position)

func _bone_poses(skeleton: Skeleton3D) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for bone_index in range(skeleton.get_bone_count()):
		poses.append(skeleton.get_bone_global_pose(bone_index))
	return poses

func _of_class(node: Node, type_name: String) -> Array[Node]:
	var result: Array[Node] = []
	if node.is_class(type_name):
		result.append(node)
	for child in node.get_children():
		result.append_array(_of_class(child, type_name))
	return result

func _has_named(node: Node, wanted: String) -> bool:
	if node.name == wanted:
		return true
	for child in node.get_children():
		if _has_named(child, wanted):
			return true
	return false

func _materials_have_pbr(meshes: Array[Node]) -> bool:
	var found := false
	for node in meshes:
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		for surface in range(instance.mesh.get_surface_count()):
			var material := instance.mesh.surface_get_material(surface)
			if material == null:
				material = instance.get_active_material(surface)
			if material is StandardMaterial3D:
				var standard := material as StandardMaterial3D
				if standard.albedo_texture != null and standard.normal_texture != null and standard.roughness_texture != null:
					found = true
	return found

func _check(condition: bool, message: String) -> void:
	if condition:
		print("ASSET_PASS: " + message)
	else:
		failures += 1
		printerr("ASSET_SMOKE_FAIL: " + message)

func _finish() -> void:
	if failures == 0:
		print("ASSET_SMOKE_RESULT PASS")
	else:
		printerr("ASSET_SMOKE_RESULT FAIL failures=%d" % failures)
	quit(0 if failures == 0 else 1)
