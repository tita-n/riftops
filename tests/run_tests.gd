extends SceneTree
## Dependency-free unit/component runner. Produces console and JUnit XML evidence.

const Protocol = preload("res://scripts/core/protocol.gd")
const Rules = preload("res://scripts/core/match_rules.gd")
const PlayerStateScript = preload("res://scripts/core/player_state.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const DefinitionScript = preload("res://scripts/core/weapon_definition.gd")
const WeaponRuntime = preload("res://scripts/core/weapon_runtime.gd")
const Motor = preload("res://scripts/game/character_motor.gd")
const ConfigScript = preload("res://scripts/autoload/game_config.gd")

var passed: int = 0
var failed: int = 0
var current_test: String = "startup"
var results: Array[Dictionary] = []
var started_ms: int = 0

func _initialize() -> void:
	create_timer(90.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("UNIT_TEST_WATCHDOG timeout; test driver did not finish")
	quit(2)

func _run() -> void:
	started_ms = Time.get_ticks_msec()
	_test_protocol()
	_test_motor()
	_test_match_flow()
	_test_weapon_definitions()
	_test_loadout_switching()
	_test_weapon()
	_test_weapon_cadence()
	_test_semi_automatic()
	_test_damage_and_respawn()
	_test_match_completion()
	_test_snapshot()
	_test_resources()
	await _test_multi_touch()
	await _test_hud_layout()
	await _test_connection_loss_cleanup()
	await _test_menu_layout()
	_write_report()
	var elapsed := (Time.get_ticks_msec() - started_ms) / 1000.0
	print("UNIT_RESULT passed=%d failed=%d elapsed=%.3fs" % [passed, failed, elapsed])
	quit(0 if failed == 0 else 1)

func check(condition: bool, message: String) -> void:
	results.append({"suite": current_test, "name": message, "passed": condition})
	if condition:
		passed += 1
		print("PASS [%s] %s" % [current_test, message])
	else:
		failed += 1
		printerr("FAIL [%s] %s" % [current_test, message])

func equal(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])

func approx(actual: float, expected: float, message: String, epsilon: float = 0.001) -> void:
	check(absf(actual - expected) <= epsilon, "%s (expected %.4f, got %.4f)" % [message, expected, actual])

func _test_protocol() -> void:
	current_test = "protocol"
	var cleaned := Protocol.clean_callsign("  ALPHA\nBRAVO\tCHARLIEDELTA  ")
	check(not cleaned.contains("\n") and not cleaned.contains("\t"), "callsign removes control whitespace")
	check(cleaned.length() <= Protocol.MAX_CALLSIGN_LENGTH, "callsign enforces length limit")
	equal(Protocol.clean_callsign("  "), "OPERATIVE", "empty callsign has offline default")
	var packet := Protocol.make_input(7, Vector2(0.8, 0.8), 0.4, 0.2, true, false)
	check(Protocol.valid_input(packet), "valid input packet accepted")
	var clean := Protocol.sanitize_input(packet)
	approx(Vector2(clean["x"], clean["y"]).length(), 1.0, "diagonal movement normalised")
	packet["v"] = Protocol.VERSION + 1
	check(not Protocol.valid_input(packet), "wrong protocol version rejected")
	packet = Protocol.make_input(1, Vector2.ZERO, 0.0, 0.0, false, false)
	packet["v"] = "1"
	check(not Protocol.valid_input(packet), "non-integer version rejected without conversion errors")
	packet = Protocol.make_input(1, Vector2.ZERO, 0.0, 0.0, false, false)
	packet["pitch"] = NAN
	check(not Protocol.valid_input(packet), "NaN aim rejected")
	packet["pitch"] = 0.0
	packet["x"] = 1.5
	check(not Protocol.valid_input(packet), "out-of-range movement rejected")
	packet = Protocol.make_input(1, Vector2.ZERO, 0.0, 0.0, false, false)
	packet["fire"] = 1
	check(not Protocol.valid_input(packet), "non-boolean fire flag rejected")
	packet = Protocol.make_input(-4, Vector2(2.0, -2.0), 20.0, 4.0, false, false)
	check(Protocol.valid_input(packet), "canonical maker emits valid bounded packet")
	equal(packet["seq"], 0, "negative sequence canonicalised")
	approx(packet["pitch"], Protocol.MAX_PITCH, "pitch clamped")
	check(absf(float(packet["yaw"])) <= PI, "yaw wrapped")
	packet = Protocol.make_input(8, Vector2.ONE, 0.0, 0.0, false, false,
		Protocol.ACTION_SPRINT | Protocol.ACTION_AIM, Protocol.ACTION_JUMP, 9)
	check(Protocol.valid_input(packet), "held and edge action flags accepted")
	equal(Protocol.sanitize_input(packet)["action"], 9, "action edge identity round-trip")
	packet["flags"] = Protocol.ACTION_JUMP
	check(not Protocol.valid_input(packet), "edge-only bit rejected from held flags")
	packet = Protocol.make_input(8, Vector2.ZERO, 0.0, 0.0, false, false, 0, Protocol.ACTION_JUMP, 0)
	check(not Protocol.valid_input(packet), "edge without identity rejected")
	packet["action"] = 4
	packet["edges"] = Protocol.ACTION_SPRINT
	check(not Protocol.valid_input(packet), "held-only bit rejected from edge flags")
	var aim_packet := Protocol.make_input(
		9, Vector2.ZERO, 0.0, 0.0, true, false, 0, 0, 0, Vector3(1, 2, 3))
	check(Protocol.valid_input(aim_packet), "finite camera aim point accepted")
	equal(Protocol.sanitize_input(aim_packet)["ap"], Vector3(1, 2, 3), "aim point round-trip")
	aim_packet["ap"] = Vector3(NAN, 0, 0)
	check(not Protocol.valid_input(aim_packet), "non-finite aim point rejected")
	aim_packet["ap"] = Vector3(513, 0, 0)
	check(not Protocol.valid_input(aim_packet), "out-of-bounds aim point rejected")

func _test_motor() -> void:
	current_test = "motor"
	var dt := 1.0 / 60.0
	var motor := Motor.new()
	var velocity := Vector3.ZERO
	for index in range(60):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, 0, 0)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.NORMAL_SPEED, "normal movement reaches 4.5 m/s", 0.01)
	motor.reset()
	velocity = Vector3.ZERO
	for index in range(60):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, 0)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.SPRINT_SPEED, "sprint reaches 6.8 m/s", 0.01)
	check(motor.sprinting, "sprint state is driven")
	motor.reset()
	velocity = Vector3.ZERO
	for index in range(60):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT | Protocol.ACTION_AIM, 0)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.AIM_SPEED, "aim overrides sprint at 3.0 m/s", 0.01)
	check(motor.aiming, "aim state is driven")
	motor.reset()
	velocity = Vector3.ZERO
	for index in range(60):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_CROUCH, 0)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.CROUCH_SPEED, "crouch reaches 2.3 m/s", 0.01)
	check(motor.crouching, "crouch state is driven")
	velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, 0, 0, false)
	check(motor.crouching, "low ceiling prevents standing")
	velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, 0, 0, true)
	check(not motor.crouching, "clear ceiling permits standing")
	motor.reset()
	velocity = motor.plan(Vector3.ZERO, Vector3.ZERO, true, dt, true, 0, Protocol.ACTION_JUMP)
	check(velocity.y > 6.0, "jump applies responsive upward impulse")
	var height := velocity.y * dt
	for index in range(120):
		velocity = motor.plan(Vector3.ZERO, velocity, false, dt, true, 0, 0)
		height += velocity.y * dt
		if velocity.y <= 0.0:
			break
	approx(height, Motor.JUMP_HEIGHT, "ballistic jump reaches approximately 1.1 m", 0.08)
	velocity = motor.plan(Vector3.FORWARD, Vector3(4.5, 0, 0), false, dt, true, 0, 0)
	check(velocity.z < 0.0 and velocity.y < 0.0, "air control steers while gravity remains active")
	motor.reset()
	velocity = motor.plan(Vector3.FORWARD, Vector3.ZERO, true, dt, true, Protocol.ACTION_SPRINT, Protocol.ACTION_SLIDE)
	approx(Vector2(velocity.x, velocity.z).length(), Motor.SLIDE_INITIAL_SPEED, "slide starts at 8.0 m/s", 0.01)
	check(motor.sliding and motor.crouching, "slide enters low collision stance")
	var slide_steps := 1
	while motor.sliding and slide_steps < 60:
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, 0)
		slide_steps += 1
	approx(slide_steps * dt, Motor.SLIDE_DURATION, "slide lasts approximately 0.65 s", 0.025)
	approx(motor.slide_cooldown, Motor.SLIDE_COOLDOWN, "slide starts 1.25 s post-slide cooldown", 0.001)
	velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, Protocol.ACTION_SLIDE)
	check(not motor.sliding, "slide cannot restart during cooldown")
	for index in range(75):
		velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, 0)
	approx(motor.slide_cooldown, 0.0, "slide cooldown expires", 0.001)
	velocity = motor.plan(Vector3.FORWARD, velocity, true, dt, true, Protocol.ACTION_SPRINT, Protocol.ACTION_SLIDE)
	check(motor.sliding, "slide can restart after cooldown")

