class_name RiftOperatorPresentation
extends Node3D
## Imported Kestrel presentation only. Gameplay authority remains in RiftGame/
## MatchRules and world movement remains in RiftPlayer's CharacterBody3D.

const VARIANT_SCENES: Dictionary = {
	"pipeline": preload("res://assets/characters/kestrel/kestrel_pipeline.glb"),
	"alpha": preload("res://assets/characters/kestrel/kestrel_alpha.glb"),
	"beta": preload("res://assets/characters/kestrel/kestrel_beta.glb"),
}
const WEAPON_SCENE: PackedScene = preload("res://assets/weapons/ar7/ar7_pipeline.glb")
const LOOP_CLIPS: Array[String] = ["idle", "walk", "run", "sprint", "crouch", "aim"]
const CLIP_NAMES: Array[String] = ["idle", "walk", "run", "sprint", "jump", "crouch", "slide", "aim", "fire", "reload", "equip", "hit", "death", "respawn"]

var variant: String = "alpha"
var model: Node3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var weapon_root: Node3D
var muzzle_marker: Node3D
var muzzle_light: OmniLight3D
var current_clip: String = ""
var base_clip: String = "idle"
var one_shot_remaining: float = 0.0
var _alive: bool = true
var _flash_remaining: float = 0.0
var _weapon_hidden_for_transition: bool = false
var _built: bool = false

func configure(value: String) -> void:
	var normalized := value.to_lower()
	if not VARIANT_SCENES.has(normalized):
		normalized = "alpha"
	if variant == normalized and _built:
		return
	variant = normalized
	if _built:
		_rebuild()

func _ready() -> void:
	_rebuild()

func _rebuild() -> void:
	if model != null:
		remove_child(model)
		model.queue_free()
		model = null
	weapon_root = null
	muzzle_marker = null
	muzzle_light = null
	skeleton = null
	animation_player = null
	current_clip = ""
	one_shot_remaining = 0.0
	var scene: PackedScene = VARIANT_SCENES.get(variant, VARIANT_SCENES["alpha"])
	model = scene.instantiate() as Node3D
	if model == null:
		push_error("Kestrel variant did not instantiate: " + variant)
		return
	add_child(model)
	skeleton = _first_of_class(model, "Skeleton3D") as Skeleton3D
	animation_player = _first_of_class(model, "AnimationPlayer") as AnimationPlayer
	if animation_player != null:
		for clip in LOOP_CLIPS:
			if animation_player.get_animation_list().has(clip):
				animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		attach_weapon()
		play_clip(base_clip, 0.0, true)
	_built = true

func attach_weapon() -> void:
	## Kept as a separate presentation step so later weapon definitions can
	## replace this proof rifle without changing the operator controller.
	var grip := attachment("weapon_primary_grip")
	if grip == null:
		return
	weapon_root = WEAPON_SCENE.instantiate() as Node3D
	if weapon_root == null:
		return
	grip.add_child(weapon_root)
	# AR-7's barrel/muzzle are authored along -Z, matching RiftPlayer forward.
	# Cancel the scaled primary-grip marker (0,-0.20,0.16) at the hand socket.
	weapon_root.scale = Vector3.ONE * 0.55
	weapon_root.rotation = Vector3.ZERO
	weapon_root.position = Vector3(0.0, 0.20, -0.16) * 0.55
	weapon_root.visible = not _weapon_hidden_for_transition
	muzzle_marker = _find_named(weapon_root, "weapon_muzzle") as Node3D
	if muzzle_marker != null:
		muzzle_light = OmniLight3D.new()
		muzzle_light.name = "MuzzleLight"
		muzzle_light.light_color = Color("fff2a8")
		muzzle_light.light_energy = 0.0
		muzzle_light.omni_range = 1.7
		muzzle_light.shadow_enabled = false
		muzzle_marker.add_child(muzzle_light)

func attachment(wanted: String) -> Node3D:
	return _find_named(model, wanted) as Node3D if model != null else null

