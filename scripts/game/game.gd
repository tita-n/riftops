class_name RiftGame
extends Node3D
## Session adapter: authoritative host simulation, client prediction/interpolation,
## ENet RPC transport, hitscan combat, effects, bot and match presentation.

signal leave_requested
signal fatal_error(message: String)
signal combat_event(event: Dictionary)

const Protocol = preload("res://scripts/core/protocol.gd")
const Rules = preload("res://scripts/core/match_rules.gd")
const PlayerStateScript = preload("res://scripts/core/player_state.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const SHOT_RANGE: float = 80.0
const WORLD_MASK: int = 1
const WORLD_AND_PLAYER_MASK: int = 3

var ready_players: Dictionary = {}

@onready var arena: RiftArena = $Arena
@onready var players_root: Node3D = $Players
@onready var effects: RiftEffects = $Effects
@onready var hud: RiftHUD = $HUDLayer/TouchHUD

var rules := Rules.new()
var client_states: Dictionary = {}
var player_nodes: Dictionary = {}
var remote_inputs: Dictionary = {}
var is_authority: bool = true
var local_id: int = 1
var status_text: String = "INITIALIZING"

var local_yaw: float = 0.0
var local_pitch: float = 0.0
var local_move: Vector2 = Vector2.ZERO
var local_firing: bool = false
var local_reload: bool = false
var local_action_flags: int = 0
var reload_pulse: float = 0.0
var _action_sequence: int = 0
var _pending_actions: Array[Dictionary] = []
var _automation_previous_edges: int = 0
var input_sequence: int = 0
var input_accumulator: float = 0.0
var snapshot_accumulator: float = 0.0
var client_phase: int = Rules.Phase.WAITING
var client_time_left: float = Rules.MATCH_DURATION
var client_countdown: float = 0.0
var client_winner: int = -1
var client_reason: String = ""
var has_local_snapshot: bool = false

var automation_enabled: bool = false
var automation_input: Dictionary = {}
var bot_time: float = 0.0
var _completed_shown: bool = false
var _connection_lost: bool = false
var _last_countdown_second: int = -1

func _ready() -> void:
	rules.set_spawn_points(arena.get_spawn_points())
	is_authority = GameConfig.session_mode != GameConfig.SessionMode.CLIENT
	local_id = 1 if is_authority else 0
	hud.leave_requested.connect(func() -> void: leave_requested.emit())
	hud.rematch_requested.connect(_on_rematch)
	hud.resume_requested.connect(_capture_mouse)
	hud.input_cleared.connect(_on_input_cleared)
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	match GameConfig.session_mode:
		GameConfig.SessionMode.SOLO:
			_setup_solo()
		GameConfig.SessionMode.HOST:
			_setup_host()
		GameConfig.SessionMode.CLIENT:
			_setup_client()

func _setup_solo() -> void:
	rules.add_player(1, GameConfig.callsign)
	rules.select_primary(rules.players[1], GameConfig.primary_weapon)
	rules.add_player(2, "ROOK BOT", true)
	_ensure_player_node(1, rules.players[1])
	_ensure_player_node(2, rules.players[2])
	rules.start_match()
	_sync_authority_nodes(true)
	status_text = "SOLO TRAINING  ·  OFFLINE BOT"

func _setup_host() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	rules.add_player(1, GameConfig.callsign)
	rules.select_primary(rules.players[1], GameConfig.primary_weapon)
	ready_players[1] = true
	_ensure_player_node(1, rules.players[1])
	status_text = "HOST UDP %d  ·  WAITING FOR PLAYER 2\n%s" % [GameConfig.port, _host_ip_hint()]

func _host_ip_hint() -> String:
	var addresses := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.is_valid_ip_address() and address.contains(".") and not address.begins_with("127."):
			addresses.append(address)
	if addresses.is_empty():
		return "HOST IP: SEE WI-FI HOTSPOT DETAILS"
	if addresses.size() == 1:
		return "HOST IP: " + addresses[0]
	return "HOST IPs: " + ", ".join(addresses.slice(0, mini(2, addresses.size())))

func _setup_client() -> void:
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	status_text = "CONNECTING TO\n%s:%d" % [GameConfig.host_address, GameConfig.port]
	if multiplayer.get_unique_id() > 0:
		call_deferred("_on_connected_to_server")

func _capture_mouse() -> void:
	if not DisplayServer.is_touchscreen_available() and not _connection_lost:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_peer_connected(id: int) -> void:
	if not is_authority or GameConfig.session_mode != GameConfig.SessionMode.HOST:
		return
	if rules.players.size() >= Protocol.MAX_PLAYERS and not rules.players.has(id):
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	rules.add_player(id, "OPERATIVE")
	ready_players.erase(id)
	remote_inputs[id] = Protocol.make_input(0, Vector2.ZERO, 0.0, 0.0, false, false)
	_ensure_player_node(id, rules.players[id])
	status_text = "LAN LINKED  ·  SYNCHRONIZING LOADOUT"
	_try_start_host_match()

func _try_start_host_match() -> void:
	if not is_authority or GameConfig.session_mode != GameConfig.SessionMode.HOST:
		return
	if rules.phase != Rules.Phase.WAITING or rules.players.size() != Protocol.MAX_PLAYERS:
		return
	for id in rules.players:
		if not ready_players.has(id):
			return
	rules.start_match()
	_completed_shown = false
	hud.hide_match_complete()
	_sync_authority_nodes(true)

func _on_peer_disconnected(id: int) -> void:
	if is_authority:
		remote_inputs.erase(id)
		ready_players.erase(id)
		_remove_player_node(id)
		rules.remove_player(id)
		status_text = "OPPONENT DISCONNECTED\nWAITING FOR PLAYER 2"
		_completed_shown = false
		hud.hide_match_complete()
	elif id == 1:
		_fail("HOST CONNECTION LOST")

func _on_connected_to_server() -> void:
	if is_authority or _connection_lost:
		return
	local_id = multiplayer.get_unique_id()
	status_text = "LAN LINKED  ·  SYNCING ARENA"
	rpc_id(1, "join_request", {
		"v": Protocol.VERSION,
		"name": GameConfig.callsign,
		"primary": String(GameConfig.primary_weapon),
	})

func _on_connection_failed() -> void:
	_fail("CONNECTION FAILED  ·  CHECK HOST IP, HOTSPOT AND UDP %d" % GameConfig.port)

func _on_server_disconnected() -> void:
	_fail("HOST DISCONNECTED")

func _on_input_cleared() -> void:
	local_move = Vector2.ZERO
	local_firing = false
	local_reload = false
	local_action_flags = 0
	reload_pulse = 0.0
	_pending_actions.clear()
	_release_local_weapon_trigger()

func _release_local_weapon_trigger() -> void:
	var states := rules.players if is_authority else client_states
	var state: PlayerState = states.get(local_id)
	if state != null:
		state.input_fire_edge = false
		state.weapon.release_trigger()

func _fail(message: String) -> void:
	if _connection_lost:
		return
	_connection_lost = true
	status_text = message
	if is_instance_valid(hud):
		hud.clear_input()
	local_move = Vector2.ZERO
	local_firing = false
	local_reload = false
	local_action_flags = 0
	_pending_actions.clear()
	_release_local_weapon_trigger()
	GameConfig.last_error = message
	fatal_error.emit(message)

@rpc("any_peer", "call_remote", "reliable", 0)
func join_request(profile: Dictionary) -> void:
	if not is_authority or GameConfig.session_mode != GameConfig.SessionMode.HOST:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1 or not rules.players.has(sender):
		return
	if not (profile.get("v") is int) or int(profile.get("v", -1)) != Protocol.VERSION:
		rpc_id(sender, "receive_event", {"type": "protocol_error", "message": "PROTOCOL VERSION MISMATCH"})
		call_deferred("_disconnect_peer", sender)
		return
	var state: PlayerState = rules.players[sender]
	state.callsign = Protocol.clean_callsign(str(profile.get("name", "OPERATIVE")))
	if rules.phase == Rules.Phase.WAITING:
		var requested_primary := StringName(str(profile.get("primary", Catalog.DEFAULT_WEAPON)))
		rules.select_primary(state, requested_primary)
		ready_players[sender] = true
		_try_start_host_match()
	var node: RiftPlayer = player_nodes.get(sender)
	if node != null:
		node.callsign = state.callsign
	status_text = "LAN LINKED  ·  %s" % state.callsign

func _disconnect_peer(id: int) -> void:
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.disconnect_peer(id)

@rpc("any_peer", "call_remote", "unreliable", 0)
func submit_input(packet: Dictionary) -> void:
	if not is_authority or GameConfig.session_mode == GameConfig.SessionMode.SOLO:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1 or not rules.players.has(sender) or not Protocol.valid_input(packet):
		return
	var clean := Protocol.sanitize_input(packet)
	var state: PlayerState = rules.players[sender]
	if clean.seq <= state.last_input_sequence:
		return
	state.last_input_sequence = clean.seq
	state.last_input_age = 0.0
	remote_inputs[sender] = clean

@rpc("any_peer", "call_remote", "reliable", 0)
func request_switch(request: Dictionary) -> void:
	if not is_authority or GameConfig.session_mode != GameConfig.SessionMode.HOST:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1 or not rules.players.has(sender):
		return
	if not (request.get("v") is int) or int(request.get("v", -1)) != Protocol.VERSION:
		return
	if not (request.get("action") is int) or int(request.get("action", 0)) <= 0:
		return
	var state: PlayerState = rules.players[sender]
	var action_id := int(request["action"])
	if action_id <= state.last_switch_action_id:
		return
	# Consume the id even when the match is not live so a delayed packet cannot
	# fire later. Other action bits retain their independent input deduplication.
	state.last_switch_action_id = action_id
	rules.request_switch(state)

@rpc("any_peer", "call_remote", "reliable", 0)
func request_rematch() -> void:
	if not is_authority or rules.phase != Rules.Phase.COMPLETE:
		return
	var sender := multiplayer.get_remote_sender_id()
	if GameConfig.session_mode == GameConfig.SessionMode.HOST and (sender <= 1 or not rules.players.has(sender)):
		return
	_start_rematch()

@rpc("authority", "call_remote", "unreliable", 0)
func receive_snapshot(snapshot: Dictionary) -> void:
	if is_authority or multiplayer.get_remote_sender_id() != 1 or _connection_lost:
		return
	if int(snapshot.get("v", -1)) != Protocol.VERSION:
		_fail("PROTOCOL VERSION MISMATCH")
		return
	var incoming: Variant = snapshot.get("players", {})
	if not incoming is Dictionary:
		return
	client_phase = int(snapshot.get("phase", Rules.Phase.WAITING))
	client_time_left = float(snapshot.get("time_left", Rules.MATCH_DURATION))
	client_countdown = float(snapshot.get("countdown", 0.0))
	client_winner = int(snapshot.get("winner", -1))
	client_reason = str(snapshot.get("reason", ""))
	var seen: Array[int] = []
	for key in incoming:
		var id := int(key)
		var data: Variant = incoming[key]
		if not data is Dictionary:
			continue
		seen.append(id)
		var state: PlayerState = client_states.get(id)
		if state == null:
			state = PlayerStateScript.new(id)
			client_states[id] = state
		state.apply_snapshot(data)
		var node: RiftPlayer = player_nodes.get(id)
		if node == null:
			node = _ensure_player_node(id, state)
		node.callsign = state.callsign
		node.set_state_visual(state)
		if id == local_id:
			if not has_local_snapshot:
				node.teleport(state.position, state.yaw, state.pitch)
				node.apply_motor_state(state.motor_flags, state.slide_remaining, state.slide_cooldown)
				local_yaw = state.yaw
				local_pitch = state.pitch
				has_local_snapshot = true
			else:
				var distance := node.global_position.distance_to(state.position)
				if distance > 2.0:
					node.teleport(state.position, state.yaw, state.pitch)
					node.apply_motor_state(state.motor_flags, state.slide_remaining, state.slide_cooldown)
				elif distance > 0.015:
					node.global_position = node.global_position.lerp(state.position, clampf(distance * 0.12, 0.025, 0.18))
			node.network_interpolation = false
			node.set_aim(local_yaw, local_pitch)
		else:
			node.set_network_target(state.position, state.yaw, state.pitch)
	for id in player_nodes.keys():
		if not seen.has(int(id)):
			_remove_player_node(int(id))
			client_states.erase(int(id))
	if client_phase == Rules.Phase.COMPLETE and not _completed_shown:
		_show_complete(client_winner, _client_scores(), client_reason)
	elif client_phase != Rules.Phase.COMPLETE and _completed_shown:
		_completed_shown = false
		hud.hide_match_complete()
	status_text = "LAN  ·  LIVE" if client_phase == Rules.Phase.PLAYING else "LAN  ·  SYNCED"

@rpc("authority", "call_remote", "reliable", 0)
func receive_event(event: Dictionary) -> void:
	if is_authority or multiplayer.get_remote_sender_id() != 1 or _connection_lost:
		return
	if event.get("type") == "protocol_error":
		_fail(str(event.get("message", "HOST REJECTED SESSION")))
		return
	_present_event(event)

func _physics_process(delta: float) -> void:
	if _connection_lost:
		return
	if is_authority:
		_physics_authority(delta)
	else:
		_physics_client(delta)

func _physics_authority(delta: float) -> void:
	rules.tick(delta)
	_sync_authority_nodes(false)
	var local_packet := _sample_local_input(delta) if rules.players.has(local_id) else {}
	for id in rules.players:
		var state: PlayerState = rules.players[id]
		var packet: Dictionary = {}
		if state.is_bot:
			packet = _bot_input(state, delta)
		elif id == local_id:
			packet = local_packet
		else:
			packet = remote_inputs.get(id, {})
		_apply_authority_input(state, packet, delta)
	for id in rules.players:
		var state: PlayerState = rules.players[id]
		if state.input_fire:
			_authoritative_fire(id, state.input_fire_edge)
		state.input_fire_edge = false
	for event in rules.drain_events():
		_broadcast_event(event)
	if GameConfig.session_mode == GameConfig.SessionMode.HOST:
		snapshot_accumulator += delta
		if snapshot_accumulator >= 1.0 / Protocol.SNAPSHOT_HZ:
			snapshot_accumulator = 0.0
			_send_snapshot()

func _physics_client(delta: float) -> void:
	var packet := _sample_local_input(delta)
	var state: PlayerState = client_states.get(local_id)
	var node: RiftPlayer = player_nodes.get(local_id)
	if node != null and state != null:
		node.set_aim(local_yaw, local_pitch)
		var can_move := client_phase == Rules.Phase.PLAYING and state.alive and not hud.is_menu_open()
		node.move_with_input(local_move, local_yaw, delta, can_move, packet)
	if local_id <= 0 or not multiplayer.has_multiplayer_peer():
		return
	input_accumulator += delta
	if input_accumulator >= 1.0 / Protocol.INPUT_HZ:
		input_accumulator = 0.0
		var wire_packet := packet.duplicate(true)
		if not _pending_actions.is_empty():
			var action: Dictionary = _pending_actions.pop_front()
			wire_packet["edges"] = action["edges"]
			wire_packet["action"] = action["action"]
		else:
			wire_packet["edges"] = 0
			wire_packet["action"] = 0
		wire_packet["seq"] = input_sequence
		input_sequence += 1
		rpc_id(1, "submit_input", wire_packet)

func _sample_local_input(delta: float) -> Dictionary:
	var look := hud.consume_look()
	if not hud.is_menu_open():
		local_yaw = wrapf(local_yaw - look.x, -PI, PI)
		local_pitch = clampf(local_pitch - look.y, Protocol.MIN_PITCH, Protocol.MAX_PITCH)
	var keyboard := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	local_move = (hud.get_move_input() + keyboard).limit_length(1.0)
	local_firing = hud.is_firing() or Input.is_action_pressed("fire")
	var reload_now := hud.consume_reload() or Input.is_action_just_pressed("reload")
	if reload_now:
		reload_pulse = 0.20
	else:
		reload_pulse = maxf(0.0, reload_pulse - delta)
	local_reload = reload_now or reload_pulse > 0.0
	local_action_flags = 0
	if hud.is_action_held(Protocol.ACTION_SPRINT) or Input.is_action_pressed("sprint"):
		local_action_flags |= Protocol.ACTION_SPRINT
	if hud.is_action_held(Protocol.ACTION_CROUCH) or Input.is_action_pressed("crouch"):
		local_action_flags |= Protocol.ACTION_CROUCH
	if hud.is_action_held(Protocol.ACTION_AIM) or Input.is_action_pressed("aim"):
		local_action_flags |= Protocol.ACTION_AIM
	var edge_flags := hud.consume_action_edges()
	if Input.is_action_just_pressed("jump"):
		edge_flags |= Protocol.ACTION_JUMP
	if Input.is_action_just_pressed("slide"):
		edge_flags |= Protocol.ACTION_SLIDE
	if Input.is_action_just_pressed("switch"):
		edge_flags |= Protocol.ACTION_SWITCH
	if hud.is_menu_open():
		local_move = Vector2.ZERO
		local_firing = false
		local_reload = false
		local_action_flags = 0
		edge_flags = 0
	if automation_enabled:
		local_move = Vector2(float(automation_input.get("x", 0.0)), float(automation_input.get("y", 0.0))).limit_length(1.0)
		local_yaw = wrapf(float(automation_input.get("yaw", local_yaw)), -PI, PI)
		local_pitch = clampf(float(automation_input.get("pitch", local_pitch)), Protocol.MIN_PITCH, Protocol.MAX_PITCH)
		local_firing = bool(automation_input.get("fire", false))
		local_reload = bool(automation_input.get("reload", false))
		local_action_flags = 0
		if bool(automation_input.get("sprint", false)):
			local_action_flags |= Protocol.ACTION_SPRINT
		if bool(automation_input.get("crouch", false)):
			local_action_flags |= Protocol.ACTION_CROUCH
		if bool(automation_input.get("aim", false)):
			local_action_flags |= Protocol.ACTION_AIM
		var requested_edges := 0
		if bool(automation_input.get("jump", false)):
			requested_edges |= Protocol.ACTION_JUMP
		if bool(automation_input.get("slide", false)):
			requested_edges |= Protocol.ACTION_SLIDE
		if bool(automation_input.get("switch", false)):
			requested_edges |= Protocol.ACTION_SWITCH
		edge_flags = requested_edges & ~_automation_previous_edges
		_automation_previous_edges = requested_edges
	else:
		_automation_previous_edges = 0
	if edge_flags != 0:
		_action_sequence += 1
		if not is_authority:
			_pending_actions.append({"edges": edge_flags, "action": _action_sequence})
			if _pending_actions.size() > 16:
				_pending_actions.pop_front()
			if (edge_flags & Protocol.ACTION_SWITCH) != 0 and local_id > 0 \
					and multiplayer.has_multiplayer_peer():
				# Reliable delivery covers a dropped unreliable input packet. The host
				# deduplicates this id against the ordinary input edge.
				rpc_id(1, "request_switch", {"v": Protocol.VERSION, "action": _action_sequence})
	var aim_point: Variant = null
	if automation_enabled and automation_input.get("aim_point", null) is Vector3:
		aim_point = automation_input["aim_point"]
	else:
		var local_node: RiftPlayer = player_nodes.get(local_id)
		if local_node != null:
			aim_point = local_node.get_camera_aim_point(SHOT_RANGE)
	return Protocol.make_input(0, local_move, local_yaw, local_pitch, local_firing, local_reload,
		local_action_flags, edge_flags, _action_sequence if edge_flags != 0 else 0, aim_point)

func _apply_authority_input(state: PlayerState, packet: Dictionary, delta: float) -> void:
	var timed_out := not state.is_bot and state.peer_id != local_id and state.last_input_age > Protocol.INPUT_TIMEOUT
	var motor_packet := packet.duplicate(true)
	var switch_requested := false
	if packet.is_empty() or timed_out:
		state.input_move = Vector2.ZERO
		state.input_fire = false
		state.input_fire_edge = false
		state.input_reload = false
		state.input_flags = 0
		state.weapon.release_trigger()
		motor_packet = {"flags": 0, "edges": 0}
	else:
		state.input_move = Vector2(float(packet.get("x", 0.0)), float(packet.get("y", 0.0))).limit_length(1.0)
		state.yaw = wrapf(float(packet.get("yaw", state.yaw)), -PI, PI)
		state.pitch = clampf(float(packet.get("pitch", state.pitch)), Protocol.MIN_PITCH, Protocol.MAX_PITCH)
		var fire_now := bool(packet.get("fire", false))
		state.input_fire_edge = fire_now and not state.input_fire
		state.input_fire = fire_now
		if not fire_now:
			state.weapon.release_trigger()
		state.input_reload = bool(packet.get("reload", false))
		state.input_flags = int(packet.get("flags", 0)) & Protocol.HELD_ACTION_MASK
		var action_id := int(packet.get("action", 0))
		var edges := int(packet.get("edges", 0))
		if (edges & Protocol.ACTION_SWITCH) != 0 and action_id > state.last_switch_action_id:
			state.last_switch_action_id = action_id
			switch_requested = true
		# SWITCH never reaches the motor as a held/edge movement action.
		motor_packet["edges"] = edges & ~Protocol.ACTION_SWITCH
		if action_id <= 0 or action_id <= state.last_action_id:
			motor_packet["edges"] = 0
		else:
			state.last_action_id = action_id
	var node: RiftPlayer = player_nodes.get(state.peer_id)
	if node == null:
		state.input_fire_edge = false
		state.aim_point_valid = false
		return
	node.set_aim(state.yaw, state.pitch)
	node.active_weapon_id = state.active_weapon_id
	var can_move := rules.phase == Rules.Phase.PLAYING and state.alive
	if state.peer_id == local_id and hud.is_menu_open():
		state.input_move = Vector2.ZERO
		state.input_fire = false
		state.input_fire_edge = false
		state.input_flags = 0
		state.weapon.release_trigger()
		motor_packet["flags"] = 0
		motor_packet["edges"] = 0
		switch_requested = false
		can_move = false
	node.move_with_input(state.input_move, state.yaw, delta, can_move, motor_packet)
	state.position = node.global_position
	state.motor_flags = node.motor_flags
	state.slide_remaining = node.motor.slide_remaining
	state.slide_cooldown = node.motor.slide_cooldown
	# Stage one input is only a point. Local/bot fallback rays and legacy remote
	# fallback directions are computed here from host-owned transforms as well.
	var supplied_aim: Variant = packet.get("ap", null)
	if supplied_aim is Vector3 and supplied_aim.is_finite():
		state.aim_point = supplied_aim
		state.aim_point_valid = true
	elif state.peer_id == local_id or state.is_bot:
		state.aim_point = node.get_camera_aim_point(SHOT_RANGE)
		state.aim_point_valid = true
	else:
		var fallback_muzzle := node.get_authoritative_muzzle_position(state.active_weapon_id)
		state.aim_point = fallback_muzzle + node.get_aim_direction() * SHOT_RANGE
		state.aim_point_valid = true
	if switch_requested:
		rules.request_switch(state)
		node.active_weapon_id = state.active_weapon_id
	if state.input_reload:
		rules.request_reload(state)
	state.input_reload = false

func _muzzle_is_blocked(node: RiftPlayer, muzzle: Vector3) -> bool:
	## Reject both a muzzle embedded in world geometry and one separated from the
	## operative by cover. This closes the inside-mesh/backface raycast loophole.
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var sphere := SphereShape3D.new()
	sphere.radius = 0.08
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = sphere
	shape_query.transform = Transform3D(Basis.IDENTITY, muzzle)
	shape_query.collision_mask = WORLD_MASK
	shape_query.exclude = [node.get_rid()]
	if not space.intersect_shape(shape_query, 1).is_empty():
		return true
	var chest := node.global_position + Vector3(0.0, 1.25, 0.0)
	var cover_query := PhysicsRayQueryParameters3D.create(chest, muzzle, WORLD_MASK)
	cover_query.exclude = [node.get_rid()]
	cover_query.collide_with_areas = false
	cover_query.collide_with_bodies = true
	return not space.intersect_ray(cover_query).is_empty()

func _authoritative_fire(id: int, trigger_edge: bool) -> void:
	var state: PlayerState = rules.players[id]
	var node: RiftPlayer = player_nodes.get(id)
	if node == null or not state.aim_point_valid:
		return
	# Stage two: only this host-derived muzzle and the selected point define the ray.
	var origin := node.get_authoritative_muzzle_position(state.active_weapon_id)
	if _muzzle_is_blocked(node, origin):
		return
	var to_aim := state.aim_point - origin
	if to_aim.length() < 0.05 or not to_aim.is_finite():
		return
	if not rules.try_fire(state, trigger_edge):
		return
	var direction := to_aim.normalized()
	var endpoint := origin + direction * minf(to_aim.length(), SHOT_RANGE)
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint, WORLD_AND_PLAYER_MASK)
	query.exclude = [node.get_rid()]
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	var target_id := -1
	var hit_event: Dictionary = {}
	if not result.is_empty():
		endpoint = result.position
		var collider: Object = result.collider
		if collider is RiftPlayer:
			var target := collider as RiftPlayer
			if target.player_id != id:
				target_id = target.player_id
				hit_event = rules.apply_damage(target_id, id)
				if not hit_event.is_empty():
					hit_event["position"] = endpoint
	var shot := {
		"type": "shot",
		"attacker": id,
		"weapon": String(state.active_weapon_id),
		"origin": origin,
		"end": endpoint,
		"target": target_id,
	}
	_broadcast_event(shot)
	if not hit_event.is_empty():
		_broadcast_event(hit_event)

