extends SceneTree
## Process 1 of the real ENet integration test. Uses the production menu/Main
## session path, arranges clear lanes, and verifies combat in both directions.

const Rules = preload("res://scripts/core/match_rules.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")

var main: Variant
var game: Variant
var shots: int = 0
var hits: int = 0
var kills: int = 0
var invalid_hit_events: int = 0
var arranged: bool = false
var return_lane_arranged: bool = false
var verified_at: int = 0

func _initialize() -> void:
	create_timer(40.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("LAN_HOST_TEST_WATCHDOG timeout; test driver did not finish")
	quit(2)

func _run() -> void:
	var port := int(OS.get_environment("RIFT_TEST_PORT"))
	if port == 0:
		port = 46757
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	root.add_child(main)
	main.menu.callsign_edit.text = "LAN_HOST"
	main.menu.primary_option.select(0)
	main.menu.port_edit.value = port
	main.menu.host_button.pressed.emit()
	game = main.game
	if game == null:
		printerr("LAN_HOST_TEST_FAIL production host session did not start: %s" % main.menu.error_label.text)
		quit(1)
		return
	game.combat_event.connect(_on_combat_event)
	print("LAN_HOST_LISTENING port=%d rpc_path=%s" % [port, game.get_path()])
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 22000:
		await physics_frame
		if main.game == null:
			printerr("LAN_HOST_TEST_FAIL host session closed unexpectedly")
			quit(1)
			return
		if not arranged and game.rules.players.size() == 2 and game.player_nodes.size() == 2 \
				and game.rules.phase != Rules.Phase.WAITING:
			_arrange_clear_lane(true)
		if verified_at > 0:
			if Time.get_ticks_msec() - verified_at >= 1000:
				quit(0)
				return
			continue
		var host: PlayerState = game.rules.players.get(1)
		var remote_id := _remote_id()
		if host == null or remote_id == 0:
			continue
		var remote: PlayerState = game.rules.players[remote_id]
		if remote.score >= 1 and host.deaths >= 1 and host.alive and not return_lane_arranged:
			_arrange_clear_lane(false)
			return_lane_arranged = true
			print("LAN_HOST_RETURN_FIRE peer=%d host_deaths=%d remote_score=%d" % [remote_id, host.deaths, remote.score])
		if return_lane_arranged and host.score < 1 and remote.alive:
			_aim_host_and_fire(true)
		elif return_lane_arranged:
			game.set_automation_input({"x": 0.0, "y": 0.0, "fire": false, "reload": false})
		if (
			remote.score >= 1 and host.score >= 1
			and shots >= 8 and hits >= 8 and kills >= 2
			and invalid_hit_events == 0
		):
			verified_at = Time.get_ticks_msec()
			var pass_format := (
				"LAN_HOST_TEST_PASS peer=%d host_score=%d remote_score=%d "
				+ "host_deaths=%d remote_deaths=%d shots=%d hits=%d kills=%d "
				+ "invalid_hits=%d phase=%d"
			)
			print(pass_format % [
				remote_id, host.score, remote.score, host.deaths, remote.deaths,
				shots, hits, kills, invalid_hit_events, game.rules.phase,
			])
			continue
	var fail_format := (
		"LAN_HOST_TEST_FAIL timeout arranged=%s return_lane=%s shots=%d hits=%d "
		+ "kills=%d invalid_hits=%d players=%d phase=%d"
	)
	printerr(fail_format % [
		str(arranged), str(return_lane_arranged), shots, hits, kills, invalid_hit_events,
		game.rules.players.size(), game.rules.phase,
	])
	quit(1)

func _remote_id() -> int:
	for id in game.rules.players:
		if id != 1:
			return int(id)
	return 0

func _arrange_clear_lane(clear_protection: bool) -> void:
	var remote_id := _remote_id()
	if remote_id == 0:
		return
	var host: PlayerState = game.rules.players[1]
	var remote: PlayerState = game.rules.players[remote_id]
	host.position = Vector3(9, 0.05, 4)
	remote.position = Vector3(9, 0.05, -4)
	host.yaw = 0.0
	remote.yaw = PI
	host.pitch = 0.0
	remote.pitch = 0.0
	if clear_protection:
		host.spawn_protection = 0.0
		remote.spawn_protection = 0.0
	game._sync_authority_nodes(true)
	arranged = true
	print("LAN_HOST_ARRANGED peer=%d phase=%d clear_protection=%s" % [remote_id, game.rules.phase, str(clear_protection)])

func _aim_host_and_fire(firing: bool) -> void:
	var host: PlayerState = game.rules.players[1]
	var remote: PlayerState = game.rules.players[_remote_id()]
	var offset := remote.position - host.position
	if offset.length() < 0.01:
		return
	var direction := offset.normalized()
	var yaw := atan2(-direction.x, -direction.z)
	var pitch := atan2(direction.y, Vector2(direction.x, direction.z).length())
	game.set_automation_input({
		"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": pitch,
		"fire": firing, "reload": false,
		"aim_point": remote.position + Vector3(0.0, 1.0, 0.0),
	})

func _on_combat_event(event: Dictionary) -> void:
	match event.get("type"):
		"shot":
			shots += 1
		"hit":
			hits += 1
			var damage := float(event.get("damage", -1.0))
			if damage <= 0.0 or damage > Catalog.ar7.damage or str(event.get("weapon", "")) != "ar7":
				invalid_hit_events += 1
		"kill":
			kills += 1