func _make_rules() -> MatchRules:
	var rules := Rules.new()
	var points: Array[Vector3] = [Vector3(-10, 0, -10), Vector3(10, 0, -10), Vector3(10, 0, 10), Vector3(-10, 0, 10)]
	rules.set_spawn_points(points)
	rules.add_player(1, "ALPHA")
	rules.add_player(2, "BRAVO")
	return rules

func _live_rules() -> MatchRules:
	var rules := _make_rules()
	check(rules.start_match(), "two players can start match")
	rules.tick(Rules.COUNTDOWN_DURATION + 0.1)
	# Initial equip starts when live play starts, not during the countdown.
	rules.tick(0.5)
	rules.players[1].spawn_protection = 0.0
	rules.players[2].spawn_protection = 0.0
	return rules

func _test_match_flow() -> void:
	current_test = "match_flow"
	var single := Rules.new()
	single.add_player(1, "SOLO")
	check(not single.start_match(), "match cannot start without two players")
	var rules := _make_rules()
	check(rules.start_match(), "match starts with two players")
	equal(rules.phase, Rules.Phase.COUNTDOWN, "match enters countdown")
	rules.tick(2.0)
	equal(rules.phase, Rules.Phase.COUNTDOWN, "countdown remains before zero")
	rules.tick(1.1)
	equal(rules.phase, Rules.Phase.PLAYING, "countdown transitions to live play")
	approx(rules.players[1].spawn_protection, Rules.SPAWN_PROTECTION, "initial protection does not tick during countdown")
	rules.tick(1.6)
	approx(rules.players[1].spawn_protection, 0.0, "protection expires during live play")
	rules.remove_player(2)
	equal(rules.phase, Rules.Phase.WAITING, "live disconnect returns to waiting")
	check(rules.drain_events().size() > 0, "state transitions emit events")
	equal(rules.events.size(), 0, "draining events clears queue")