func _send_snapshot() -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	for peer_id in multiplayer.get_peers():
		var states: Dictionary = {}
		for id in rules.players:
			# Personalize only the owner payload; all other players receive active
			# weapon identity/state without private holstered slot ammunition.
			states[id] = rules.players[id].to_snapshot(int(peer_id))
		var snapshot := {
			"v": Protocol.VERSION,
			"phase": rules.phase,
			"time_left": rules.time_left,
			"countdown": rules.countdown_left,
			"winner": rules.winner_id,
			"reason": rules.end_reason,
			"players": states,
		}
		rpc_id(int(peer_id), "receive_snapshot", snapshot)

func _broadcast_event(event: Dictionary) -> void:
	_present_event(event)
	if GameConfig.session_mode == GameConfig.SessionMode.HOST and multiplayer.has_multiplayer_peer():
		rpc("receive_event", event)

func _present_event(event: Dictionary) -> void:
	combat_event.emit(event)
	var event_type := str(event.get("type", ""))
	match event_type:
		"shot":
			var attacker_id := int(event.get("attacker", -1))
			var node: RiftPlayer = player_nodes.get(attacker_id)
			if node != null:
				node.play_shot()
			var origin: Vector3 = event.get("origin", Vector3.ZERO)
			var endpoint: Vector3 = event.get("end", origin)
			effects.spawn_shot(origin, endpoint)
			effects.play_sound("rifle", origin, true)
		"hit":
			var attacker_id := int(event.get("attacker", -1))
			var target_id := int(event.get("target", -1))
			var killed := bool(event.get("killed", false))
			if attacker_id == local_id:
				hud.show_hit_marker(killed)
				effects.play_sound("hit")
			if target_id == local_id:
				hud.flash_damage()
				effects.play_sound("hit")
		"kill":
			var attacker_id := int(event.get("attacker", -1))
			var target_id := int(event.get("target", -1))
			hud.add_kill_feed("%s  ×  %s" % [event.get("attacker_name", "OPERATIVE"), event.get("target_name", "OPERATIVE")])
			if attacker_id == local_id:
				hud.announce("ELIMINATION  +1", 1.5)
				effects.play_sound("kill")
			if target_id == local_id:
				hud.announce("ELIMINATED  ·  REDEPLOYING", 2.0)
		"reload_started":
			if int(event.get("id", -1)) == local_id:
				effects.play_sound("reload")
		"respawned":
			var id := int(event.get("id", -1))
			var node: RiftPlayer = player_nodes.get(id)
			if node != null and not is_authority:
				node.teleport(event.get("position", node.global_position), node.aim_yaw, node.aim_pitch)
			if id == local_id:
				hud.announce("REDEPLOYED  ·  PROTECTED", 1.4)
				effects.play_sound("respawn")
		"match_started":
			_completed_shown = false
			hud.hide_match_complete()
			hud.announce("MATCH INITIALIZING", 1.4)
			effects.play_sound("countdown")
		"phase_changed":
			var phase := int(event.get("phase", Rules.Phase.WAITING))
			if phase == Rules.Phase.PLAYING:
				hud.announce(str(event.get("reason", "WEAPONS FREE")), 1.5)
				effects.play_sound("countdown")
			elif phase == Rules.Phase.WAITING:
				status_text = str(event.get("reason", "WAITING FOR OPPONENT"))
		"match_completed":
			client_phase = Rules.Phase.COMPLETE
			client_winner = int(event.get("winner", -1))
			client_reason = str(event.get("reason", "MATCH COMPLETE"))
			_show_complete(client_winner, event.get("scores", {}), client_reason)
		"player_left":
			hud.add_kill_feed("OPERATIVE DISCONNECTED")
		"protocol_error":
			_fail(str(event.get("message", "PROTOCOL ERROR")))

