class_name PlayerState
extends RefCounted
## Serializable player state. The host owns gameplay values; clients only mirror snapshots.

const Protocol = preload("res://scripts/core/protocol.gd")

var peer_id: int = -1
var callsign: String = "OPERATIVE"
var is_bot: bool = false
var position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var pitch: float = 0.0
var health: float = 100.0
var ammo: int = 12
var score: int = 0
var deaths: int = 0
var alive: bool = true
var respawn_remaining: float = 0.0
var spawn_protection: float = 0.0
var fire_cooldown: float = 0.0
var reload_remaining: float = 0.0
var last_input_sequence: int = -1
var last_input_age: float = 999.0
var last_action_id: int = 0
var input_move: Vector2 = Vector2.ZERO
var input_fire: bool = false
var input_reload: bool = false
var input_flags: int = 0
var motor_flags: int = 0
var slide_remaining: float = 0.0
var slide_cooldown: float = 0.0

func _init(id: int = -1, display_name: String = "OPERATIVE") -> void:
	peer_id = id
	callsign = Protocol.clean_callsign(display_name)

func reset_for_match(spawn: Vector3) -> void:
	score = 0
	deaths = 0
	last_input_sequence = -1
	last_input_age = 999.0
	last_action_id = 0
	input_move = Vector2.ZERO
	input_fire = false
	input_reload = false
	input_flags = 0
	motor_flags = 0
	slide_remaining = 0.0
	slide_cooldown = 0.0
	respawn(spawn)

func respawn(spawn: Vector3) -> void:
	position = spawn
	health = 100.0
	ammo = 12
	alive = true
	respawn_remaining = 0.0
	spawn_protection = 1.5
	fire_cooldown = 0.0
	reload_remaining = 0.0
	input_fire = false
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
		"a": ammo,
		"s": score,
		"d": deaths,
		"l": alive,
		"rs": respawn_remaining,
		"sp": spawn_protection,
		"rl": reload_remaining,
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
	ammo = int(data.get("a", ammo))
	score = int(data.get("s", score))
	deaths = int(data.get("d", deaths))
	alive = bool(data.get("l", alive))
	respawn_remaining = float(data.get("rs", respawn_remaining))
	spawn_protection = float(data.get("sp", spawn_protection))
	reload_remaining = float(data.get("rl", reload_remaining))
	is_bot = bool(data.get("b", is_bot))
	# Optional defaults keep old saved/test snapshots readable; v1 network peers
	# are still rejected during join rather than silently misinterpreted.
	motor_flags = int(data.get("mf", 0))
	slide_remaining = maxf(0.0, float(data.get("sr", 0.0)))
	slide_cooldown = maxf(0.0, float(data.get("sc", 0.0)))
