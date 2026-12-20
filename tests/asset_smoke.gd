extends SceneTree
## Actual Godot import/resource/skeletal playback checks for the P1.1 proof set.
## Run after the editor import step; this is not a binary-only glTF check.

var failures: int = 0
var evidence: Dictionary = {}

func _initialize() -> void:
	create_timer(35.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("ASSET_SMOKE_WATCHDOG timeout")
	quit(2)

func _run() -> void:
	var character_scene := load("res://assets/characters/kestrel/kestrel_pipeline.glb") as PackedScene
	_check(character_scene != null, "Kestrel GLB imports as a PackedScene")
	if character_scene == null:
		_finish()
		return
	var character := character_scene.instantiate()
	root.add_child(character)
	await process_frame
	var skeletons := _of_class(character, "Skeleton3D")
	_check(skeletons.size() == 1, "Kestrel imports one Skeleton3D")
	var players := _of_class(character, "AnimationPlayer")
	_check(players.size() == 1, "Kestrel imports one AnimationPlayer")
	var meshes := _of_class(character, "MeshInstance3D")
	_check(meshes.size() > 0, "Kestrel imports render meshes")
	if skeletons.size() == 1 and players.size() == 1:
		var skeleton := skeletons[0] as Skeleton3D
		var player := players[0] as AnimationPlayer
		_check(skeleton.get_bone_count() >= 16, "Kestrel skeleton has a humanoid joint set")
		var animation_names := player.get_animation_list()
		_check(animation_names.has("idle") and animation_names.has("walk"), "idle and walk clips survive Godot import")
		for clip in ["idle", "walk"]:
			if animation_names.has(clip):
				var animation := player.get_animation(clip)
				_check(animation != null and animation.get_track_count() > 0 and animation.length > 0.0, clip + " has real tracks and duration")
		var bone_index := skeleton.find_bone("shin.L")
		_check(bone_index >= 0, "named shin.L bone survives import")
		if bone_index >= 0 and animation_names.has("walk"):
			player.stop()
			player.play("walk")
			player.seek(0.0, true)
			await process_frame
			var rest_pose := skeleton.get_bone_global_pose(bone_index)
			player.seek(0.25, true)
			await process_frame
			var animated_pose := skeleton.get_bone_global_pose(bone_index)
			_check(animated_pose != rest_pose, "walk playback changes the actual Skeleton3D bone pose")
			evidence["walk_pose_changed"] = animated_pose != rest_pose
			player.stop()
		evidence["bones"] = skeleton.get_bone_count()
		evidence["clips"] = animation_names
	_check(_has_named(character, "weapon_primary_grip"), "primary hand attachment survives import")
	_check(_has_named(character, "weapon_support_grip"), "support hand attachment survives import")
	_check(_materials_have_pbr(meshes), "imported character materials retain PBR texture maps")
	evidence["character_meshes"] = meshes.size()
	character.queue_free()
	await process_frame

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
	print("ASSET_SMOKE_EVIDENCE ", JSON.stringify(evidence))
	_finish()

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
