extends Node
## Process-wide, offline-only session configuration. No account or cloud service is used.

const Protocol = preload("res://scripts/core/protocol.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const SETTINGS_PATH = "user://riftops_settings.cfg"

enum SessionMode { SOLO, HOST, CLIENT }

var session_mode: SessionMode = SessionMode.SOLO
var callsign: String = "ROOK"
var primary_weapon: StringName = Catalog.DEFAULT_WEAPON
var host_address: String = "192.168.43.1"
var port: int = Protocol.DEFAULT_PORT
var look_sensitivity: float = 1.0
var last_error: String = ""

func _ready() -> void:
	_configure_input()
	load_settings()

func _configure_input() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_forward", KEY_UP)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_back", KEY_DOWN)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_left", KEY_LEFT)
	_add_key_action("move_right", KEY_D)
	_add_key_action("move_right", KEY_RIGHT)
	_add_key_action("fire", KEY_SPACE)
	_add_key_action("reload", KEY_R)
	_add_key_action("sprint", KEY_SHIFT)
	_add_key_action("jump", KEY_J)
	_add_key_action("crouch", KEY_C)
	_add_key_action("crouch", KEY_CTRL)
	_add_key_action("slide", KEY_V)
	_add_key_action("aim", KEY_Q)
	_add_key_action("switch", KEY_TAB)
	_add_key_action("pause", KEY_ESCAPE)

func _add_key_action(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	var event := InputEventKey.new()
	event.physical_keycode = key
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)

func begin_session(mode: SessionMode, address: String = "") -> void:
	session_mode = mode
	last_error = ""
	if not address.strip_edges().is_empty():
		host_address = address.strip_edges()
	save_settings()

func sanitize_callsign(value: String) -> String:
	callsign = Protocol.clean_callsign(value)
	return callsign

func sanitize_primary(value: StringName) -> StringName:
	primary_weapon = Catalog.sanitize_primary(value)
	return primary_weapon

func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	callsign = Protocol.clean_callsign(str(config.get_value("player", "callsign", callsign)))
	var saved_primary := str(config.get_value(
		"player", "primary_weapon", primary_weapon))
	primary_weapon = Catalog.sanitize_primary(StringName(saved_primary))
	host_address = str(config.get_value("lan", "host_address", host_address)).strip_edges()
	port = clampi(int(config.get_value("lan", "port", port)), 1024, 65535)
	look_sensitivity = clampf(float(config.get_value("player", "look_sensitivity", look_sensitivity)), 0.5, 2.0)
	if host_address.is_empty():
		host_address = "192.168.43.1"

func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("player", "callsign", callsign)
	config.set_value("player", "primary_weapon", String(primary_weapon))
	config.set_value("player", "look_sensitivity", look_sensitivity)
	config.set_value("lan", "host_address", host_address)
	config.set_value("lan", "port", port)
	config.save(SETTINGS_PATH)
