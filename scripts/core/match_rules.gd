class_name MatchRules
extends RefCounted
## Host-authoritative combat and match state. This class has no scene/network dependencies,
## which keeps damage, respawn, scoring and match completion deterministic and unit-testable.

const PlayerStateScript = preload("res://scripts/core/player_state.gd")
const Protocol = preload("res://scripts/core/protocol.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")

enum Phase { WAITING, COUNTDOWN, PLAYING, COMPLETE }

const MAX_HEALTH: float = 100.0
const RESPAWN_DELAY: float = 2.5
const SPAWN_PROTECTION: float = 1.5
const SCORE_LIMIT: int = 5
const MATCH_DURATION: float = 180.0
const COUNTDOWN_DURATION: float = 3.0

var phase: Phase = Phase.WAITING
var players: Dictionary = {}
var spawn_points: Array[Vector3] = []
var time_left: float = MATCH_DURATION
var countdown_left: float = 0.0
var winner_id: int = -1
var end_reason: String = ""
var events: Array[Dictionary] = []

func set_spawn_points(points: Array[Vector3]) -> void:
	spawn_points = points.duplicate()
	for state in players.values():
		if spawn_points.is_empty():
			state.position = Vector3.ZERO
		else:
			state.position = spawn_points[posmod(state.peer_id, spawn_points.size())]

func add_player(id: int, display_name: String, bot: bool = false) -> PlayerState:
	if players.has(id):
		var existing: PlayerState = players[id]
		existing.callsign = Protocol.clean_callsign(display_name)
		existing.is_bot = bot
		return existing
	var state := PlayerStateScript.new(id, display_name)
	state.is_bot = bot
	players[id] = state
	state.respawn(_spawn_for(state))
	state.spawn_protection = 0.0
	return state

func select_primary(state: PlayerState, weapon_id: StringName) -> bool:
	## Selection is a pre-match host decision, never a client-side runtime mutation.
	if phase != Phase.WAITING or not players.has(state.peer_id) or players[state.peer_id] != state:
		return false
	return state.set_primary(weapon_id)

func remove_player(id: int) -> void:
	if not players.has(id):
		return
	players.erase(id)
	record_event({"type": "player_left", "id": id})
	if phase != Phase.WAITING:
		set_waiting("OPPONENT DISCONNECTED")

func set_waiting(reason: String = "WAITING FOR OPPONENT") -> void:
	phase = Phase.WAITING
	end_reason = reason
	countdown_left = 0.0
	record_event({"type": "phase_changed", "phase": phase, "reason": reason})

func start_match() -> bool:
	if players.size() < Protocol.MAX_PLAYERS:
		return false
	phase = Phase.COUNTDOWN
	countdown_left = COUNTDOWN_DURATION
	time_left = MATCH_DURATION
	winner_id = -1
	end_reason = ""
	for state in players.values():
		state.reset_for_match(_spawn_for(state))
	record_event({"type": "match_started", "phase": phase, "countdown": countdown_left})
	return true

func tick(delta: float) -> void:
	if delta < 0.0 or not is_finite(delta):
		return
	for state in players.values():
		state.last_input_age += delta
		for weapon_id in state.weapon_states:
			var runtime: RiftWeaponRuntime = state.weapon_states[weapon_id]
			var active: bool = runtime == state.weapon
			if active and phase == Phase.PLAYING and state.alive:
				runtime.tick_equip(delta)
			var can_reload: bool = active and phase == Phase.PLAYING \
				and state.alive and runtime.equip_remaining <= 0.0
			if runtime.tick(delta, state.alive, can_reload):
				record_event({
					"type": "reloaded",
					"id": state.peer_id,
					"ammo": runtime.ammo,
					"weapon": String(weapon_id),
				})
		if phase == Phase.PLAYING:
			state.spawn_protection = maxf(0.0, state.spawn_protection - delta)

	match phase:
		Phase.COUNTDOWN:
			countdown_left = maxf(0.0, countdown_left - delta)
			if countdown_left == 0.0:
				phase = Phase.PLAYING
				record_event({"type": "phase_changed", "phase": phase, "reason": "WEAPONS FREE"})
		Phase.PLAYING:
			time_left = maxf(0.0, time_left - delta)
			for state in players.values():
				if not state.alive:
					state.respawn_remaining = maxf(0.0, state.respawn_remaining - delta)
					if state.respawn_remaining == 0.0:
						_respawn(state)
			if time_left == 0.0 and phase == Phase.PLAYING:
				_complete_match("TIME EXPIRED")

func request_switch(state: PlayerState) -> bool:
	## SWITCH/Tab is consumed only by the host. Clients wait for the next snapshot.
	if phase != Phase.PLAYING or not state.alive or not players.has(state.peer_id):
		return false
	if players[state.peer_id] != state:
		return false
	var target: StringName = Catalog.SIDEARM \
		if state.active_weapon_id != Catalog.SIDEARM else state.primary_weapon_id
	if target == state.active_weapon_id or not state.loadout.has(target):
		return false
	var previous: StringName = state.active_weapon_id
	if not state.equip_weapon(target):
		return false
	record_event({
		"type": "weapon_switched",
		"id": state.peer_id,
		"previous": String(previous),
		"weapon": String(state.active_weapon_id),
		"equip": state.weapon.equip_remaining,
	})
	return true