func _test_weapon_definitions() -> void:
	current_test = "weapon_definitions"
	var expected := {
		&"ar7": ["AR-7", "ASSAULT RIFLE", 27.0, 650.0, 30, 2.1, true, 0.45],
		&"vx9": ["VX-9", "PULSE RIFLE", 21.0, 850.0, 32, 1.8, true, 0.35],
		&"p11": ["P-11", "SEMI-AUTO PISTOL", 29.0, 400.0, 15, 1.4, false, 0.25],
	}
	equal(Catalog.identifiers().size(), 3, "catalog contains exactly three offline definitions")
	for weapon_id in expected:
		check(Catalog.has_weapon(weapon_id), "catalog contains %s" % weapon_id)
		var definition: RiftWeaponDefinition = Catalog.get_definition(weapon_id)
		var values: Array = expected[weapon_id]
		check(definition != null, "%s definition loads" % weapon_id)
		if definition == null:
			continue
		check(
			definition.get_script() == DefinitionScript,
			"%s uses the explicit definition script" % weapon_id)
		equal(definition.id, weapon_id, "%s stable identity" % weapon_id)
		equal(definition.display_name, values[0], "%s display name" % weapon_id)
		equal(definition.classification, values[1], "%s classification" % weapon_id)
		approx(definition.damage, values[2], "%s damage" % weapon_id)
		approx(definition.rpm, values[3], "%s RPM" % weapon_id)
		equal(definition.magazine_size, values[4], "%s magazine capacity" % weapon_id)
		approx(definition.reload_time, values[5], "%s reload duration" % weapon_id)
		equal(definition.automatic, values[6], "%s fire mode" % weapon_id)
		approx(definition.equip_time, values[7], "%s equip duration" % weapon_id)
		approx(
			definition.fire_interval(), 60.0 / float(values[3]),
			"%s interval derives from RPM" % weapon_id)
		equal(definition.validation_error(), "", "%s definition validates" % weapon_id)
	check(
		Catalog.get_definition(&"missing") == null,
		"unknown weapon identity is not silently defaulted")
	var first := PlayerStateScript.new(1, "FIRST")
	var second := PlayerStateScript.new(2, "SECOND")
	check(first.weapon != second.weapon, "players own distinct active runtimes")
	check(
		first.weapon.definition == second.weapon.definition,
		"players share only the immutable-by-convention definition")
	equal(first.loadout.size(), 2, "loadout contains exactly one primary and one sidearm")
	equal(first.loadout[1], &"p11", "P-11 is always the sidearm slot")
	check(not first.weapon_states.has(&"vx9"), "unchosen primary is not a selectable third slot")
	check(
		first.weapon_states[&"ar7"] != first.weapon_states[&"p11"],
		"one player owns distinct per-slot runtimes")
	check(first.weapon.try_fire(true, true), "runtime isolation setup fires")
	equal(first.weapon.ammo, 29, "first player consumes own ammunition")
	equal(second.weapon.ammo, 30, "second player ammunition is unchanged")
	equal(Catalog.ar7.magazine_size, 30, "runtime fire does not mutate shared definition")
	check(first.equip_weapon(&"p11"), "state primitive can select a known owned runtime")
	equal(first.active_weapon_id, &"p11", "active weapon identity changes")
	equal(first.weapon.ammo, 15, "P-11 starts with its own full magazine")
	equal(first.weapon_states[&"ar7"].ammo, 29, "holstered AR-7 runtime preserves ammunition")
	first.weapon.ammo = 3
	equal(second.weapon_states[&"p11"].ammo, 15, "per-weapon state is also isolated between players")
	check(not first.equip_weapon(&"missing"), "unknown equipment request is rejected")
	equal(first.active_weapon_id, &"p11", "rejected equipment leaves active runtime unchanged")
	first.respawn(Vector3.ZERO)
	equal(first.weapon_states[&"ar7"].ammo, 30, "respawn resets primary runtime")
	equal(first.weapon_states[&"p11"].ammo, 15, "respawn resets sidearm runtime")
	equal(first.active_weapon_id, &"ar7", "respawn deploys the chosen primary")
	approx(first.weapon.equip_remaining, 0.45, "respawn starts the primary equip timer")

func _test_loadout_switching() -> void:
	current_test = "loadout_switching"
	var rules := _make_rules()
	var state: PlayerState = rules.players[1]
	check(rules.select_primary(state, &"vx9"), "host accepts VX-9 before match")
	equal(state.loadout, [StringName("vx9"), StringName("p11")], "selected primary plus P-11 loadout")
	check(not rules.select_primary(state, &"p11"), "sidearm cannot replace the primary slot")
	check(rules.start_match(), "selected loadout starts a match")
	approx(state.weapon.equip_remaining, 0.35, "VX-9 initial equip is 0.35 seconds")
	rules.tick(Rules.COUNTDOWN_DURATION + 0.01)
	equal(rules.phase, Rules.Phase.PLAYING, "loadout test reaches live play")
	approx(state.weapon.equip_remaining, 0.35, "countdown does not consume initial equip")
	check(not rules.try_fire(state), "initial equip blocks the first trigger pull")
	rules.tick(0.34)
	check(not rules.try_fire(state), "equip blocks fire until its final fraction")
	rules.tick(0.02)
	check(rules.try_fire(state), "VX-9 fires after initial equip")
	equal(state.weapon.ammo, 31, "VX-9 shot consumes its own magazine")
	state.weapon.ammo = 10
	check(rules.request_reload(state), "VX-9 reload starts before switch")
	rules.tick(0.5)
	var primary_runtime := state.weapon
	check(primary_runtime.reload_remaining > 0.0, "reload is unfinished at switch")
	var sidearm: RiftWeaponRuntime = state.weapon_states[&"p11"]
	sidearm.ammo = 7
	check(rules.request_switch(state), "host switches primary to P-11")
	equal(state.active_weapon_id, &"p11", "P-11 becomes active")
	equal(primary_runtime.ammo, 10, "switch cancels reload without ammo transfer")
	equal(primary_runtime.reload_remaining, 0.0, "outgoing reload is cancelled")
	approx(state.weapon.equip_remaining, 0.25, "P-11 switch equip is 0.25 seconds")
	# A holstered runtime may carry mirrored/in-flight state, but its reload clock
	# must not advance even though its fire schedule clock does.
	primary_runtime.reload_remaining = 0.75
	primary_runtime.reload_duration = 1.8
	rules.tick(0.3)
	approx(primary_runtime.reload_remaining, 0.75, "holstered reload does not progress")
	equal(primary_runtime.ammo, 10, "holstered ammunition remains unchanged")
	approx(sidearm.equip_remaining, 0.0, "active P-11 equip completes")
	check(rules.request_reload(state), "P-11 reload starts after equip")
	rules.tick(0.2)
	check(rules.request_switch(state), "host switches back to VX-9")
	equal(sidearm.reload_remaining, 0.0, "switch cancels P-11 reload")
	equal(sidearm.ammo, 7, "P-11 partial magazine persists while holstered")
	approx(state.weapon.equip_remaining, 0.35, "VX-9 re-equip uses its definition")
	var isolated := WeaponRuntime.new(&"vx9")
	isolated.ammo = 4
	check(isolated.request_reload(true, true), "isolated holstered reload setup starts")
	isolated.tick(0.2, true, false)
	approx(isolated.reload_remaining, 1.8, "runtime tick freezes reload when holstered")
	# Switching twice must not reset the absolute fire schedule. Clear only the
	# equip gate in this isolated assertion so the cooldown itself is observable.
	var cadence_rules := _live_rules()
	var cadence_state: PlayerState = cadence_rules.players[1]
	check(cadence_rules.try_fire(cadence_state), "cadence switch setup fires")
	var next_fire := cadence_state.weapon._next_fire_elapsed
	check(cadence_rules.request_switch(cadence_state), "cadence switch to sidearm")
	check(cadence_rules.request_switch(cadence_state), "cadence switch back to primary")
	approx(cadence_state.weapon._next_fire_elapsed, next_fire,
		"switch preserves absolute fire schedule")
	cadence_state.weapon.equip_remaining = 0.0
	check(not cadence_rules.try_fire(cadence_state), "switch cannot shorten fire interval")
	cadence_rules.tick(Catalog.ar7.fire_interval() + 0.01)
	check(cadence_rules.try_fire(cadence_state), "fire resumes only after original interval")
	cadence_state.weapon.ammo = 3
	cadence_state.weapon_states[&"p11"].ammo = 2
	cadence_state.respawn(Vector3.ZERO)
	equal(cadence_state.weapon.ammo, 30, "respawn restores primary magazine")
	equal(cadence_state.weapon_states[&"p11"].ammo, 15, "respawn restores sidearm magazine")
	cadence_rules.phase = Rules.Phase.COMPLETE
	check(cadence_rules.start_match(), "rematch starts with retained loadout")
	equal(cadence_state.weapon.ammo, 30, "rematch resets primary slot")
	equal(cadence_state.weapon_states[&"p11"].ammo, 15, "rematch resets sidearm slot")
	approx(cadence_state.weapon.equip_remaining, 0.45, "rematch starts AR-7 initial equip")

