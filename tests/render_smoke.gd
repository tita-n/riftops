extends SceneTree
## Real Compatibility-renderer smoke test. Run through tools/run_render_smoke.sh
## with Xvfb; --headless is intentionally unsuitable because it uses a dummy rasterizer.

const Rules = preload("res://scripts/core/match_rules.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
var main: Variant
var game: Variant
var failures: int = 0
var shot_seen: bool = false
var hit_seen: bool = false
var review_shot_origin: Vector3 = Vector3.ZERO
var review_shot_end: Vector3 = Vector3.ZERO
var review_shot_target: int = -1

func _initialize() -> void:
	create_timer(45.0).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	printerr("RENDER_SMOKE_WATCHDOG timeout; renderer driver did not finish")
	quit(2)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/logs"))
	root.size = Vector2i(960, 540)
	# LAN tests run earlier in CI and persist their callsigns. Keep this solo
	# capture deterministic instead of presenting a test identity as game state.
	var config := root.get_node_or_null("GameConfig")
	if config != null:
		config.set("callsign", "ROOK")
		config.set("primary_weapon", Catalog.DEFAULT_WEAPON)
		config.set("look_sensitivity", 1.0)
	main = load("res://scenes/main.tscn").instantiate()
	main.name = "Main"
	var menu: Variant = main.get_node("MenuLayer/MainMenu")
	menu.touch_layout = true
	root.add_child(main)
	for index in range(8):
		await process_frame
	var menu_captured: bool = await _capture("menu-render.png")
	_check(menu_captured, "menu renders a nonblank Compatibility frame")
	main.menu.solo_button.pressed.emit()
	game = main.game
	_check(game != null, "rendered solo session starts through the real menu")
	if game == null:
		_finish()
		return
	game.hud.touch_visible = true
	game.hud._layout()
	game.rules.countdown_left = 0.05
	for index in range(120):
		await physics_frame
		if game.rules.phase == Rules.Phase.PLAYING:
			break
	_check(game.rules.phase == Rules.Phase.PLAYING, "rendered solo scene reaches live play")
	game.rules.players[2].is_bot = false
	game.remote_inputs[2] = {}
	for index in range(60):
		await physics_frame
		if game.rules.players[1].weapon.equip_remaining <= 0.0:
			break
	_check(game.rules.players[1].weapon.equip_remaining <= 0.0, "rendered initial equip completes")
	_arrange_clear_lane()
	# Teleported CharacterBody transforms reach the physics server on the next
	# physics tick. Match the Checkpoint A scene settle before asserting shot one.
	for index in range(3):
		await physics_frame
	game.combat_event.connect(_on_combat_event)
	_aim_and_fire()
	for index in range(120):
		await physics_frame
		if shot_seen:
			break
	game.clear_automation()
	_check(shot_seen, "rendered solo scene emits a real physics shot")
	_check(hit_seen, "rendered solo scene applies authoritative AR-7 damage")
	_check(review_shot_target == 2, "rendered shot identifies the intended target")
	_check(is_equal_approx(game.rules.players[2].health, 73.0),
		"rendered AR-7 hit leaves target at 73 HP")
	# Damage follows the authority visual sync. Settle presentation before capture
	# so the world-space health label and hit marker describe the same shot.
	for index in range(2):
		await physics_frame
	var combat_captured: bool = await _capture("solo-combat-render.png")
	_check(combat_captured, "arena, operatives, HUD and effects render a nonblank frame")
	_finish()

func _capture(file_name: String) -> bool:
	await RenderingServer.frame_post_draw
	var texture := root.get_texture()
	if texture == null:
		printerr("RENDER_FAIL no root viewport texture for " + file_name)
		return false
	var image := texture.get_image()
	if image == null or image.is_empty():
		printerr("RENDER_FAIL empty viewport image for " + file_name)
		return false
	var path := ProjectSettings.globalize_path("res://build/logs").path_join(file_name)
	var error := image.save_png(path)
	var colors: Dictionary = {}
	var step_x := maxi(1, int(image.get_width() / 16.0))
	var step_y := maxi(1, int(image.get_height() / 16.0))
	for y in range(0, image.get_height(), step_y):
		for x in range(0, image.get_width(), step_x):
			colors[image.get_pixel(x, y).to_rgba32()] = true
	print("RENDER_EVIDENCE file=%s size=%dx%d sampled_colors=%d save_error=%s" % [file_name, image.get_width(), image.get_height(), colors.size(), error_string(error)])
	if error != OK:
		printerr("RENDER_FAIL could not save " + path)
		return false
	if colors.size() < 12:
		printerr("RENDER_FAIL frame appears blank or uniform: " + file_name)
		return false
	if file_name == "solo-combat-render.png":
		_emit_preview(image)
	return true

func _emit_preview(image: Image) -> void:
	# Development-only review transport for sandboxes where Azure downloads EOF.
	# Full-resolution WebP and sub-4096 annotations avoid truncated evidence.
	var preview := image.duplicate() as Image
	preview.resize(960, 540, Image.INTERPOLATE_BILINEAR)
	var quality := 0.55
	var payload := preview.save_webp_to_buffer(true, quality)
	while payload.size() > 21000 and quality > 0.20:
		quality = maxf(0.20, quality - 0.05)
		payload = preview.save_webp_to_buffer(true, quality)
	_check(not payload.is_empty(), "game review preview WebP encoding succeeds")
	if payload.is_empty():
		return
	var path := ProjectSettings.globalize_path("res://build/logs/solo-combat-preview.webp")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_buffer(payload)
		file.close()
	if OS.get_environment("GITHUB_ACTIONS") != "true":
		return
	var encoded := Marshalls.raw_to_base64(payload)
	_check(encoded.length() <= 28000, "game review preview fits eight annotation chunks")
	if encoded.length() > 28000:
		return
	var chunk_size := 3500
	var chunk_count := ceili(float(encoded.length()) / float(chunk_size))
	for index in range(chunk_count):
		var data := encoded.substr(index * chunk_size, chunk_size)
		print("::notice::RIFT-GAME-PREVIEW id=combat chunk=%d/%d encoding=webp-base64 data=%s" % [index + 1, chunk_count, data])
	var diagnostics := ""
	if game != null:
		var local_node: RiftPlayer = game.player_nodes.get(game.local_id)
		if local_node != null and is_instance_valid(local_node.camera):
			diagnostics = " local=%s camera=%s motion=%s spring=%.3f hit=%.3f muzzle=%s shot_origin=%s shot_end=%s" % [
				local_node.global_position, local_node.camera.global_position, local_node.camera_motion.position,
				local_node.camera_rig.spring_length, local_node.camera_rig.get_hit_length(),
				local_node.get_visual_muzzle_position(), review_shot_origin, review_shot_end,
			]
	print("::notice::GAME_RENDER_PREVIEW id=combat bytes=%d chunks=%d width=960 height=540 encoding=webp quality=%.2f%s" % [payload.size(), chunk_count, quality, diagnostics])

func _arrange_clear_lane() -> void:
	var first: PlayerState = game.rules.players[1]
	var second: PlayerState = game.rules.players[2]
	first.position = Vector3(9, 0.05, 4)
	second.position = Vector3(9, 0.05, -4)
	first.yaw = 0.0
	second.yaw = 0.0
	first.pitch = 0.0
	second.pitch = 0.0
	first.spawn_protection = 0.0
	second.spawn_protection = 0.0
	second.is_bot = false
	game.remote_inputs[2] = {}
	game._sync_authority_nodes(true)

func _aim_and_fire() -> void:
	var shooter: PlayerState = game.rules.players[1]
	var target: PlayerState = game.rules.players[2]
	var direction := (target.position - shooter.position).normalized()
	var yaw := atan2(-direction.x, -direction.z)
	var pitch := atan2(direction.y, Vector2(direction.x, direction.z).length())
	game.set_automation_input({
		"x": 0.0, "y": 0.0, "yaw": yaw, "pitch": pitch,
		"fire": true, "reload": false,
		"aim_point": target.position + Vector3(0.0, 1.0, 0.0),
	})

func _on_combat_event(event: Dictionary) -> void:
	if event.get("type") == "shot":
		if not shot_seen:
			review_shot_origin = event.get("origin", Vector3.ZERO)
			review_shot_end = event.get("end", Vector3.ZERO)
			review_shot_target = int(event.get("target", -1))
		shot_seen = true
	elif event.get("type") == "hit" and int(event.get("attacker", -1)) == 1:
		if int(event.get("target", -1)) == 2:
			hit_seen = true

func _check(condition: bool, message: String) -> void:
	if condition:
		print("RENDER_PASS: " + message)
	else:
		failures += 1
		printerr("RENDER_FAIL: " + message)

func _finish() -> void:
	if failures == 0:
		print("RENDER_SMOKE_RESULT PASS")
	else:
		printerr("RENDER_SMOKE_RESULT FAIL failures=%d" % failures)
	quit(0 if failures == 0 else 1)
