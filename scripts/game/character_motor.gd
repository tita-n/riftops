class_name RiftCharacterMotor
extends RefCounted
## Deterministic movement/stance rules shared by host simulation and local prediction.
## RiftPlayer owns CharacterBody3D collision and move_and_slide; this class owns no authority.

const Protocol = preload("res://scripts/core/protocol.gd")

const NORMAL_SPEED: float = 4.5
const SPRINT_SPEED: float = 6.8
const AIM_SPEED: float = 3.0
const CROUCH_SPEED: float = 2.3
const SLIDE_INITIAL_SPEED: float = 8.0
const SLIDE_DURATION: float = 0.65
const SLIDE_COOLDOWN: float = 1.25
const SLIDE_DECELERATION: float = 12.0
const JUMP_HEIGHT: float = 1.1
const GRAVITY: float = 18.0
const JUMP_VELOCITY: float = 6.30 # sqrt(2 * 18 * 1.1) = 6.2929; discrete-step margin.
const GROUND_ACCELERATION: float = 32.0
const GROUND_DECELERATION: float = 38.0
const AIR_ACCELERATION: float = 12.0

const STATE_SPRINTING: int = 1
const STATE_CROUCHING: int = 2
const STATE_SLIDING: int = 4
const STATE_AIMING: int = 8
const STATE_AIRBORNE: int = 16

var sprinting: bool = false
var aiming: bool = false
var crouching: bool = false
var sliding: bool = false
var slide_remaining: float = 0.0
var slide_cooldown: float = 0.0
var slide_direction: Vector3 = Vector3.FORWARD
var _airborne: bool = false

func reset() -> void:
	sprinting = false
	aiming = false
	crouching = false
	sliding = false
	slide_remaining = 0.0
	slide_cooldown = 0.0
	slide_direction = Vector3.FORWARD
	_airborne = false

func restore(flags: int, remaining: float = 0.0, cooldown: float = 0.0) -> void:
	sprinting = (flags & STATE_SPRINTING) != 0
	crouching = (flags & STATE_CROUCHING) != 0
	sliding = (flags & STATE_SLIDING) != 0
	aiming = (flags & STATE_AIMING) != 0
	_airborne = (flags & STATE_AIRBORNE) != 0
	slide_remaining = clampf(remaining, 0.0, SLIDE_DURATION)
	slide_cooldown = maxf(0.0, cooldown)
	sliding = sliding and slide_remaining > 0.0
	crouching = crouching or sliding

func snapshot_flags(on_floor: bool) -> int:
	var flags := 0
	if sprinting:
		flags |= STATE_SPRINTING
	if crouching:
		flags |= STATE_CROUCHING
	if sliding:
		flags |= STATE_SLIDING
	if aiming:
		flags |= STATE_AIMING
	if not on_floor:
		flags |= STATE_AIRBORNE
	return flags

func target_speed(action_flags: int, direction: Vector3) -> float:
	if direction.length_squared() < 0.0001:
		return 0.0
	if crouching or sliding:
		return CROUCH_SPEED
	if (action_flags & Protocol.ACTION_AIM) != 0:
		return AIM_SPEED
	if (action_flags & Protocol.ACTION_SPRINT) != 0:
		return SPRINT_SPEED
	return NORMAL_SPEED

func plan(world_direction: Vector3, current_velocity: Vector3, on_floor: bool, delta: float,
		can_move: bool, action_flags: int, edge_flags: int, can_stand: bool = true) -> Vector3:
	## Advance rules by one fixed physics step and return the velocity for move_and_slide.
	if delta <= 0.0 or not is_finite(delta):
		return current_velocity
	var direction := world_direction
	direction.y = 0.0
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	var velocity := current_velocity
	sprinting = (action_flags & Protocol.ACTION_SPRINT) != 0 and direction.length_squared() > 0.01
	aiming = (action_flags & Protocol.ACTION_AIM) != 0
	_airborne = not on_floor
	if not can_move:
		sprinting = false
		aiming = false
		sliding = false
		slide_remaining = 0.0
		if crouching and can_stand:
			crouching = false
		return Vector3.ZERO

	slide_cooldown = maxf(0.0, slide_cooldown - delta)
	var wants_crouch := (action_flags & Protocol.ACTION_CROUCH) != 0
	if on_floor and not sliding:
		if wants_crouch:
			crouching = true
		elif crouching and can_stand:
			crouching = false

	var slide_started := false
	if on_floor and (edge_flags & Protocol.ACTION_SLIDE) != 0 and not sliding \
			and slide_cooldown <= 0.0 and not wants_crouch and not aiming \
			and direction.length_squared() > 0.01:
		sliding = true
		crouching = true
		slide_started = true
		slide_remaining = SLIDE_DURATION
		slide_direction = direction.normalized()
		velocity.x = slide_direction.x * SLIDE_INITIAL_SPEED
		velocity.z = slide_direction.z * SLIDE_INITIAL_SPEED

	if sliding:
		if not slide_started:
			slide_remaining = maxf(0.0, slide_remaining - delta)
			var planar_speed := Vector2(velocity.x, velocity.z).length()
			planar_speed = move_toward(planar_speed, CROUCH_SPEED, SLIDE_DECELERATION * delta)
			velocity.x = slide_direction.x * planar_speed
			velocity.z = slide_direction.z * planar_speed
		if slide_remaining <= 0.0 and not slide_started:
			sliding = false
			slide_cooldown = SLIDE_COOLDOWN
			crouching = wants_crouch or not can_stand
	else:
		var desired := direction * target_speed(action_flags, direction)
		var acceleration := GROUND_ACCELERATION if on_floor else AIR_ACCELERATION
		if on_floor and direction.length_squared() < 0.0001:
			acceleration = GROUND_DECELERATION
		elif not on_floor and direction.length_squared() < 0.0001:
			# No automatic air braking; steering input still provides responsive air control.
			desired = Vector3(velocity.x, 0.0, velocity.z)
		velocity.x = move_toward(velocity.x, desired.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, desired.z, acceleration * delta)

	if on_floor and (edge_flags & Protocol.ACTION_JUMP) != 0 and not sliding:
		if crouching and not can_stand:
			velocity.y = minf(velocity.y, -0.5)
		else:
			crouching = false
			velocity.y = JUMP_VELOCITY
			_airborne = true
	elif on_floor and velocity.y <= 0.0:
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	return velocity

func after_move(on_floor: bool) -> void:
	_airborne = not on_floor
	if on_floor and sliding and slide_remaining <= 0.0:
		sliding = false
		slide_cooldown = SLIDE_COOLDOWN
