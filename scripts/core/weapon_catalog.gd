class_name RiftWeaponCatalog
extends RefCounted
## Offline shared definitions. No runtime downloads and no mutable combat state here.

const AR7: RiftWeaponDefinition = preload("res://assets/weapons/ar7/ar7_definition.tres")
const VX9: RiftWeaponDefinition = preload("res://assets/weapons/vx9/vx9_definition.tres")
const P11: RiftWeaponDefinition = preload("res://assets/weapons/p11/p11_definition.tres")
const DEFAULT_WEAPON: StringName = &"ar7"
const DEFINITIONS: Dictionary = {
	&"ar7": AR7,
	&"vx9": VX9,
	&"p11": P11,
}

static func has_weapon(weapon_id: StringName) -> bool:
	return DEFINITIONS.has(weapon_id)

static func get_definition(weapon_id: StringName) -> RiftWeaponDefinition:
	return DEFINITIONS.get(weapon_id) as RiftWeaponDefinition

static func default_definition() -> RiftWeaponDefinition:
	return DEFINITIONS[DEFAULT_WEAPON] as RiftWeaponDefinition

static func identifiers() -> Array[StringName]:
	var result: Array[StringName] = []
	for weapon_id in DEFINITIONS:
		result.append(weapon_id)
	return result
