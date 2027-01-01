class_name RiftWeaponRuntime
extends RefCounted
## Mutable state for one weapon owned by one player. Definition Resources are shared,
## while ammunition, timers and trigger latches are never stored on those Resources.

const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const SCHEDULE_EPSILON: float = 0.000001

var definition: RiftWeaponDefinition
var ammo: int = 0
var fire_cooldown: float = 0.0
var reload_remaining: float = 0.0
var reload_duration: float = 0.0
var equip_remaining: float = 0.0
var _elapsed: float = 0.0
var _next_fire_elapsed: float = 0.0
var _semi_latched: bool = false

func _init(weapon_id: StringName = Catalog.DEFAULT_WEAPON) -> void:
	definition = Catalog.get_definition(weapon_id)
	if definition == null:
		definition = Catalog.default_definition()
	reset()

func reset() -> void:
	ammo = definition.magazine_size
	fire_cooldown = 0.0
	reload_remaining = 0.0
	reload_duration = 0.0
	equip_remaining = 0.0
	_elapsed = 0.0
	_next_fire_elapsed = 0.0
	_semi_latched = false

func tick(delta: float, alive: bool, can_reload: bool = true) -> bool:
	## Returns true only when this active runtime completes a reload. Holstered
	## runtimes advance their fire clock but never their reload/equip clocks.
	if delta <= 0.0 or not is_finite(delta):
		return false
	_elapsed += delta
	fire_cooldown = maxf(0.0, _next_fire_elapsed - _elapsed)
	if not can_reload or reload_remaining <= 0.0:
		return false
	reload_remaining = maxf(0.0, reload_remaining - delta)
	if reload_remaining > 0.0 or not alive:
		return false
	ammo = definition.magazine_size
	reload_duration = 0.0
	return true

func tick_equip(delta: float) -> void:
	if delta > 0.0 and is_finite(delta):
		equip_remaining = maxf(0.0, equip_remaining - delta)

func begin_equip() -> void:
	cancel_reload()
	equip_remaining = definition.equip_time
	_semi_latched = false

func cancel_reload() -> void:
	reload_remaining = 0.0
	reload_duration = 0.0

func try_fire(playing: bool, alive: bool, trigger_edge: bool = true,
		fully_equipped: bool = true) -> bool:
	if not playing or not alive or not fully_equipped or equip_remaining > 0.0:
		return false
	if reload_remaining > 0.0 or ammo <= 0:
		return false
	if _elapsed + SCHEDULE_EPSILON < _next_fire_elapsed:
		return false
	if not definition.automatic and (not trigger_edge or _semi_latched):
		return false
	ammo -= 1
	var interval := definition.fire_interval()
	# Preserve a normal sub-frame overrun, but do not build catch-up debt while idle
	# or stalled for longer than one complete firing interval.
	if _next_fire_elapsed <= _elapsed - interval + SCHEDULE_EPSILON:
		_next_fire_elapsed = _elapsed
	_next_fire_elapsed += interval
	fire_cooldown = maxf(0.0, _next_fire_elapsed - _elapsed)
	if not definition.automatic:
		_semi_latched = true
	return true

func release_trigger() -> void:
	_semi_latched = false

func request_reload(playing: bool, alive: bool, fully_equipped: bool = true) -> bool:
	if not playing or not alive or not fully_equipped or equip_remaining > 0.0:
		return false
	if reload_remaining > 0.0 or ammo >= definition.magazine_size:
		return false
	reload_duration = definition.reload_time
	reload_remaining = reload_duration
	return true

func apply_mirrored_state(ammo_value: int, cooldown: float, reload_left: float,
		reload_total: float, equip_left: float = 0.0) -> void:
	## Client snapshots never schedule authoritative shots. Resetting the local time
	## base keeps the mirrored timers coherent if a component test ticks them later.
	ammo = ammo_value
	_elapsed = 0.0
	_next_fire_elapsed = maxf(0.0, cooldown)
	fire_cooldown = maxf(0.0, cooldown)
	reload_remaining = maxf(0.0, reload_left)
	reload_duration = maxf(0.0, reload_total)
	equip_remaining = maxf(0.0, equip_left)
	_semi_latched = false
