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
var last_switch_action_id: int = 0
var input_move: Vector2 = Vector2.ZERO
var input_fire: bool = false
var input_fire_edge: bool = false
var input_reload: bool = false
var input_flags: int = 0
var motor_flags: int = 0
var slide_remaining: float = 0.0
var slide_cooldown: float = 0.0
## Exactly one chosen primary and the P-11 sidearm are selectable. Definitions are
## shared; each slot has independent ammunition, reload, equip and fire schedule state.
var primary_weapon_id: StringName = Catalog.DEFAULT_WEAPON
var loadout: Array[StringName] = []
var weapon_states: Dictionary = {}
var active_weapon_id: StringName = Catalog.DEFAULT_WEAPON
var weapon: RiftWeaponRuntime
## The latest camera-selected point is input data, never an authoritative shot origin.
var aim_point: Vector3 = Vector3.ZERO
var aim_point_valid: bool = false

func _init(id: int = -1, display_name: String = "OPERATIVE") -> void:
	peer_id = id
	callsign = Protocol.clean_callsign(display_name)
	_rebuild_loadout(primary_weapon_id, false)

func _rebuild_loadout(primary: StringName, begin_initial_equip: bool) -> void:
	primary_weapon_id = Catalog.sanitize_primary(primary)
	loadout = [primary_weapon_id, Catalog.SIDEARM]
	weapon_states.clear()
	for weapon_id in loadout:
		weapon_states[weapon_id] = WeaponRuntime.new(weapon_id)
	active_weapon_id = primary_weapon_id
	weapon = weapon_states[active_weapon_id] as RiftWeaponRuntime
	if begin_initial_equip:
		weapon.begin_equip()

func set_primary(weapon_id: StringName) -> bool:
	## Loadout changes are accepted by MatchRules only while waiting for a match.
	if not Catalog.is_primary(weapon_id):
		return false
	if weapon_id == primary_weapon_id and weapon_states.has(weapon_id):
		return true
	_rebuild_loadout(weapon_id, true)
	input_fire = false
	input_fire_edge = false
	input_reload = false
	return true

func equip_weapon(weapon_id: StringName) -> bool:
	## Host/state primitive for a slot switch. The outgoing reload is cancelled;
	## ammunition and the absolute fire schedule remain with their respective slot.
	if not loadout.has(weapon_id) or not weapon_states.has(weapon_id):
		return false
	if active_weapon_id == weapon_id and weapon == weapon_states[weapon_id]:
		return true
	var outgoing: RiftWeaponRuntime = weapon
	outgoing.release_trigger()
	outgoing.cancel_reload()
	active_weapon_id = weapon_id
	weapon = weapon_states[weapon_id] as RiftWeaponRuntime
	weapon.release_trigger()
	weapon.begin_equip()
	input_fire_edge = false
	input_reload = false
	aim_point_valid = false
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
	# Respawn/rematch restore both magazines and deploy the chosen primary.
	_rebuild_loadout(primary_weapon_id, true)
	input_fire = false
	input_fire_edge = false
	input_reload = false
	input_flags = 0
	motor_flags = 0
	slide_remaining = 0.0
	slide_cooldown = 0.0
	aim_point_valid = false

func to_snapshot(viewer_id: int = -1) -> Dictionary:
	var data := {
		"n": callsign,
		"p": position,
		"y": yaw,
		"r": pitch,
		"h": health,
		"pr": String(primary_weapon_id),
		"w": String(active_weapon_id),
		"a": weapon.ammo,
		"fc": weapon.fire_cooldown,
		"rd": weapon.reload_duration,
		"rl": weapon.reload_remaining,
		"eq": weapon.equip_remaining,
		"s": score,
		"d": deaths,
		"l": alive,
		"rs": respawn_remaining,
		"sp": spawn_protection,
		"seq": last_input_sequence,
		"b": is_bot,
		"mf": motor_flags,
		"sr": slide_remaining,
		"sc": slide_cooldown,
	}
	if viewer_id == peer_id:
		# Only the owner receives holstered ammunition and timers. Other peers get
		# the active weapon above, never another player's private slot state.
		var slots: Dictionary = {}
		for weapon_id in loadout:
			var runtime: RiftWeaponRuntime = weapon_states[weapon_id]
			slots[String(weapon_id)] = {
				"a": runtime.ammo,
				"fc": runtime.fire_cooldown,
				"rd": runtime.reload_duration,
				"rl": runtime.reload_remaining,
				"eq": runtime.equip_remaining,
			}
		data["slots"] = slots
	return data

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
	last_input_sequence = int(data.get("seq", last_input_sequence))
	is_bot = bool(data.get("b", is_bot))
	var raw_primary: Variant = data.get("pr", "")
	if raw_primary is String or raw_primary is StringName:
		var snapshot_primary := StringName(str(raw_primary))
		if Catalog.is_primary(snapshot_primary) and snapshot_primary != primary_weapon_id:
			_rebuild_loadout(snapshot_primary, false)
	# Additive v2 fields remain readable. An old snapshot without a primary cannot
	# inject a third slot; its compatible default is the original AR-7/P-11 loadout.
	var raw_weapon: Variant = data.get("w", "")
	if raw_weapon is String or raw_weapon is StringName:
		var snapshot_weapon := StringName(str(raw_weapon))
		if loadout.has(snapshot_weapon) and weapon_states.has(snapshot_weapon):
			if active_weapon_id != snapshot_weapon:
				weapon.release_trigger()
				active_weapon_id = snapshot_weapon
				weapon = weapon_states[snapshot_weapon] as RiftWeaponRuntime
				weapon.release_trigger()
	_apply_runtime_snapshot(weapon, data)
	var raw_slots: Variant = data.get("slots", {})
	if raw_slots is Dictionary:
		for key in raw_slots:
			var weapon_id := StringName(str(key))
			var slot_data: Variant = raw_slots[key]
			if weapon_states.has(weapon_id) and slot_data is Dictionary:
				_apply_runtime_snapshot(weapon_states[weapon_id], slot_data)
	# Optional defaults keep old saved/test snapshots readable; v1 network peers
	# are still rejected during join rather than silently misinterpreted.
	motor_flags = int(data.get("mf", 0))
	slide_remaining = maxf(0.0, float(data.get("sr", 0.0)))
	slide_cooldown = maxf(0.0, float(data.get("sc", 0.0)))

func _apply_runtime_snapshot(runtime: RiftWeaponRuntime, data: Dictionary) -> void:
	var ammo_value: int = runtime.ammo
	var raw_ammo: Variant = data.get("a", ammo_value)
	if raw_ammo is int or raw_ammo is float:
		ammo_value = clampi(int(raw_ammo), 0, runtime.definition.magazine_size)
	var cooldown: float = _nonnegative_snapshot_number(data, "fc", 0.0)
	var reload_left: float = _nonnegative_snapshot_number(data, "rl", runtime.reload_remaining)
	var reload_fallback: float = runtime.definition.reload_time if reload_left > 0.0 else 0.0
	var reload_total: float = _nonnegative_snapshot_number(data, "rd", reload_fallback)
	var equip_left: float = _nonnegative_snapshot_number(data, "eq", 0.0)
	runtime.apply_mirrored_state(ammo_value, cooldown, reload_left, reload_total, equip_left)

func _nonnegative_snapshot_number(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key, fallback)
	if not (value is int or value is float) or not is_finite(float(value)):
		return maxf(0.0, fallback)
	return maxf(0.0, float(value))