func _show_complete(winner_id: int, scores: Dictionary, reason: String) -> void:
	if _completed_shown:
		return
	_completed_shown = true
	var names: Dictionary = {}
	var source := rules.players if is_authority else client_states
	for id in source:
		names[id] = source[id].callsign
	if scores.is_empty():
		scores = _client_scores()
	hud.show_match_complete(winner_id, local_id, scores, names, reason)
	status_text = "MATCH COMPLETE  ·  " + reason

func _client_scores() -> Dictionary:
	var scores: Dictionary = {}
	for id in client_states:
		scores[id] = client_states[id].score
	return scores

func _on_rematch() -> void:
	if GameConfig.session_mode == GameConfig.SessionMode.CLIENT:
		if local_id > 0:
			rpc_id(1, "request_rematch", {})
			status_text = "REMATCH REQUESTED  ·  WAITING FOR HOST"
	else:
		_start_rematch()

func _start_rematch() -> void:
	if rules.phase != Rules.Phase.COMPLETE:
		status_text = "REMATCH IS AVAILABLE AFTER THE MATCH"
		return
	if not rules.start_match():
		status_text = "REMATCH NEEDS TWO PLAYERS"
		return
	_completed_shown = false
	hud.hide_match_complete()
	_sync_authority_nodes(true)
	status_text = "REMATCH  ·  DEPLOYING"
	if GameConfig.session_mode == GameConfig.SessionMode.CLIENT:
		client_phase = Rules.Phase.COUNTDOWN

