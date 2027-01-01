extends SceneTree
## Independent host process for Checkpoint A ENet loadout/switch verification.

const Rules = preload("res://scripts/core/match_rules.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")

var main: Variant
var game: Variant
var remote_id: int = 0
var arranged: bool = false
var stage: int = 0
var equip_seen: bool = false
var reload_seen: bool = false
var failures: int = 0
var verified_at: int = 0

func _initialize() -> void:
	create_timer(35.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("LAN_LOADOUT_HOST_WATCHDOG timeout")
	quit(2)

func _run() -> void:
	var port := int(OS.get_environment("RIFT_TEST_PORT"))
	if port == 0:
		port = 46757
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	root.add_child(main)
	main.menu.callsign_edit.text = "LOADOUT_HOST"
	main.menu.primary_option.select(1)
	main.menu.port_edit.value = port
	main.menu.host_button.pressed.emit()
	game = main.game
	if game == null:
		printerr("LAN_LOADOUT_HOST_FAIL session did not start")
		quit(1)
		return
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 28000:
		await physics_frame
		if verified_at > 0:
			if Time.get_ticks_msec() - verified_at >= 800:
				quit(0 if failures == 0 else 1)
				return
			continue
		if game.rules.players.size() != 2:
			continue
		remote_id = _remote_id()
		if remote_id == 0 or game.rules.phase != Rules.Phase.PLAYING:
			continue
		var host: PlayerState = game.rules.players[1]
		var remote: PlayerState = game.rules.players[remote_id]
		if not arranged:
			game.set_automation_input({"fire": false, "reload": false})
			if host.weapon.equip_remaining <= 0.0 and remote.weapon.equip_remaining <= 0.0:
				_arrange_clear_lane()
				arranged = true
				stage = 1
			continue
		game.set_automation_input({"fire": false, "reload": false})
		match stage:
			1:
				if remote.active_weapon_id == &"p11":
					equip_seen = equip_seen or remote.weapon.equip_remaining > 0.0
					if remote.weapon.equip_remaining <= 0.0:
						stage = 2
			2:
				if is_equal_approx(host.health, 71.0) and remote.weapon.ammo == 14:
					stage = 3
			3:
				if remote.active_weapon_id == &"p11" and remote.weapon.reload_remaining > 0.0:
					reload_seen = true
					stage = 4
			4:
				if remote.active_weapon_id == &"vx9":
					_check(equip_seen, "host observes P-11 equip interval")
					_check(reload_seen, "host observes unfinished P-11 reload")
					_check(is_equal_approx(host.health, 71.0), "ENet P-11 hit applies 29 damage")
					_check(remote.weapon_states[&"p11"].ammo == 14, "host sees correct P-11 ammo")
					_check(remote.weapon_states[&"p11"].reload_remaining == 0.0,
						"ENet switch cancels P-11 reload")
					_check(remote.weapon.ammo == 32, "VX-9 magazine persists across switch")
					var pass_format := (
						"LAN_LOADOUT_HOST_PASS peer=%d health=%.1f p11_ammo=%d "
						+ "vx9_ammo=%d reload_seen=%s equip_seen=%s"
					)
					print(pass_format % [
						remote_id, host.health, remote.weapon_states[&"p11"].ammo,
						remote.weapon.ammo, str(reload_seen), str(equip_seen),
					])
					verified_at = Time.get_ticks_msec()
	if verified_at == 0:
		printerr("LAN_LOADOUT_HOST_FAIL timeout stage=%d arranged=%s reload=%s equip=%s health=%s" % [
			stage, str(arranged), str(reload_seen), str(equip_seen),
			str(game.rules.players[1].health if game.rules.players.has(1) else -1.0),
		])
		quit(1)

func _remote_id() -> int:
	for id in game.rules.players:
		if int(id) != 1:
			return int(id)
	return 0

func _arrange_clear_lane() -> void:
	var host: PlayerState = game.rules.players[1]
	var remote: PlayerState = game.rules.players[remote_id]
	host.position = Vector3(9, 0.05, 4)
	remote.position = Vector3(9, 0.05, -4)
	host.yaw = 0.0
	remote.yaw = PI
	host.pitch = 0.0
	remote.pitch = 0.0
	host.spawn_protection = 0.0
	remote.spawn_protection = 0.0
	game._sync_authority_nodes(true)

func _check(condition: bool, message: String) -> void:
	if condition:
		print("LAN_LOADOUT_HOST_CHECK: " + message)
	else:
		failures += 1
		printerr("LAN_LOADOUT_HOST_FAIL: " + message)