func weapon_attachment(wanted: String) -> Node3D:
	return _find_named(weapon_root, wanted) as Node3D if is_instance_valid(weapon_root) else null

func _find_named(node: Node, wanted: String) -> Node:
	if node == null:
		return null
	if node.name == wanted:
		return node
	for child in node.get_children():
		var found := _find_named(child, wanted)
		if found != null:
			return found
	return null

func _first_of_class(node: Node, type_name: String) -> Node:
	if node.is_class(type_name):
		return node
	for child in node.get_children():
		var found := _first_of_class(child, type_name)
		if found != null:
			return found
	return null

func has_clip(clip: String) -> bool:
	return animation_player != null and animation_player.get_animation_list().has(clip)

func play_clip(clip: String, blend: float = 0.12, restart: bool = false) -> void:
	if not has_clip(clip):
		return
	if current_clip == clip and not restart:
		return
	animation_player.speed_scale = 1.0
	animation_player.play(clip, blend)
	current_clip = clip

func set_base_clip(clip: String) -> void:
	if not has_clip(clip):
		return
	base_clip = clip
	if one_shot_remaining <= 0.0 and _alive:
		play_clip(clip, 0.14)

func update_locomotion(speed_ratio: float, sprinting: bool, aiming: bool, crouching: bool, sliding: bool, airborne: bool) -> void:
	if not _alive:
		return
	var clip := "idle"
	if sliding:
		clip = "slide"
	elif airborne:
		clip = "jump"
	elif crouching:
		clip = "crouch"
	elif aiming:
		clip = "aim"
	elif sprinting:
		clip = "sprint"
	elif speed_ratio > 0.46:
		clip = "run"
	elif speed_ratio > 0.055:
		clip = "walk"
	set_base_clip(clip)

func play_one_shot(clip: String, blend: float = 0.055) -> void:
	if not _alive or not has_clip(clip):
		return
	one_shot_remaining = maxf(0.02, animation_player.get_animation(clip).length)
	play_clip(clip, blend, true)

func play_shot() -> void:
	_flash_remaining = 0.045
	play_one_shot("fire", 0.025)

func play_reload() -> void:
	play_one_shot("reload", 0.08)

func play_equip() -> void:
	play_one_shot("equip", 0.06)

func play_hit() -> void:
	play_one_shot("hit", 0.035)

func set_alive(value: bool) -> void:
	if _alive == value:
		return
	_alive = value
	if not value:
		_weapon_hidden_for_transition = true
		if is_instance_valid(weapon_root):
			weapon_root.visible = false
		base_clip = "death"
		one_shot_remaining = 0.8 if not has_clip("death") else animation_player.get_animation("death").length
		play_clip("death", 0.08, true)
	else:
		base_clip = "idle"
		one_shot_remaining = 0.0
		if has_clip("respawn"):
			play_one_shot("respawn", 0.08)
		else:
			_weapon_hidden_for_transition = false
			if is_instance_valid(weapon_root):
				weapon_root.visible = true
			play_clip("idle", 0.08, true)

func get_muzzle_position(fallback: Vector3) -> Vector3:
	return muzzle_marker.global_position if is_instance_valid(muzzle_marker) else fallback

func _process(delta: float) -> void:
	_flash_remaining = maxf(0.0, _flash_remaining - delta)
	if is_instance_valid(muzzle_light):
		muzzle_light.light_energy = 2.8 if _flash_remaining > 0.0 else 0.0
	if one_shot_remaining > 0.0:
		one_shot_remaining = maxf(0.0, one_shot_remaining - delta)
		if one_shot_remaining == 0.0:
			if not _alive:
				if animation_player != null:
					animation_player.speed_scale = 0.0
			else:
				play_clip(base_clip, 0.14, true)
				if _weapon_hidden_for_transition:
					_weapon_hidden_for_transition = false
					if is_instance_valid(weapon_root):
						weapon_root.visible = true
