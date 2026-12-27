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

func _init(weapon_id: StringName = &"", weapon_name: String = "", weapon_class: String = "",
		damage_value: float = 0.0, rpm_value: float = 0.0, magazine_capacity: int = 0,
		reload_seconds: float = 0.0, is_automatic: bool = true) -> void:
	id = weapon_id
	display_name = weapon_name
	classification = weapon_class
	damage = damage_value
	rpm = rpm_value
	magazine_size = magazine_capacity
	reload_time = reload_seconds
	automatic = is_automatic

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
	if not is_finite(reload_time) or reload_time <= 0.0:
		return "reload time must be positive and finite"
	return ""
