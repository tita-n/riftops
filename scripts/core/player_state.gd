class_name PlayerState
extends RefCounted
## Serializable player state. The host owns gameplay values; clients only mirror snapshots.

const Protocol = preload("res://scripts/core/protocol.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const WeaponRuntime = preload("res://scripts/core/weapon_runtime.gd")

var peer_id: int = -1
var callsign: String = "OPERATIVE"
var is_bot: bool = false
var position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var pitch: float = 0.0
var health: float = 100.0
var score: int = 0
var deaths: int = 0
var alive: bool = true
var respawn_remaining: float = 0.0
var spawn_protection: float = 0.0
var last_input_sequence: int = -1
var last_input_age: float = 999.0
var last_action_id: int = 0
var input_move: Vector2 = Vector2.ZERO
var input_fire: bool = false
var input_fire_edge: bool = false
var input_reload: bool = false
var input_flags: int = 0
var motor_flags: int = 0
var slide_remaining: float = 0.0
var slide_cooldown: float = 0.0
## Every player owns every runtime; only definition Resources are shared.
var weapon_states: Dictionary = {}
var active_weapon_id: StringName = Catalog.DEFAULT_WEAPON
var weapon: RiftWeaponRuntime

func _init(id: int = -1, display_name: String = "OPERATIVE") -> void:
	peer_id = id
	callsign = Protocol.clean_callsign(display_name)
	for weapon_id in Catalog.identifiers():
		weapon_states[weapon_id] = WeaponRuntime.new(weapon_id)
	weapon = weapon_states[active_weapon_id] as RiftWeaponRuntime

func equip_weapon(weapon_id: StringName) -> bool:
	## State primitive only. RiftGame deliberately has no selection RPC in this slice.
	if not weapon_states.has(weapon_id):
		return false
	if active_weapon_id == weapon_id and weapon == weapon_states[weapon_id]:
		return true
	weapon.release_trigger()
	active_weapon_id = weapon_id
	weapon = weapon_states[weapon_id] as RiftWeaponRuntime
	input_fire_edge = false
	return true

func reset_for_match(spawn: Vector3) -> void:
	score = 0
	deaths = 0
	last_input_sequence = -1
	last_input_age = 999.0
	last_action_id = 0
	input_move = Vector2.ZERO
	input_fire = false
	input_fire_edge = false
	input_reload = false
	input_flags = 0
	motor_flags = 0
	slide_remaining = 0.0
	slide_cooldown = 0.0
	respawn(spawn)

func respawn(spawn: Vector3) -> void:
	position = spawn
	health = 100.0
	alive = true
	respawn_remaining = 0.0
	spawn_protection = 1.5
	for runtime in weapon_states.values():
		(runtime as RiftWeaponRuntime).reset()
	input_fire = false
	input_fire_edge = false
	input_reload = false
	input_flags = 0
	motor_flags = 0
	slide_remaining = 0.0
	slide_cooldown = 0.0

func to_snapshot() -> Dictionary:
	return {
		"n": callsign,
		"p": position,
		"y": yaw,
		"r": pitch,
		"h": health,
		"w": String(active_weapon_id),
		"a": weapon.ammo,
		"fc": weapon.fire_cooldown,
		"rd": weapon.reload_duration,
		"s": score,
		"d": deaths,
		"l": alive,
		"rs": respawn_remaining,
		"sp": spawn_protection,
		"rl": weapon.reload_remaining,
		"b": is_bot,
		"mf": motor_flags,
		"sr": slide_remaining,
		"sc": slide_cooldown,
	}

func apply_snapshot(data: Dictionary) -> void:
	callsign = Protocol.clean_callsign(str(data.get("n", callsign)))
	position = data.get("p", position)
	yaw = float(data.get("y", yaw))
	pitch = float(data.get("r", pitch))
	health = float(data.get("h", health))
	score = int(data.get("s", score))
	deaths = int(data.get("d", deaths))
	alive = bool(data.get("l", alive))
	respawn_remaining = float(data.get("rs", respawn_remaining))
	spawn_protection = float(data.get("sp", spawn_protection))
	is_bot = bool(data.get("b", is_bot))
	# Additive v2 fields: older snapshots remain readable and default to the
	# original single-weapon AR-7 state. Selection input remains a later versioned change.
	var raw_weapon: Variant = data.get("w", "")
	if raw_weapon is String or raw_weapon is StringName:
		var snapshot_weapon := StringName(str(raw_weapon))
		if weapon_states.has(snapshot_weapon):
			equip_weapon(snapshot_weapon)
	var ammo_value := weapon.ammo
	var raw_ammo: Variant = data.get("a", ammo_value)
	if raw_ammo is int or raw_ammo is float:
		ammo_value = clampi(int(raw_ammo), 0, weapon.definition.magazine_size)
	var cooldown := _nonnegative_snapshot_number(data, "fc", 0.0)
	var reload_left := _nonnegative_snapshot_number(data, "rl", weapon.reload_remaining)
	var reload_fallback := weapon.definition.reload_time if reload_left > 0.0 else 0.0
	var reload_total := _nonnegative_snapshot_number(data, "rd", reload_fallback)
	weapon.apply_mirrored_state(ammo_value, cooldown, reload_left, reload_total)
	# Optional defaults keep old saved/test snapshots readable; v1 network peers
	# are still rejected during join rather than silently misinterpreted.
	motor_flags = int(data.get("mf", 0))
	slide_remaining = maxf(0.0, float(data.get("sr", 0.0)))
	slide_cooldown = maxf(0.0, float(data.get("sc", 0.0)))

func _nonnegative_snapshot_number(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key, fallback)
	if not (value is int or value is float) or not is_finite(float(value)):
		return maxf(0.0, fallback)
	return maxf(0.0, float(value))
