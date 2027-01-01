class_name RiftWeaponCatalog
extends RefCounted
## Offline shared definitions. No runtime downloads and no mutable combat state here.
## Resources are constructed explicitly so normal game startup does not depend on
## editor custom-resource class-cache state.

const DefinitionScript = preload("res://scripts/core/weapon_definition.gd")
const DEFAULT_WEAPON: StringName = &"ar7"
const PRIMARY_WEAPONS: Array[StringName] = [&"ar7", &"vx9"]
const SIDEARM: StringName = &"p11"

static var ar7: RiftWeaponDefinition = DefinitionScript.new(
	&"ar7", "AR-7", "ASSAULT RIFLE", 27.0, 650.0, 30, 2.1, true, 0.45)
static var vx9: RiftWeaponDefinition = DefinitionScript.new(
	&"vx9", "VX-9", "PULSE RIFLE", 21.0, 850.0, 32, 1.8, true, 0.35)
static var p11: RiftWeaponDefinition = DefinitionScript.new(
	&"p11", "P-11", "SEMI-AUTO PISTOL", 29.0, 400.0, 15, 1.4, false, 0.25)

static func has_weapon(weapon_id: StringName) -> bool:
	return get_definition(weapon_id) != null

static func get_definition(weapon_id: StringName) -> RiftWeaponDefinition:
	match weapon_id:
		&"ar7":
			return ar7
		&"vx9":
			return vx9
		&"p11":
			return p11
	return null

static func default_definition() -> RiftWeaponDefinition:
	return ar7

static func identifiers() -> Array[StringName]:
	var result: Array[StringName] = [&"ar7", &"vx9", &"p11"]
	return result

static func primary_identifiers() -> Array[StringName]:
	return PRIMARY_WEAPONS.duplicate()

static func is_primary(weapon_id: StringName) -> bool:
	return PRIMARY_WEAPONS.has(weapon_id)

static func sanitize_primary(weapon_id: StringName) -> StringName:
	return weapon_id if is_primary(weapon_id) else DEFAULT_WEAPON
