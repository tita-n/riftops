class_name RiftWeaponDefinition
extends Resource
## Immutable-by-convention shared mechanics. Mutable ammo/timers live in RiftWeaponRuntime.

@export var id: StringName = &""
@export var display_name: String = ""
@export var classification: String = ""
@export var damage: float = 0.0
@export var rpm: float = 0.0
@export var magazine_size: int = 0
@export var reload_time: float = 0.0
@export var automatic: bool = true
@export var equip_time: float = 0.0
@export var muzzle_offset: Vector3 = Vector3(0.0, 0.02, -1.0)

func _init(weapon_id: StringName = &"", weapon_name: String = "", weapon_class: String = "",
		damage_value: float = 0.0, rpm_value: float = 0.0, magazine_capacity: int = 0,
		reload_seconds: float = 0.0, is_automatic: bool = true, equip_seconds: float = 0.0,
		muzzle_local: Vector3 = Vector3(0.0, 0.02, -1.0)) -> void:
	id = weapon_id
	display_name = weapon_name
	classification = weapon_class
	damage = damage_value
	rpm = rpm_value
	magazine_size = magazine_capacity
	reload_time = reload_seconds
	automatic = is_automatic
	equip_time = equip_seconds
	muzzle_offset = muzzle_local

func fire_interval() -> float:
	return 60.0 / maxf(rpm, 0.001)

func validation_error() -> String:
	if id == &"" or display_name.strip_edges().is_empty() or classification.strip_edges().is_empty():
		return "identity/display fields are required"
	if not is_finite(damage) or damage <= 0.0:
		return "damage must be positive and finite"
	if not is_finite(rpm) or rpm <= 0.0:
		return "RPM must be positive and finite"
	if magazine_size <= 0:
		return "magazine size must be positive"
	var remaining_error := ""
	if not is_finite(reload_time) or reload_time <= 0.0:
		remaining_error = "reload time must be positive and finite"
	elif not is_finite(equip_time) or equip_time <= 0.0:
		remaining_error = "equip time must be positive and finite"
	elif not muzzle_offset.is_finite() or muzzle_offset.length() <= 0.01:
		remaining_error = "muzzle offset must be finite and non-zero"
	return remaining_error