func _test_weapon() -> void:
	current_test = "weapon"
	var rules := _live_rules()
	var shooter: PlayerState = rules.players[1]
	var definition := shooter.weapon.definition
	equal(definition.id, &"ar7", "AR-7 is the compatible default")
	check(rules.try_fire(shooter), "first trigger pull fires")
	equal(shooter.weapon.ammo, 29, "shot consumes one AR-7 round")
	check(not rules.try_fire(shooter), "host fire interval rejects immediate second shot")
	rules.tick(0.08)
	check(not rules.try_fire(shooter), "fractional AR-7 cooldown remains authoritative")
	rules.tick(0.02)
	check(rules.try_fire(shooter), "shot allowed after authoritative cooldown")
	check(rules.request_reload(shooter), "manual reload starts with partial magazine")
	check(not rules.request_reload(shooter), "duplicate reload request is idempotent")
	rules.tick(2.09)
	equal(shooter.weapon.ammo, 28, "AR-7 reload does not complete early")
	approx(shooter.weapon.reload_remaining, 0.01, "AR-7 reload retains final fraction", 0.0001)
	rules.tick(0.02)
	equal(shooter.weapon.ammo, definition.magazine_size, "reload completes to definition capacity")
	equal(shooter.weapon.reload_remaining, 0.0, "reload timer clears")
	for index in range(definition.magazine_size):
		rules.try_fire(shooter)
		rules.tick(definition.fire_interval() + 0.01)
	equal(shooter.weapon.ammo, 0, "definition-sized magazine can be emptied")
	check(shooter.weapon.reload_remaining > 0.0, "empty magazine automatically reloads")
	check(not rules.try_fire(shooter), "cannot fire while empty/reloading")
	rules.tick(definition.reload_time)
	equal(
		shooter.weapon.ammo, definition.magazine_size,
		"automatic reload restores definition capacity")
	var independent := _live_rules()
	var first: PlayerState = independent.players[1]
	var second: PlayerState = independent.players[2]
	check(second.set_primary(&"vx9"), "independent reload uses a different primary definition")
	independent.tick(0.36)
	first.weapon.ammo = 10
	second.weapon.ammo = 11
	check(independent.request_reload(first), "first independent reload starts")
	independent.tick(0.5)
	check(independent.request_reload(second), "second player reload starts independently")
	independent.tick(1.6)
	equal(first.weapon.ammo, 30, "first reload completes on its own timeline")
	equal(second.weapon.ammo, 11, "second reload does not inherit first player's completion")
	approx(
		second.weapon.reload_remaining, 0.2,
		"second reload retains independent remaining time", 0.0001)
	independent.tick(0.21)
	equal(
		second.weapon.ammo, Catalog.vx9.magazine_size,
		"second reload completes to VX-9 capacity on its own timeline")

func _test_weapon_cadence() -> void:
	current_test = "weapon_cadence"
	var runtime := WeaponRuntime.new(&"ar7")
	var dt := 1.0 / 60.0
	var elapsed := 0.0
	var shot_times: Array[float] = []
	for frame in range(601):
		if frame > 0:
			runtime.tick(dt, true)
			elapsed += dt
		# Refill only this test runtime's ammo to isolate cadence from reload time;
		# the absolute fire schedule and all cooldown state remain untouched.
		if runtime.ammo == 0:
			runtime.ammo = runtime.definition.magazine_size
		if runtime.try_fire(true, true, false):
			shot_times.append(elapsed)
	equal(shot_times.size(), 109, "650 RPM produces 109 shots including t=0 in ten seconds")
	var interval_sum := 0.0
	var minimum_interval := INF
	var maximum_interval := 0.0
	for index in range(1, shot_times.size()):
		var interval := shot_times[index] - shot_times[index - 1]
		interval_sum += interval
		minimum_interval = minf(minimum_interval, interval)
		maximum_interval = maxf(maximum_interval, interval)
	if shot_times.size() > 1:
		approx(
			interval_sum / float(shot_times.size() - 1), 60.0 / 650.0,
			"measured mean interval preserves fractional 650 RPM", 0.0002)
	else:
		check(false, "cadence test requires at least two shots for a mean interval")
	check(minimum_interval >= dt - 0.0001, "frame quantization never creates sub-frame shots")
	check(maximum_interval <= dt * 7.0, "frame quantization remains bounded around target cadence")
	runtime.tick(5.0, true)
	check(runtime.try_fire(true, true, false), "shot after long stall is accepted")
	approx(
		runtime.fire_cooldown, runtime.definition.fire_interval(),
		"long stall resets a full cooldown", 0.0001)
	runtime.tick(dt, true)
	check(not runtime.try_fire(true, true, false), "long stall cannot create a catch-up burst")

func _test_semi_automatic() -> void:
	current_test = "semi_automatic"
	var rules := _live_rules()
	var shooter: PlayerState = rules.players[1]
	check(shooter.equip_weapon(&"p11"), "P-11 runtime selected for fire-mode test")
	rules.tick(Catalog.p11.equip_time + 0.01)
	check(not rules.try_fire(shooter, false), "P-11 rejects held input without a press edge")
	check(rules.try_fire(shooter, true), "P-11 fires on initial press edge")
	equal(shooter.weapon.ammo, 14, "P-11 press consumes one round")
	rules.tick(Catalog.p11.fire_interval() + 0.01)
	check(not rules.try_fire(shooter, false), "held P-11 trigger does not repeat after cooldown")
	check(not rules.try_fire(shooter, true), "P-11 latch rejects duplicate edge until release")
	shooter.weapon.release_trigger()
	check(rules.try_fire(shooter, true), "P-11 release rearms the next press")
	equal(shooter.weapon.ammo, 13, "second distinct P-11 press consumes one round")
	var automatic: PlayerState = rules.players[2]
	check(rules.try_fire(automatic, false), "automatic weapon accepts held input without an edge")
	rules.tick(Catalog.ar7.fire_interval() + 0.01)
	check(rules.try_fire(automatic, false), "automatic weapon repeats while held after cooldown")

