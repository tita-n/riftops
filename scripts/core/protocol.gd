class_name RiftProtocol
extends RefCounted
## Shared wire-format constants and defensive validation for untrusted LAN packets.

const VERSION: int = 1
const DEFAULT_PORT: int = 4757
const MAX_PLAYERS: int = 2
const INPUT_HZ: float = 30.0
const SNAPSHOT_HZ: float = 20.0
const INPUT_TIMEOUT: float = 0.75
const MAX_CALLSIGN_LENGTH: int = 12
const MIN_PITCH: float = -1.15
const MAX_PITCH: float = 1.15

static func clean_callsign(value: String) -> String:
	var cleaned := value.strip_edges()
	if cleaned.is_empty():
		return "OPERATIVE"
	cleaned = cleaned.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
	if cleaned.is_empty():
		return "OPERATIVE"
	if cleaned.length() > MAX_CALLSIGN_LENGTH:
		cleaned = cleaned.substr(0, MAX_CALLSIGN_LENGTH)
	return cleaned

static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func valid_input(packet: Dictionary) -> bool:
	if not (packet.get("v") is int) or int(packet.get("v", -1)) != VERSION:
		return false
	if not (packet.get("seq") is int) or int(packet.get("seq", -1)) < 0:
		return false
	for key in ["x", "y", "yaw", "pitch"]:
		if not _is_number(packet.get(key)):
			return false
	if absf(float(packet["x"])) > 1.0 or absf(float(packet["y"])) > 1.0:
		return false
	if absf(float(packet["pitch"])) > MAX_PITCH:
		return false
	if not (packet.get("fire") is bool) or not (packet.get("reload") is bool):
		return false
	return true

static func sanitize_input(packet: Dictionary) -> Dictionary:
	# Call valid_input first. This function only canonicalises already validated values.
	var move := Vector2(float(packet["x"]), float(packet["y"]))
	if move.length() > 1.0:
		move = move.normalized()
	return {
		"v": VERSION,
		"seq": int(packet["seq"]),
		"x": move.x,
		"y": move.y,
		"yaw": wrapf(float(packet["yaw"]), -PI, PI),
		"pitch": clampf(float(packet["pitch"]), MIN_PITCH, MAX_PITCH),
		"fire": bool(packet["fire"]),
		"reload": bool(packet["reload"]),
	}

static func make_input(sequence: int, move: Vector2, yaw: float, pitch: float, firing: bool, reloading: bool) -> Dictionary:
	if move.length() > 1.0:
		move = move.normalized()
	return {
		"v": VERSION,
		"seq": maxi(0, sequence),
		"x": clampf(move.x, -1.0, 1.0),
		"y": clampf(move.y, -1.0, 1.0),
		"yaw": wrapf(yaw, -PI, PI),
		"pitch": clampf(pitch, MIN_PITCH, MAX_PITCH),
		"fire": firing,
		"reload": reloading,
	}

static func phase_name(phase: int) -> String:
	match phase:
		0:
			return "WAITING"
		1:
			return "COUNTDOWN"
		2:
			return "LIVE"
		3:
			return "COMPLETE"
		_:
			return "UNKNOWN"
