extends SceneTree
## Process 2 of the real ENet integration test. Sends ordinary validated input
## packets through RiftGame.submit_input; it never calls host damage methods.

const Rules = preload("res://scripts/core/match_rules.gd")
const ConfigScript = preload("res://scripts/autoload/game_config.gd")
var game: RiftGame
var shots: int = 0
var hits: int = 0
var kills: int = 0

func _initialize() -> void:
	create_timer(40.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("LAN_CLIENT_TEST_WATCHDOG timeout; test driver did not finish")
	quit(2)

func _run() -> void:
	var port := int(OS.get_environment("RIFT_TEST_PORT"))
	if port == 0:
		port = 46757
	var config: Variant = root.get_node("GameConfig")
	config.session_mode = ConfigScript.SessionMode.CLIENT
	config.callsign = "LAN_CLIENT"
	config.host_address = "127.0.0.1"
	config.port = port
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client("127.0.0.1", port)
	if error != OK:
		printerr("LAN_CLIENT_TEST_FAIL create_client=%s" % error_string(error))
		quit(1)
		return
	multiplayer.multiplayer_peer = peer
	game = load("res://scenes/game.tscn").instantiate() as RiftGame
	game.name = "Game"
	game.combat_event.connect(_on_combat_event)
	root.add_child(game)
	print("LAN_CLIENT_CONNECTING port=%d" % port)
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 24000:
		await physics_frame
		if game.local_id > 0 and game.client_phase == Rules.Phase.PLAYING and game.client_states.has(1) and game.client_states.has(game.local_id):
			_aim_and_fire()
			var local: PlayerState = game.client_states[game.local_id]
			if local.score >= 1 and shots >= 3 and hits >= 3 and kills >= 1:
				print("LAN_CLIENT_TEST_PASS peer=%d score=%d shots=%d hits=%d kills=%d" % [game.local_id, local.score, shots, hits, kills])
				await create_timer(0.35).timeout
				quit(0)
				return
	printerr("LAN_CLIENT_TEST_FAIL timeout peer=%d states=%d phase=%d shots=%d hits=%d kills=%d status=%s" % [game.local_id, game.client_states.size(), game.client_phase, shots, hits, kills, game.status_text])
	quit(1)

func _aim_and_fire() -> void:
	var local: PlayerState = game.client_states[game.local_id]
	var host: PlayerState = game.client_states[1]
	var offset := host.position - local.position
	if offset.length() < 0.01:
		return
	var direction := offset.normalized()
	var yaw := atan2(-direction.x, -direction.z)
	var pitch := atan2(direction.y, Vector2(direction.x, direction.z).length())
	# This is the same local automation input path used by the solo smoke test.
	# RiftGame serialises it and sends submit_input over ENet at 30 Hz.
	game.set_automation_input({"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": pitch, "fire": true, "reload": false})

func _on_combat_event(event: Dictionary) -> void:
	match event.get("type"):
		"shot":
			shots += 1
		"hit":
			hits += 1
		"kill":
			kills += 1