func _test_damage_and_respawn() -> void:
	current_test = "damage_respawn"
	var rules := _live_rules()
	var attacker: PlayerState = rules.players[1]
	var target: PlayerState = rules.players[2]
	target.spawn_protection = 1.0
	var blocked := rules.apply_damage(2, 1)
	check(bool(blocked.get("protected", false)), "spawn protection reports blocked hit")
	equal(blocked.get("damage"), 0.0, "protected hit applies zero damage")
	equal(target.health, 100.0, "protected target retains health")
	target.spawn_protection = 0.0
	var first := rules.apply_damage(2, 1)
	equal(first.get("damage"), 27.0, "AR-7 hit derives 27 damage from attacker definition")
	equal(first.get("weapon"), "ar7", "hit event identifies attacker weapon")
	equal(target.health, 73.0, "first AR-7 hit health")
	rules.apply_damage(2, 1)
	equal(target.health, 46.0, "second AR-7 hit health")
	var third := rules.apply_damage(2, 1)
	equal(target.health, 19.0, "third AR-7 hit does not use old lethal threshold")
	check(not bool(third.get("killed", false)), "third AR-7 hit is not lethal")
	var fourth := rules.apply_damage(2, 1)
	equal(fourth.get("damage"), 19.0, "lethal hit reports only remaining health as applied damage")
	equal(target.health, 0.0, "fourth AR-7 hit eliminates target")
	check(bool(fourth.get("killed", false)), "lethal hit marked as kill")
	check(not target.alive, "eliminated target is not alive")
	equal(target.deaths, 1, "death counted once")
	equal(attacker.score, 1, "attacker awarded one point")
	check(rules.apply_damage(2, 1).is_empty(), "dead target cannot be damaged again")
	check(rules.apply_damage(1, 1).is_empty(), "self damage rejected")
	rules.tick(2.4)
	check(not target.alive, "respawn remains pending before delay")
	rules.tick(0.2)
	check(target.alive, "target respawns after delay")
	equal(target.health, 100.0, "respawn restores health")
	equal(target.weapon.ammo, Catalog.ar7.magazine_size, "respawn restores active magazine")
	approx(target.spawn_protection, Rules.SPAWN_PROTECTION, "respawn grants protection")
	target.spawn_protection = 0.0
	attacker.set_primary(&"vx9")
	var vx_hit := rules.apply_damage(2, 1)
	equal(vx_hit.get("damage"), 21.0, "VX-9 hit derives its own 21 damage")
	equal(vx_hit.get("weapon"), "vx9", "VX-9 hit identity comes from attacker")
	equal(target.health, 79.0, "VX-9 damage changes health independently")
	attacker.equip_weapon(&"p11")
	var pistol_hit := rules.apply_damage(2, 1)
	equal(pistol_hit.get("damage"), 29.0, "P-11 hit derives its own 29 damage")
	equal(target.health, 50.0, "P-11 damage changes health independently")
	rules.apply_damage(2, 1, 10.0)
	equal(target.health, 40.0, "explicit damage override remains supported")
	check(rules.apply_damage(2, 1, NAN).is_empty(), "NaN damage override is rejected")
	check(rules.apply_damage(2, 1, 0.0).is_empty(), "zero damage override is rejected")
	equal(target.health, 40.0, "invalid overrides do not change health")

func _test_match_completion() -> void:
	current_test = "match_completion"
	var rules := _live_rules()
	var attacker: PlayerState = rules.players[1]
	var target: PlayerState = rules.players[2]
	var shots_to_kill := ceili(Rules.MAX_HEALTH / Catalog.ar7.damage)
	equal(shots_to_kill, 4, "AR-7 requires four hits per elimination")
	for index in range(Rules.SCORE_LIMIT):
		target.alive = true
		target.health = 100.0
		target.spawn_protection = 0.0
		target.respawn_remaining = 0.0
		for shot in range(shots_to_kill):
			rules.apply_damage(2, 1)
	equal(attacker.score, Rules.SCORE_LIMIT, "score limit reached")
	equal(rules.phase, Rules.Phase.COMPLETE, "score limit completes match")
	equal(rules.winner_id, 1, "highest scorer wins")
	equal(rules.end_reason, "SCORE LIMIT", "score completion reason recorded")
	check(not rules.try_fire(attacker), "weapon disabled after match completion")
	rules.remove_player(2)
	equal(rules.phase, Rules.Phase.WAITING, "disconnect after completion returns to lobby")
	var timed := _live_rules()
	timed.time_left = 0.05
	timed.tick(0.1)
	equal(timed.phase, Rules.Phase.COMPLETE, "time limit completes match")
	equal(timed.winner_id, -1, "tied time limit is a draw")
	equal(timed.end_reason, "TIME EXPIRED", "time completion reason recorded")

