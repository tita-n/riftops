extends SceneTree
## Independent client process for Checkpoint A ENet loadout/switch verification.

const Rules = preload("res://scripts/core/match_rules.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")

var main: Variant
var game: Variant
var stage: int = 0
var stage_frames: int = 0
var saw_p11: bool = false
var saw_reload: bool = false
var failures: int = 0

func _initialize() -> void:
	create_timer(35.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("LAN_LOADOUT_CLIENT_WATCHDOG timeout")
	quit(2)

func _run() -> void:
	var port := int(OS.get_environment("RIFT_TEST_PORT"))
	if port == 0:
		port = 46757
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	root.add_child(main)
	main.menu.callsign_edit.text = "LOADOUT_CLIENT"
	main.menu.primary_option.select(1)
	main.menu.address_edit.text = "127.0.0.1"
	main.menu.port_edit.value = port
	main.menu.join_button.pressed.emit()
	game = main.game
	if game == null:
		printerr("LAN_LOADOUT_CLIENT_FAIL session did not start")
		quit(1)
		return
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 28000:
		await physics_frame
		if game.local_id <= 0 or game.client_phase != Rules.Phase.PLAYING:
			continue
		if not game.client_states.has(game.local_id) or not game.client_states.has(1):
			continue
		var local: PlayerState = game.client_states[game.local_id]
		var host: PlayerState = game.client_states[1]
		stage_frames += 1
		match stage:
			0:
				_idle()
				if local.weapon.equip_remaining <= 0.0 and stage_frames > 20:
					game.set_automation_input({"switch": true})
					stage = 1
					stage_frames = 0
			1:
				_idle()
				if local.active_weapon_id == &"p11":
					saw_p11 = true
					if local.weapon.equip_remaining <= 0.0:
						stage = 2
						stage_frames = 0
			2:
				_aim_and_fire(true, host)
				if local.active_weapon_id == &"p11" and local.weapon.ammo == 14 \
						and is_equal_approx(host.health, 71.0):
					_aim_and_fire(false, host)
					stage = 3
					stage_frames = 0
			3:
				if stage_frames <= 3:
					_aim_and_fire(false, host)
				elif stage_frames <= 23:
					game.set_automation_input({"reload": true})
					saw_reload = saw_reload or local.weapon.reload_remaining > 0.0
				else:
					game.set_automation_input({"switch": true})
					stage = 4
					stage_frames = 0
			4:
				_idle()
				if local.active_weapon_id == &"vx9":
					_check(saw_p11, "client receives host-authoritative P-11 snapshot")
					_check(saw_reload, "client observes reload before switch")
					_check(local.weapon_states[&"p11"].ammo == 14,
						"owner snapshot preserves correct P-11 ammo")
					_check(local.weapon_states[&"p11"].reload_remaining == 0.0,
						"owner snapshot confirms reload cancellation")
					_check(local.weapon.ammo == 32, "owner snapshot preserves VX-9 ammo")
					_check(is_equal_approx(host.health, 71.0), "client receives P-11 damage result")
					_check(host.active_weapon_id == &"vx9", "other active weapon replicates")
					var pass_format := (
						"LAN_LOADOUT_CLIENT_PASS peer=%d weapon=%s p11_ammo=%d "
						+ "vx9_ammo=%d host_health=%.1f reload_seen=%s"
					)
					print(pass_format % [
						game.local_id, local.active_weapon_id, local.weapon_states[&"p11"].ammo,
						local.weapon.ammo, host.health, str(saw_reload),
					])
					await create_timer(0.5).timeout
					quit(0 if failures == 0 else 1)
					return
	printerr("LAN_LOADOUT_CLIENT_FAIL timeout stage=%d status=%s" % [stage, game.status_text])
	quit(1)

func _idle() -> void:
	game.set_automation_input({"fire": false, "reload": false, "switch": false})

func _aim_and_fire(firing: bool, host: PlayerState) -> void:
	var local: PlayerState = game.client_states[game.local_id]
	var direction := (host.position - local.position).normalized()
	var yaw := atan2(-direction.x, -direction.z)
	var pitch := atan2(direction.y, Vector2(direction.x, direction.z).length())
	game.set_automation_input({
		"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": pitch,
		"fire": firing, "reload": false, "switch": false,
		"aim_point": host.position + Vector3(0, 1, 0),
	})

func _check(condition: bool, message: String) -> void:
	if condition:
		print("LAN_LOADOUT_CLIENT_CHECK: " + message)
	else:
		failures += 1
		printerr("LAN_LOADOUT_CLIENT_FAIL: " + message)