func try_fire(state: PlayerState, trigger_edge: bool = true) -> bool:
	var playing := phase == Phase.PLAYING
	if not playing or not state.alive:
		return false
	if state.weapon.ammo <= 0:
		request_reload(state)
		return false
	var fired: bool = state.weapon.try_fire(
		playing, state.alive, trigger_edge, state.weapon.equip_remaining <= 0.0)
	if fired and state.weapon.ammo == 0:
		request_reload(state)
	return fired

func request_reload(state: PlayerState) -> bool:
	var playing := phase == Phase.PLAYING
	if not state.weapon.request_reload(playing, state.alive, state.weapon.equip_remaining <= 0.0):
		return false
	record_event({
		"type": "reload_started",
		"id": state.peer_id,
		"weapon": String(state.active_weapon_id),
	})
	return true

func apply_damage(target_id: int, attacker_id: int, amount: Variant = null) -> Dictionary:
	if phase != Phase.PLAYING or target_id == attacker_id:
		return {}
	if not players.has(target_id) or not players.has(attacker_id):
		return {}
	var target: PlayerState = players[target_id]
	var attacker: PlayerState = players[attacker_id]
	if not target.alive or not attacker.alive:
		return {}
	var damage_amount: float = 0.0
	if amount == null:
		damage_amount = attacker.weapon.definition.damage
	elif amount is int or amount is float:
		damage_amount = float(amount)
	else:
		return {}
	if damage_amount <= 0.0 or not is_finite(damage_amount):
		return {}
	var protected := target.spawn_protection > 0.0
	var applied := 0.0 if protected else minf(damage_amount, target.health)
	if not protected:
		target.health = maxf(0.0, target.health - damage_amount)
	var hit := {
		"type": "hit",
		"attacker": attacker_id,
		"target": target_id,
		"damage": applied,
		"health": target.health,
		"protected": protected,
		"weapon": String(attacker.active_weapon_id),
	}
	if target.health == 0.0 and target.alive:
		target.alive = false
		target.deaths += 1
		target.respawn_remaining = RESPAWN_DELAY
		target.input_fire = false
		target.input_fire_edge = false
		target.input_reload = false
		target.weapon.release_trigger()
		target.input_flags = 0
		target.motor_flags = 0
		target.slide_remaining = 0.0
		target.slide_cooldown = 0.0
		attacker.score += 1
		hit["killed"] = true
		record_event({
			"type": "kill",
			"attacker": attacker_id,
			"target": target_id,
			"attacker_score": attacker.score,
			"target_deaths": target.deaths,
			"attacker_name": attacker.callsign,
			"target_name": target.callsign,
		})
		if attacker.score >= SCORE_LIMIT:
			_complete_match("SCORE LIMIT")
	return hit

func record_event(event: Dictionary) -> void:
	events.append(event.duplicate(true))

func drain_events() -> Array[Dictionary]:
	var drained := events.duplicate()
	events.clear()
	return drained

func _respawn(state: PlayerState) -> void:
	state.respawn(_spawn_for(state))
	state.spawn_protection = SPAWN_PROTECTION
	record_event({
		"type": "respawned",
		"id": state.peer_id,
		"position": state.position,
		"protection": state.spawn_protection,
	})

func _spawn_for(state: PlayerState) -> Vector3:
	if spawn_points.is_empty():
		return Vector3(0.0, 0.05, 0.0)
	var best_point := spawn_points[0]
	var best_clearance := -1.0
	for point in spawn_points:
		var nearest := INF
		for other in players.values():
			if other.peer_id == state.peer_id or not other.alive:
				continue
			nearest = minf(nearest, point.distance_to(other.position))
		if nearest == INF:
			nearest = 1000.0
		if nearest > best_clearance:
			best_clearance = nearest
			best_point = point
	return best_point + Vector3(0.0, 0.05, 0.0)

func _complete_match(reason: String) -> void:
	if phase == Phase.COMPLETE:
		return
	phase = Phase.COMPLETE
	end_reason = reason
	winner_id = -1
	var high_score := -1
	var tied := false
	for state in players.values():
		if state.score > high_score:
			high_score = state.score
			winner_id = state.peer_id
			tied = false
		elif state.score == high_score:
			tied = true
	if tied:
		winner_id = -1
	record_event({
		"type": "match_completed",
		"phase": phase,
		"winner": winner_id,
		"reason": reason,
		"scores": get_scores(),
	})

func get_scores() -> Dictionary:
	var scores: Dictionary = {}
	for id in players:
		scores[id] = players[id].score
	return scores