func _test_snapshot() -> void:
	current_test = "snapshot"
	var original := PlayerStateScript.new(2, "BRAVO")
	original.position = Vector3(1, 2, 3)
	original.health = 66.0
	original.set_primary(&"vx9")
	original.weapon.apply_mirrored_state(7, 0.04, 0.5, 1.8)
	original.score = 3
	original.deaths = 2
	original.last_input_sequence = 42
	original.alive = false
	original.respawn_remaining = 1.25
	original.yaw = 0.75
	original.motor_flags = Motor.STATE_SPRINTING | Motor.STATE_AIRBORNE
	original.slide_remaining = 0.4
	original.slide_cooldown = 0.8
	var mirrored := PlayerStateScript.new(2)
	mirrored.apply_snapshot(original.to_snapshot())
	equal(mirrored.callsign, "BRAVO", "snapshot callsign round-trip")
	equal(mirrored.position, original.position, "snapshot position round-trip")
	equal(mirrored.health, 66.0, "snapshot health round-trip")
	equal(mirrored.active_weapon_id, &"vx9", "snapshot active weapon identity round-trip")
	equal(mirrored.weapon.ammo, 7, "snapshot ammo round-trip")
	approx(mirrored.weapon.fire_cooldown, 0.04, "snapshot fire cooldown round-trip")
	approx(mirrored.weapon.reload_remaining, 0.5, "snapshot reload remaining round-trip")
	approx(mirrored.weapon.reload_duration, 1.8, "snapshot reload duration round-trip")
	equal(mirrored.score, 3, "snapshot score round-trip")
	equal(mirrored.deaths, 2, "snapshot deaths round-trip")
	equal(mirrored.last_input_sequence, 42, "snapshot input sequence round-trip")
	check(not mirrored.alive, "snapshot alive flag round-trip")
	approx(mirrored.respawn_remaining, 1.25, "snapshot respawn timer round-trip")
	equal(mirrored.motor_flags, original.motor_flags, "snapshot motor flags round-trip")
	approx(mirrored.slide_remaining, 0.4, "snapshot slide timer round-trip")
	approx(mirrored.slide_cooldown, 0.8, "snapshot cooldown round-trip")
	original.weapon_states[&"p11"].ammo = 9
	var owner_data := original.to_snapshot(original.peer_id)
	var other_data := original.to_snapshot(999)
	check(owner_data.has("slots"), "owner snapshot includes both private slot states")
	check(not other_data.has("slots"), "other-player snapshot omits holstered slot state")
	equal(other_data.get("w"), "vx9", "other players receive active weapon identity")
	equal(other_data.get("a"), 7, "other players receive only active ammunition")
	var owner_mirror := PlayerStateScript.new(2)
	owner_mirror.apply_snapshot(owner_data)
	equal(owner_mirror.weapon_states[&"p11"].ammo, 9, "owner receives correct holstered ammunition")
	equal(owner_mirror.weapon.ammo, 7, "owner receives correct active ammunition")
	var other_mirror := PlayerStateScript.new(2)
	other_mirror.apply_snapshot(other_data)
	equal(other_mirror.active_weapon_id, &"vx9", "other mirror selects replicated active weapon")
	equal(other_mirror.weapon.ammo, 7, "other mirror uses active weapon ammunition")
	var legacy := PlayerStateScript.new(2)
	legacy.apply_snapshot({"n": "OLD", "p": Vector3.ZERO})
	equal(legacy.motor_flags, 0, "legacy snapshot defaults to neutral motor flags")
	equal(legacy.active_weapon_id, &"ar7", "legacy v2 snapshot defaults to AR-7")
	equal(legacy.weapon.ammo, 30, "legacy snapshot receives compatible full AR-7 magazine")
	equal(legacy.weapon.fire_cooldown, 0.0, "legacy snapshot defaults fire cooldown to zero")
	legacy.apply_snapshot({"w": "not-a-weapon", "a": 999, "fc": NAN, "rl": -1.0})
	equal(legacy.active_weapon_id, &"ar7", "unknown snapshot weapon cannot select a runtime")
	equal(legacy.weapon.ammo, 30, "snapshot ammo is clamped to definition capacity")
	equal(legacy.weapon.fire_cooldown, 0.0, "non-finite snapshot cooldown is rejected")
	equal(legacy.weapon.reload_remaining, 0.0, "negative snapshot reload time is clamped")

func _test_resources() -> void:
	current_test = "resources"
	var paths := [
		"res://scenes/main.tscn",
		"res://scenes/game.tscn",
		"res://scenes/arena.tscn",
		"res://scenes/player.tscn",
		"res://scenes/effects.tscn",
		"res://scenes/main_menu.tscn",
		"res://scenes/hud.tscn",
		"res://scripts/main.gd",
		"res://scripts/game/game.gd",
		"res://scripts/game/player.gd",
		"res://scripts/game/character_motor.gd",
		"res://scripts/game/arena.gd",
		"res://scripts/game/effects.gd",
		"res://scripts/ui/main_menu.gd",
		"res://scripts/ui/hud.gd",
		"res://scripts/core/weapon_definition.gd",
		"res://scripts/core/weapon_runtime.gd",
		"res://scripts/core/weapon_catalog.gd",
	]
	for path in paths:
		check(ResourceLoader.exists(path), "resource exists: " + path)
		var resource := load(path)
		check(resource != null, "resource parses: " + path)

