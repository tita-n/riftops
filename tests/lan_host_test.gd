extends SceneTree
## Process 1 of the real ENet integration test.Arranges a clear lane, then only
## observes client-driven input, host raycasts, combat state and network events.

const Rules = preload("res://scripts/core/match_rules.gd")
const ConfigScript = preload("res://scripts/autoload/game_config.gd")
var game: RiftGame
var shots: int = 0
var hits: int = 0
var kills: int = 0
var arranged: bool = false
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
	var config: Variant = root.get_node("GameConfig")
	config.session_mode = ConfigScript.SessionMode.HOST
	config.callsign = "LAN_HOST"
	config.port = port
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, 1)
	if error != OK:
		printerr("LAN_HOST_TEST_FAIL create_server=%s" % error_string(error))
		quit(1)
		return
	multiplayer.multiplayer_peer = peer
	game = load("res://scenes/game.tscn").instantiate() as RiftGame
	game.name = "Game"
	game.combat_event.connect(_on_combat_event)
	root.add_child(game)
	print("LAN_HOST_LISTENING port=%d" % port)
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 22000:
		await physics_frame
		if not arranged and game.rules.players.size() == 2 and game.player_nodes.size() == 2:
			_arrange_clear_lane()
		if verified_at > 0:
			if Time.get_ticks_msec() - verified_at >= 1000:
				quit(0)
				return
			continue
		for id in game.rules.players:
			if id == 1:
				continue
			var remote: PlayerState = game.rules.players[id]
			if remote.score >= 1 and shots >= 3 and hits >= 3 and kills >= 1:
				verified_at = Time.get_ticks_msec()
				print("LAN_HOST_TEST_PASS peer=%d score=%d deaths=%d shots=%d hits=%d kills=%d phase=%d" % [id, remote.score, game.rules.players[1].deaths, shots, hits, kills, game.rules.phase])
				break
	printerr("LAN_HOST_TEST_FAIL timeout arranged=%s shots=%d hits=%d kills=%d players=%d phase=%d" % [str(arranged), shots, hits, kills, game.rules.players.size(), game.rules.phase])
	quit(1)

func _arrange_clear_lane() -> void:
	var host: PlayerState = game.rules.players[1]
	var remote_id := 0
	for id in game.rules.players:
		if id != 1:
			remote_id = id
	if remote_id == 0:
		return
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
	arranged = true
	print("LAN_HOST_ARRANGED peer=%d phase=%d" % [remote_id, game.rules.phase])

func _on_combat_event(event: Dictionary) -> void:
	match event.get("type"):
		"shot":
			shots += 1
		"hit":
			hits += 1
		"kill":
			kills += 1