func _ensure_player_node(id: int, state: PlayerState) -> RiftPlayer:
	if player_nodes.has(id):
		return player_nodes[id]
	var node := PLAYER_SCENE.instantiate() as RiftPlayer
	var local := id == local_id
	var color := Color("20e3d4") if local else Color("ff5b55")
	if state.is_bot:
		color = Color("ffb84d")
	node.configure(id, state.callsign, local, color)
	node.name = "Player%d" % id
	players_root.add_child(node)
	node.teleport(state.position, state.yaw, state.pitch)
	node.network_interpolation = not is_authority and not local
	node.set_state_visual(state)
	player_nodes[id] = node
	return node

func _remove_player_node(id: int) -> void:
	if not player_nodes.has(id):
		return
	var node: RiftPlayer = player_nodes[id]
	player_nodes.erase(id)
	if is_instance_valid(node):
		players_root.remove_child(node)
		node.queue_free()

func _sync_authority_nodes(force_teleport: bool) -> void:
	for id in rules.players:
		var state: PlayerState = rules.players[id]
		var node: RiftPlayer = player_nodes.get(id)
		if node == null:
			node = _ensure_player_node(id, state)
		if force_teleport:
			node.teleport(state.position, state.yaw, state.pitch)
		else:
			var distance := node.global_position.distance_to(state.position)
			if distance > 0.001:
				node.global_position = state.position
				if distance > 0.25:
					node.velocity = Vector3.ZERO
			node.set_aim(state.yaw, state.pitch)
		node.set_state_visual(state)