func _test_multi_touch() -> void:
	current_test = "multi_touch"
	var hud := load("res://scenes/hud.tscn").instantiate() as RiftHUD
	root.add_child(hud)
	await process_frame
	hud.size = Vector2(1280, 720)
	hud.touch_visible = true
	hud._gameplay_input_allowed = true
	hud._refresh_controls()
	hud._layout()
	_touch(hud, 4, Vector2(140, 560), true)
	_drag(hud, 4, Vector2(204, 560))
	check(hud.get_move_input().x > 0.95, "left touch stick produces forward/strafe axis")
	_touch(hud, 5, Vector2(1164, 604), true)
	check(hud.is_firing(), "second touch fires while movement remains held")
	check(hud.get_move_input().x > 0.95, "fire touch does not cancel movement touch")
	_touch(hud, 8, Vector2(1164, 604), true)
	equal(hud._fire_touch, 5, "duplicate fire touch cannot steal the active touch index")
	_touch(hud, 8, Vector2(1164, 604), false)
	check(hud.is_firing(), "releasing an ignored duplicate fire touch keeps firing held")
	_touch(hud, 6, Vector2(800, 300), true)
	check(hud._look_touch == 6, "independent look touch ownership size=%s look=%d actions=%s" % [str(hud.size), hud._look_touch, str(hud._action_touches)])
	_drag(hud, 6, Vector2(850, 330))
	check(hud._look_delta == Vector2(50, 30), "look drag accumulates before sensitivity delta=%s" % str(hud._look_delta))
	var look := hud.consume_look()
	approx(look.x, 50.0 * hud.look_sensitivity, "independent camera drag X")
	approx(look.y, 30.0 * hud.look_sensitivity, "independent camera drag Y")
	_touch(hud, 7, Vector2(1164, 470), true)
	check(hud.consume_reload(), "reload touch is consumable")
	check(not hud.consume_reload(), "reload request clears after consumption")
	_touch(hud, 4, Vector2(204, 560), false)
	_touch(hud, 5, Vector2(1164, 604), false)
	_touch(hud, 6, Vector2(850, 330), false)
	_touch(hud, 7, Vector2(1164, 470), false)
	equal(hud.get_move_input(), Vector2.ZERO, "touch release stops movement")
	check(not hud.is_firing(), "touch release stops firing")
	_touch(hud, 9, hud._action_center(&"sprint"), true)
	_touch(hud, 10, hud._action_center(&"crouch"), true)
	_touch(hud, 11, hud._action_center(&"aim"), true)
	_touch(hud, 12, hud._action_center(&"jump"), true)
	_touch(hud, 13, hud._action_center(&"slide"), true)
	_touch(hud, 14, hud._action_center(&"switch"), true)
	check(hud.is_action_held(Protocol.ACTION_SPRINT), "independent sprint touch is held")
	check(hud.is_action_held(Protocol.ACTION_CROUCH), "independent crouch touch is held")
	check(hud.is_action_held(Protocol.ACTION_AIM), "independent aim touch is held")
	equal(hud.consume_action_edges(), Protocol.ACTION_JUMP | Protocol.ACTION_SLIDE | Protocol.ACTION_SWITCH, "jump slide and switch edges are independent")
	equal(hud.consume_action_edges(), 0, "action edges clear after consumption")
	_touch(hud, 15, hud._action_center(&"jump"), true)
	_touch(hud, 15, hud._action_center(&"jump"), false)
	_touch(hud, 12, hud._action_center(&"jump"), false)
	_touch(hud, 9, hud._action_center(&"sprint"), false)
	_touch(hud, 10, hud._action_center(&"crouch"), false)
	_touch(hud, 11, hud._action_center(&"aim"), false)
	_touch(hud, 13, hud._action_center(&"slide"), false)
	_touch(hud, 14, hud._action_center(&"switch"), false)
	check(not hud.is_action_held(Protocol.ACTION_SPRINT) and not hud.is_action_held(Protocol.ACTION_CROUCH) and not hud.is_action_held(Protocol.ACTION_AIM), "action release clears held stance flags")
	_touch(hud, 20, Vector2(140, 560), true)
	_touch(hud, 21, hud._fire_center(), true)
	_touch(hud, 22, hud._action_center(&"sprint"), true)
	_touch(hud, 23, hud._action_center(&"jump"), true)
	hud._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	equal(hud.get_move_input(), Vector2.ZERO, "focus loss clears movement touch")
	check(not hud.is_firing() and not hud.is_action_held(Protocol.ACTION_SPRINT), "focus loss clears fire and held actions")
	equal(hud.consume_action_edges(), 0, "focus loss clears queued action edges")
	_touch(hud, 30, Vector2(140, 560), true)
	_touch(hud, 31, hud._fire_center(), true)
	_touch(hud, 32, hud._action_center(&"sprint"), true)
	_touch(hud, 33, hud._action_center(&"jump"), true)
	hud.set_menu_open(true)
	equal(hud.get_move_input(), Vector2.ZERO, "pause menu clears movement touch")
	check(not hud.is_firing() and not hud.is_action_held(Protocol.ACTION_SPRINT) and not hud.is_action_held(Protocol.ACTION_JUMP), "pause menu clears fire and held actions")
	equal(hud.consume_action_edges(), 0, "pause menu clears queued action edges")
	hud.set_menu_open(false)
	var sliders := hud.menu_overlay.find_children("*", "HSlider", true, false)
	equal(sliders.size(), 1, "tactical menu exposes one look sensitivity slider")
	if not sliders.is_empty():
		var slider := sliders[0] as HSlider
		var config := root.get_node("GameConfig")
		var previous_sensitivity := float(config.get("look_sensitivity"))
		slider.value = 1.5
		approx(hud.look_sensitivity, 0.00675, "sensitivity slider updates look scale")
		approx(float(config.get("look_sensitivity")), 1.5, "sensitivity slider updates persisted setting")
		slider.value = previous_sensitivity
	hud.queue_free()
	await process_frame

func _test_hud_layout() -> void:
	current_test = "hud_layout"
	var hud := load("res://scenes/hud.tscn").instantiate() as RiftHUD
	root.add_child(hud)
	await process_frame
	hud.touch_visible = true
	var local := PlayerStateScript.new(1, "HUD")
	local.weapon.ammo = 7
	hud.update_state(local, {1: local}, Rules.Phase.PLAYING, 180.0, 0.0, "TEST", 1)
	equal(
		hud.weapon_label.text, "AR-7  //  ASSAULT RIFLE",
		"HUD label comes from active AR-7 definition")
	equal(hud.ammo_label.text, "07 / 30", "HUD capacity comes from active AR-7 definition")
	local.equip_weapon(&"p11")
	hud.update_state(local, {1: local}, Rules.Phase.PLAYING, 180.0, 0.0, "TEST", 1)
	equal(hud.weapon_label.text, "P-11  //  SEMI-AUTO PISTOL", "HUD follows active P-11 definition")
	equal(hud.ammo_label.text, "15 / 15", "HUD uses independent P-11 capacity")
	for dimensions in [Vector2(1280, 720), Vector2(960, 540), Vector2(640, 360)]:
		hud.size = dimensions
		hud._layout()
		var prefix := "%dx%d" % [int(dimensions.x), int(dimensions.y)]
		var viewport := Rect2(Vector2.ZERO, dimensions)
		var ammo_rect := Rect2(hud.ammo_label.position, hud.ammo_label.size)
		var weapon_rect := Rect2(hud.weapon_label.position, hud.weapon_label.size)
		var overlaps: Array[String] = []
		for action in RiftHUD.ACTION_BUTTONS:
			var radius: float = hud._action_radius(action)
			var center: Vector2 = hud._action_center(action)
			var target := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
			check(viewport.encloses(target), "%s %s touch target stays on screen" % [prefix, action])
			if ammo_rect.intersects(target) or weapon_rect.intersects(target):
				overlaps.append(str(action))
		check(overlaps.is_empty(), "%s ammo/weapon clear action touch targets %s" % [prefix, str(overlaps)])
		check(viewport.encloses(ammo_rect) and viewport.encloses(weapon_rect), prefix + " ammunition block stays on screen")
		var scale: float = hud._ui_scale()
		var move_radius := 76.0 * scale
		var move_rect := Rect2(hud._move_center() - Vector2.ONE * move_radius, Vector2.ONE * move_radius * 2.0)
		var fire_radius := 68.0 * scale
		var fire_rect := Rect2(hud._fire_center() - Vector2.ONE * fire_radius, Vector2.ONE * fire_radius * 2.0)
		check(viewport.encloses(move_rect) and viewport.encloses(fire_rect), prefix + " move and fire controls stay on screen")
		approx(hud._joystick_radius, 64.0 * scale, prefix + " joystick input radius matches drawing scale")
	hud.queue_free()
	await process_frame

