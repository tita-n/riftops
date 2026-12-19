extends Node
## Owns session lifetime and the ENet peer. The game scene has the same /root/Main/Game
## RPC path on host and client; LAN integration tests use /root/Game on both peers.

const GAME_SCENE := preload("res://scenes/game.tscn")

@onready var menu_layer: CanvasLayer = $MenuLayer
@onready var menu: RiftMainMenu = $MenuLayer/MainMenu
var game: Node = null

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.solo_requested.connect(_on_solo)
	menu.host_requested.connect(_on_host)
	menu.join_requested.connect(_on_join)
	menu.quit_requested.connect(func() -> void: get_tree().quit())
	if "--solo-smoke" in OS.get_cmdline_user_args():
		call_deferred("_on_solo")

func _on_solo() -> void:
	_start_session(GameConfig.SessionMode.SOLO)

func _on_host() -> void:
	_start_session(GameConfig.SessionMode.HOST)

func _on_join(address: String, port: int) -> void:
	GameConfig.port = port
	_start_session(GameConfig.SessionMode.CLIENT, address)

func _start_session(mode: int, address: String = "") -> void:
	_close_game()
	GameConfig.begin_session(mode, address)
	if mode == GameConfig.SessionMode.SOLO:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	else:
		var enet := ENetMultiplayerPeer.new()
		var error: Error = OK
		if mode == GameConfig.SessionMode.HOST:
			# One remote client + the host = exactly two players.
			error = enet.create_server(GameConfig.port, 1)
		else:
			error = enet.create_client(GameConfig.host_address, GameConfig.port)
		if error != OK:
			GameConfig.last_error = "Could not open ENet UDP %d: %s" % [GameConfig.port, error_string(error)]
			menu.show_error(GameConfig.last_error)
			return
		multiplayer.multiplayer_peer = enet
	menu_layer.visible = false
	game = GAME_SCENE.instantiate()
	game.name = "Game"
	game.leave_requested.connect(_on_game_leave)
	game.fatal_error.connect(_on_game_fatal)
	add_child(game)

func _on_game_leave() -> void:
	GameConfig.last_error = ""
	call_deferred("_close_game")

func _on_game_fatal(message: String) -> void:
	GameConfig.last_error = message
	call_deferred("_show_fatal", message)

func _show_fatal(message: String) -> void:
	_close_game()
	menu.show_error(message)

func _close_game() -> void:
	if is_instance_valid(game):
		remove_child(game)
		game.queue_free()
		game = null
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if is_instance_valid(menu_layer):
		menu_layer.visible = true
		menu.refresh_from_config()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