func _bot_input(state: PlayerState, delta: float) -> Dictionary:
	bot_time += delta
	var target: PlayerState = null
	var best_distance := INF
	for id in rules.players:
		if id == state.peer_id:
			continue
		var candidate: PlayerState = rules.players[id]
		if not candidate.alive:
			continue
		var distance := state.position.distance_to(candidate.position)
		if distance < best_distance:
			best_distance = distance
			target = candidate
	if target == null:
		return Protocol.make_input(0, Vector2.ZERO, state.yaw, state.pitch, false, false)
	var offset := target.position - state.position
	var direction := offset.normalized()
	var desired_yaw := atan2(-direction.x, -direction.z) + sin(bot_time * 1.7) * 0.018
	var desired_pitch := atan2(direction.y, Vector2(direction.x, direction.z).length())
	var new_yaw := lerp_angle(state.yaw, desired_yaw, clampf(delta * 3.4, 0.0, 1.0))
	var new_pitch := lerpf(state.pitch, desired_pitch, clampf(delta * 3.4, 0.0, 1.0))
	var local_direction := direction.rotated(Vector3.UP, -new_yaw)
	var move := Vector2(local_direction.x, local_direction.z)
	var strafe := sin(bot_time * 1.35) * 0.72
	if best_distance > 10.0:
		move += Vector2(strafe, 0.0)
	elif best_distance < 5.0:
		move = -move + Vector2(strafe, 0.0)
	else:
		move = Vector2(strafe, 0.0)
	var aim_error := absf(wrapf(desired_yaw - new_yaw, -PI, PI))
	var firing := best_distance < 32.0 and aim_error < 0.13 and fmod(bot_time, 2.4) < 1.55
	return Protocol.make_input(
		0, move.limit_length(1.0), new_yaw, new_pitch, firing, state.weapon.ammo <= 0,
		0, 0, 0, target.position + Vector3(0.0, 1.0, 0.0))

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("pause") and not _connection_lost:
		hud.toggle_menu()
	var states := rules.players if is_authority else client_states
	var local: PlayerState = states.get(local_id)
	var phase := rules.phase if is_authority else client_phase
	var time_left := rules.time_left if is_authority else client_time_left
	var countdown := rules.countdown_left if is_authority else client_countdown
	hud.update_state(local, states, phase, time_left, countdown, status_text, local_id)
	if phase == Rules.Phase.COMPLETE and not _completed_shown:
		_show_complete(rules.winner_id if is_authority else client_winner, rules.get_scores() if is_authority else _client_scores(), rules.end_reason if is_authority else client_reason)
	if phase == Rules.Phase.COUNTDOWN:
		var second := ceili(countdown)
		if second != _last_countdown_second and second > 0:
			_last_countdown_second = second
			effects.play_sound("countdown")
	else:
		_last_countdown_second = -1

func set_automation_input(packet: Dictionary) -> void:
	## Local test harness only; remote peers cannot invoke this method through RPC.
	automation_enabled = true
	automation_input = packet.duplicate(true)

func clear_automation() -> void:
	automation_enabled = false
	automation_input.clear()
	_automation_previous_edges = 0

func _exit_tree() -> void:
	_pending_actions.clear()
	_release_local_weapon_trigger()
	if is_instance_valid(hud):
		hud.clear_input()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