func _test_connection_loss_cleanup() -> void:
	current_test = "connection_loss_cleanup"
	var config: Variant = root.get_node("GameConfig")
	config.session_mode = ConfigScript.SessionMode.SOLO
	# Exercise the real game/HUD cleanup path without claiming a physical or
	# independent-process host-loss test; those lifecycle gates remain separate.
	var game: Variant = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.hud.size = Vector2(1280, 720)
	game.hud.touch_visible = true
	game.hud._layout()
	game.hud._gameplay_input_allowed = true
	game.hud._refresh_controls()
	_touch(game.hud, 40, Vector2(140, 560), true)
	_drag(game.hud, 40, Vector2(204, 560))
	_touch(game.hud, 41, game.hud._fire_center(), true)
	_touch(game.hud, 42, game.hud._action_center(&"sprint"), true)
	_touch(game.hud, 43, game.hud._action_center(&"jump"), true)
	_touch(game.hud, 44, game.hud._reload_center(), true)
	game.local_move = Vector2(0.25, -0.5)
	game.local_firing = true
	game.local_reload = true
	game.local_action_flags = Protocol.ACTION_SPRINT | Protocol.ACTION_JUMP
	var local_state: PlayerState = game.rules.players[1]
	local_state.equip_weapon(&"p11")
	local_state.weapon.equip_remaining = 0.0
	var press_packet := Protocol.make_input(1, Vector2.ZERO, 0.0, 0.0, true, false)
	game._apply_authority_input(local_state, press_packet, 1.0 / 60.0)
	check(local_state.input_fire_edge, "host adapter derives initial semi-auto press edge")
	game._apply_authority_input(local_state, press_packet, 1.0 / 60.0)
	check(not local_state.input_fire_edge, "host adapter does not repeat an edge for held input")
	game.rules.phase = Rules.Phase.PLAYING
	var switch_packet := Protocol.make_input(
		2, Vector2.ZERO, 0.0, 0.0, false, false, 0,
		Protocol.ACTION_SWITCH, 90)
	game._apply_authority_input(local_state, switch_packet, 1.0 / 60.0)
	equal(
		local_state.active_weapon_id, &"ar7",
		"host consumes the v2 switch edge exactly once")
	check(not local_state.input_fire, "host adapter release clears held fire state")
	local_state.equip_weapon(&"p11")
	local_state.weapon.equip_remaining = 0.0
	check(local_state.weapon.try_fire(true, true, true), "connection cleanup setup fires P-11")
	check(local_state.weapon._semi_latched, "connection cleanup setup latches semi-auto trigger")
	var fatal_messages: Array[String] = []
	game.fatal_error.connect(func(message: String) -> void: fatal_messages.append(message))
	game._on_server_disconnected()
	equal(game.local_move, Vector2.ZERO, "connection loss clears game movement")
	check(not game.local_firing and not game.local_reload and game.local_action_flags == 0, "connection loss clears game fire/reload/actions")
	equal(game.hud.get_move_input(), Vector2.ZERO, "connection loss clears HUD movement")
	check(not game.hud.is_firing() and not game.hud.is_action_held(Protocol.ACTION_SPRINT) and not game.hud.is_action_held(Protocol.ACTION_JUMP), "connection loss clears HUD fire and held actions")
	equal(game.hud.consume_action_edges(), 0, "connection loss clears queued action edges")
	check(not game.hud.consume_reload(), "connection loss clears queued reload")
	check(not local_state.weapon._semi_latched, "connection loss releases semi-auto trigger latch")
	check(game._connection_lost and game.status_text == "HOST DISCONNECTED", "connection loss latches visible failure state")
	equal(fatal_messages.size(), 1, "connection loss emits one fatal notification")
	equal(fatal_messages[0] if not fatal_messages.is_empty() else "", "HOST DISCONNECTED", "connection loss reports host disconnect")
	equal(config.last_error, "HOST DISCONNECTED", "connection loss records offline error state")
	config.last_error = ""
	game.queue_free()
	await process_frame

func _test_menu_layout() -> void:
	current_test = "menu_layout"
	var menu: Variant = load("res://scenes/main_menu.tscn").instantiate()
	menu.touch_layout = true
	root.add_child(menu)
	var manual_text := ""
	for label in menu.manual_panel.find_children("*", "Label", true, false):
		manual_text += str(label.get("text")) + "\n"
	check(
		manual_text.contains("30-round magazine · 27 damage · 4 hits per elimination"),
		"field manual matches AR-7 definition and lethal threshold")
	check(
		not manual_text.contains("12-round magazine")
		and not manual_text.contains("34 damage"),
		"field manual removes superseded weapon values")
	for dimensions in [Vector2(640, 360), Vector2(800, 480), Vector2(1280, 720)]:
		menu.size = dimensions
		menu._update_layout()
		await process_frame
		await process_frame
		var compact: bool = dimensions.x < 1000.0 or dimensions.y < 600.0
		var label := "%dx%d" % [int(dimensions.x), int(dimensions.y)]
		equal(menu.columns.columns, 1 if compact else 2, label + " uses responsive column count")
		check(menu.page.size.x <= menu.scroll.size.x + 2.0, label + " content fits without horizontal overflow")
		check(menu.join_button.custom_minimum_size.y >= 88.0, label + " touch button has a large target")
		if compact:
			check(menu.scroll.get_v_scroll_bar().max_value > menu.scroll.size.y, label + " compact menu is vertically scrollable")
		menu.scroll.ensure_control_visible(menu.join_button)
		await process_frame
		await process_frame
		var visible_rect := Rect2(menu.scroll.global_position, menu.scroll.size)
		var button_rect: Rect2 = menu.join_button.get_global_rect()
		var geometry := " visible=%s button=%s scroll=%s page=%s v=%f/%f/%f" % [str(visible_rect), str(button_rect), str(menu.scroll.size), str(menu.page.size), menu.scroll.get_v_scroll_bar().value, menu.scroll.get_v_scroll_bar().min_value, menu.scroll.get_v_scroll_bar().max_value]
		check(visible_rect.grow(2.0).encloses(button_rect), label + " Join can be scrolled fully into view" + geometry)
	menu.queue_free()
	await process_frame

func _touch(hud: RiftHUD, index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	hud._input(event)

func _drag(hud: RiftHUD, index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	hud._input(event)

func _xml(value: String) -> String:
	return value.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")

func _write_report() -> void:
	var directory := ProjectSettings.globalize_path("res://build")
	DirAccess.make_dir_recursive_absolute(directory)
	var path := OS.get_environment("RIFT_TEST_RESULTS")
	if path.is_empty():
		path = directory.path_join("test-results.xml")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Could not write test report: " + path)
		return
	file.store_line("<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
	file.store_line("<testsuite name=\"RIFT OPS unit/component\" tests=\"%d\" failures=\"%d\" time=\"%.3f\">" % [passed + failed, failed, (Time.get_ticks_msec() - started_ms) / 1000.0])
	for result in results:
		file.store_line("  <testcase classname=\"%s\" name=\"%s\">%s</testcase>" % [_xml(result.suite), _xml(result.name), "" if result.passed else "<failure>Assertion failed</failure>"])
	file.store_line("</testsuite>")
	print("JUnit XML: " + path)
