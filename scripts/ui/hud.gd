class_name RiftHUD
extends Control
## Landscape combat HUD and index-aware multi-touch input.

signal leave_requested
signal rematch_requested
signal resume_requested
signal menu_opened
signal input_cleared

const Protocol = preload("res://scripts/core/protocol.gd")
const Rules = preload("res://scripts/core/match_rules.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const CYAN := Color("20e3d4")
const ORANGE := Color("ff5b55")
const TEXT := Color("d9fbff")
const MUTED := Color("7894b8")
const ACTION_BUTTONS: Array[StringName] = [&"reload", &"jump", &"sprint", &"crouch", &"slide", &"aim", &"switch"]

var touch_visible: bool = true
var controls_enabled: bool = true
var look_sensitivity: float = 0.0045

var _move_touch: int = -1
var _look_touch: int = -1
var _fire_touch: int = -1
var _action_touches: Dictionary = {}
var _pending_action_edges: int = 0
var _move_origin: Vector2 = Vector2.ZERO
var _move_current: Vector2 = Vector2.ZERO
var _look_last: Vector2 = Vector2.ZERO
var _look_delta: Vector2 = Vector2.ZERO
var _mouse_firing: bool = false
var _reload_requested: bool = false
var _gameplay_input_allowed: bool = false
var _menu_visible: bool = false
var _complete_visible: bool = false

var callsign_label: Label
var health_label: Label
var health_bar: ProgressBar
var score_label: Label
var timer_label: Label
var phase_label: Label
var connection_label: Label
var ammo_label: Label
var weapon_label: Label
var announcement_label: Label
var respawn_label: Label
var killfeed_label: Label
var move_label: Label
var fire_label: Label
var reload_label: Label
var action_labels: Dictionary = {}
var damage_flash: ColorRect
var pause_button: Button
var menu_overlay: ColorRect
var complete_overlay: ColorRect
var complete_title: Label
var complete_score: Label
var complete_reason: Label
var rematch_button: Button

var _announcement_time: float = 0.0
var _hit_marker_time: float = 0.0
var _killfeed_time: float = 0.0
var _joystick_radius: float = 64.0
var _current_phase: int = Rules.Phase.WAITING
var _last_health_bucket: int = -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_visible = DisplayServer.is_touchscreen_available() or OS.has_feature("android")
	var config := get_node_or_null("/root/GameConfig")
	if config != null:
		look_sensitivity = 0.0045 * float(config.get("look_sensitivity"))
	_build_hud()
	resized.connect(_layout)
	resized.connect(queue_redraw)
	call_deferred("_layout")

func _build_hud() -> void:
	damage_flash = ColorRect.new()
	damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_flash.color = Color(1.0, 0.12, 0.10, 0.0)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(damage_flash)

	var health_panel := _panel(CYAN)
	health_panel.name = "HealthPanel"
	add_child(health_panel)
	var health_box := _panel_box(health_panel)
	callsign_label = _label("ROOK", 19, TEXT)
	health_box.add_child(callsign_label)
	health_label = _label("100 HP", 15, CYAN)
	health_box.add_child(health_label)
	health_bar = ProgressBar.new()
	health_bar.max_value = Rules.MAX_HEALTH
	health_bar.value = Rules.MAX_HEALTH
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(260, 16)
	health_bar.add_theme_stylebox_override("background", _style(Color("101b2d"), Color("29415a"), 3))
	health_bar.add_theme_stylebox_override("fill", _style(CYAN.darkened(0.25), CYAN, 3))
	health_box.add_child(health_bar)

	var score_panel := _panel(Color("29415a"))
	score_panel.name = "ScorePanel"
	add_child(score_panel)
	var score_box := _panel_box(score_panel)
	score_box.alignment = BoxContainer.ALIGNMENT_CENTER
	score_label = _label("YOU 0  //  0 RIVAL", 23, TEXT)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(score_label)
	timer_label = _label("03:00", 25, CYAN)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(timer_label)
	phase_label = _label("WAITING", 13, MUTED)
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(phase_label)

	connection_label = _label("OFFLINE", 14, MUTED)
	connection_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	connection_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(connection_label)
	killfeed_label = _label("", 15, TEXT)
	killfeed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(killfeed_label)

	announcement_label = _label("", 36, TEXT)
	announcement_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	announcement_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	announcement_label.add_theme_color_override("font_outline_color", Color("050a14"))
	announcement_label.add_theme_constant_override("outline_size", 8)
	add_child(announcement_label)
	respawn_label = _label("", 25, ORANGE)
	respawn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(respawn_label)

	var default_weapon: RiftWeaponDefinition = Catalog.default_definition()
	ammo_label = _label(
		"%02d / %02d" % [default_weapon.magazine_size, default_weapon.magazine_size],
		36, TEXT)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(ammo_label)
	weapon_label = _label(
		"%s  //  %s" % [default_weapon.display_name, default_weapon.classification],
		14, CYAN)
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(weapon_label)
	move_label = _label("MOVE", 14, MUTED)
	move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(move_label)
	fire_label = _label("FIRE", 20, TEXT)
	fire_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fire_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(fire_label)
	reload_label = _label("RELOAD", 12, TEXT)
	reload_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reload_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(reload_label)
	action_labels[&"reload"] = reload_label
	for action in [&"jump", &"sprint", &"crouch", &"slide", &"aim", &"switch"]:
		var label := _label(str(action).to_upper(), 11, TEXT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(label)
		action_labels[action] = label

	pause_button = Button.new()
	pause_button.text = "II"
	pause_button.tooltip_text = "Tactical menu / Esc"
	pause_button.add_theme_font_size_override("font_size", 20)
	pause_button.add_theme_stylebox_override("normal", _style(Color("101b2d"), MUTED, 4))
	pause_button.pressed.connect(toggle_menu)
	add_child(pause_button)

	_build_menu_overlay()
	_build_complete_overlay()

func _build_menu_overlay() -> void:
	menu_overlay = ColorRect.new()
	menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_overlay.color = Color(0.015, 0.025, 0.05, 0.90)
	menu_overlay.visible = false
	add_child(menu_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_overlay.add_child(center)
	var panel := _panel(CYAN)
	panel.custom_minimum_size = Vector2(430, 0)
	center.add_child(panel)
	var box := _panel_box(panel)
	box.add_theme_constant_override("separation", 18)
	box.add_child(_label("TACTICAL MENU", 28, CYAN))
	box.add_child(_label("LAN simulation continues while this menu is open.", 15, MUTED))
	box.add_child(_label("LOOK SENSITIVITY  ·  WASD / JUMP J / SPRINT SHIFT / CROUCH C / SLIDE V / AIM Q", 12, MUTED))
	var sensitivity := HSlider.new()
	sensitivity.min_value = 0.5
	sensitivity.max_value = 2.0
	sensitivity.step = 0.05
	var session_config := get_node_or_null("/root/GameConfig")
	sensitivity.value = float(session_config.get("look_sensitivity")) if session_config != null else 1.0
	sensitivity.custom_minimum_size.y = 32
	sensitivity.value_changed.connect(func(value: float) -> void:
		look_sensitivity = 0.0045 * value
		var current_config := get_node_or_null("/root/GameConfig")
		if current_config != null:
			current_config.set("look_sensitivity", value)
			current_config.call("save_settings")
	)
	box.add_child(sensitivity)
	var resume := _button("RESUME", CYAN)
	resume.pressed.connect(func() -> void:
		set_menu_open(false)
		resume_requested.emit()
	)
	box.add_child(resume)
	var leave := _button("ABORT TO MAIN MENU", ORANGE)
	leave.pressed.connect(func() -> void: leave_requested.emit())
	box.add_child(leave)

func _build_complete_overlay() -> void:
	complete_overlay = ColorRect.new()
	complete_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	complete_overlay.color = Color(0.015, 0.025, 0.05, 0.92)
	complete_overlay.visible = false
	add_child(complete_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	complete_overlay.add_child(center)
	var panel := _panel(ORANGE)
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var box := _panel_box(panel)
	box.add_theme_constant_override("separation", 16)
	complete_title = _label("MATCH COMPLETE", 34, TEXT)
	complete_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(complete_title)
	complete_score = _label("", 23, CYAN)
	complete_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(complete_score)
	complete_reason = _label("", 15, MUTED)
	complete_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(complete_reason)
	rematch_button = _button("REMATCH", CYAN)
	rematch_button.pressed.connect(func() -> void: rematch_requested.emit())
	box.add_child(rematch_button)
	var leave := _button("RETURN TO MAIN MENU", ORANGE)
	leave.pressed.connect(func() -> void: leave_requested.emit())
	box.add_child(leave)

func _panel(border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.025, 0.055, 0.095, 0.88), border.darkened(0.25), 7))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(margin)
	# Boxes are added to the margin by _panel_box; this helper stores it for layout callers.
	panel.set_meta("margin", margin)
	return panel

func _panel_box(panel: PanelContainer) -> VBoxContainer:
	var margin: MarginContainer = panel.get_meta("margin")
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)
	return box

func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(text_value: String, accent: Color) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size.y = 50
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_stylebox_override("normal", _style(Color("101f31"), accent.darkened(0.25), 4))
	button.add_theme_stylebox_override("hover", _style(accent.darkened(0.65), accent, 4))
	button.add_theme_stylebox_override("pressed", _style(accent.darkened(0.45), accent, 4))
	return button

func _style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _layout() -> void:
	if not is_instance_valid(health_bar):
		return
	var health_panel := get_node("HealthPanel") as PanelContainer
	health_panel.position = Vector2(22, 18)
	health_panel.size = Vector2(300, 112)
	var score_panel := get_node("ScorePanel") as PanelContainer
	score_panel.position = Vector2((size.x - 390) * 0.5, 18)
	score_panel.size = Vector2(390, 116)
	connection_label.position = Vector2(size.x - 430, 20)
	connection_label.size = Vector2(350, 64)
	killfeed_label.position = Vector2(size.x - 460, 92)
	killfeed_label.size = Vector2(430, 100)
	announcement_label.position = Vector2(0, size.y * 0.20)
	announcement_label.size = Vector2(size.x, 100)
	respawn_label.position = Vector2(0, size.y * 0.60)
	respawn_label.size = Vector2(size.x, 50)
	var scale := _ui_scale()
	# Keep ammunition above the reload hit target at every supported scale.
	# The old fixed offset placed the reload button directly on the ammo text.
	var reload_top := _reload_center().y - _action_radius(&"reload")
	ammo_label.position = Vector2(size.x - 360, reload_top - 18.0 * scale - 50.0)
	ammo_label.size = Vector2(330, 50)
	weapon_label.position = Vector2(size.x - 380, ammo_label.position.y - 34.0)
	weapon_label.size = Vector2(350, 30)
	_joystick_radius = 64.0 * scale
	move_label.position = _move_center() - Vector2(60, 12) * scale
	move_label.size = Vector2(120, 30) * scale
	fire_label.position = _fire_center() - Vector2(70, 18) * scale
	fire_label.size = Vector2(140, 36) * scale
	for action in ACTION_BUTTONS:
		var label: Label = action_labels[action]
		label.position = _action_center(action) - Vector2(58, 10) * scale
		label.size = Vector2(116, 20) * scale
	pause_button.position = Vector2(size.x - 76, 18)
	pause_button.size = Vector2(52, 44)
	move_label.visible = touch_visible
	fire_label.visible = touch_visible
	for label in action_labels.values():
		label.visible = touch_visible
	queue_redraw()

func _ui_scale() -> float:
	return clampf(minf(size.x / 1280.0, size.y / 720.0), 0.5, 1.0)

func _move_center() -> Vector2:
	var scale := _ui_scale()
	return _move_origin if _move_touch >= 0 else Vector2(132.0 * scale, size.y - 132.0 * scale)

func _fire_center() -> Vector2:
	var scale := _ui_scale()
	return Vector2(size.x - 116.0 * scale, size.y - 116.0 * scale)

func _reload_center() -> Vector2:
	return _action_center(&"reload")

func _action_center(action: StringName) -> Vector2:
	var scale := _ui_scale()
	match action:
		&"reload":
			return Vector2(size.x - 116.0 * scale, size.y - 250.0 * scale)
		&"jump":
			return Vector2(size.x - 270.0 * scale, size.y - 240.0 * scale)
		&"sprint":
			return Vector2(size.x - 400.0 * scale, size.y - 100.0 * scale)
		&"crouch":
			return Vector2(size.x - 400.0 * scale, size.y - 200.0 * scale)
		&"slide":
			return Vector2(size.x - 520.0 * scale, size.y - 100.0 * scale)
		&"aim":
			return Vector2(size.x - 270.0 * scale, size.y - 116.0 * scale)
		&"switch":
			return Vector2(size.x - 520.0 * scale, size.y - 200.0 * scale)
	return Vector2.ZERO

func _action_radius(action: StringName) -> float:
	var scale := _ui_scale()
	match action:
		&"reload":
			return 54.0 * scale
		&"jump", &"aim":
			return 52.0 * scale
		&"switch":
			return 44.0 * scale
	return 48.0 * scale

func _action_bit(action: StringName) -> int:
	match action:
		&"sprint":
			return Protocol.ACTION_SPRINT
		&"crouch":
			return Protocol.ACTION_CROUCH
		&"aim":
			return Protocol.ACTION_AIM
		&"jump":
			return Protocol.ACTION_JUMP
		&"slide":
			return Protocol.ACTION_SLIDE
		&"switch":
			return Protocol.ACTION_SWITCH
	return 0

func _draw() -> void:
	if controls_enabled and _gameplay_input_allowed:
		var center := size * 0.5
		var color := ORANGE if _hit_marker_time > 0.0 else Color(0.85, 0.98, 1.0, 0.82)
		if _hit_marker_time > 0.0:
			draw_line(center + Vector2(-13, -13), center + Vector2(-5, -5), color, 2.0)
			draw_line(center + Vector2(13, -13), center + Vector2(5, -5), color, 2.0)
			draw_line(center + Vector2(-13, 13), center + Vector2(-5, 5), color, 2.0)
			draw_line(center + Vector2(13, 13), center + Vector2(5, 5), color, 2.0)
		else:
			draw_line(center + Vector2(-18, 0), center + Vector2(-7, 0), color, 1.5)
			draw_line(center + Vector2(18, 0), center + Vector2(7, 0), color, 1.5)
			draw_line(center + Vector2(0, -18), center + Vector2(0, -7), color, 1.5)
			draw_line(center + Vector2(0, 18), center + Vector2(0, 7), color, 1.5)
			draw_circle(center, 1.5, color)
	if touch_visible and controls_enabled:
		var scale := _ui_scale()
		var move_center := _move_center()
		draw_circle(move_center, 76.0 * scale, Color(0.03, 0.08, 0.13, 0.48))
		draw_arc(move_center, 76.0 * scale, 0, TAU, 48, Color(0.12, 0.89, 0.83, 0.55), 2.0, true)
		var knob := move_center
		if _move_touch >= 0:
			knob += (_move_current - _move_origin).limit_length(_joystick_radius)
		draw_circle(knob, 30.0 * scale, Color(0.12, 0.89, 0.83, 0.30))
		draw_arc(knob, 30.0 * scale, 0, TAU, 32, CYAN, 2.0, true)
		var fire_color := ORANGE if is_firing() else Color("b94b52")
		draw_circle(_fire_center(), 68.0 * scale, Color(fire_color, 0.38))
		draw_arc(_fire_center(), 68.0 * scale, 0, TAU, 48, fire_color.lightened(0.25), 3.0, true)
		for action in ACTION_BUTTONS:
			var center := _action_center(action)
			var radius := _action_radius(action) * 0.82
			var active := _action_touches.has(action)
			var color := ORANGE if active else CYAN.darkened(0.15)
			draw_circle(center, radius, Color(0.03, 0.08, 0.13, 0.65))
			draw_arc(center, radius, 0, TAU, 32, color, 3.0 if active else 2.0, true)

func _input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventScreenTouch:
		if pause_button.get_global_rect().has_point(event.position):
			return
		_handle_touch(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_handle_drag(event.index, event.position)
	elif not DisplayServer.is_touchscreen_available():
		_handle_desktop(event)

func _handle_desktop(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look_delta += event.relative
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_mouse_firing = event.pressed
			get_viewport().set_input_as_handled()

func _handle_touch(index: int, position: Vector2, pressed: bool) -> void:
	if pressed:
		if position.distance_to(_fire_center()) <= 78.0 * _ui_scale():
			if _fire_touch < 0:
				_fire_touch = index
			else:
				return
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
		for action in ACTION_BUTTONS:
			if position.distance_to(_action_center(action)) <= _action_radius(action):
				if _action_touches.has(action):
					return
				_action_touches[action] = index
				if action == &"reload":
					_reload_requested = true
				else:
					_pending_action_edges |= _action_bit(action) & Protocol.EDGE_ACTION_MASK
				get_viewport().set_input_as_handled()
				queue_redraw()
				return
		if _move_touch < 0 and position.x < size.x * 0.46 and position.y > size.y * 0.25:
			_move_touch = index
			_move_origin = position
			_move_current = position
		elif _look_touch < 0 and position.x > size.x * 0.38:
			_look_touch = index
			_look_last = position
		else:
			return
	else:
		if index == _fire_touch:
			_fire_touch = -1
		elif index == _move_touch:
			_move_touch = -1
		elif index == _look_touch:
			_look_touch = -1
		else:
			var released := false
			for action in _action_touches.keys():
				if int(_action_touches[action]) == index:
					_action_touches.erase(action)
					released = true
					break
			if not released:
				return
	get_viewport().set_input_as_handled()
	queue_redraw()

func _handle_drag(index: int, position: Vector2) -> void:
	if index == _move_touch:
		_move_current = position
	elif index == _look_touch:
		_look_delta += position - _look_last
		_look_last = position
	else:
		return
	get_viewport().set_input_as_handled()
	queue_redraw()

func get_move_input() -> Vector2:
	if _move_touch < 0:
		return Vector2.ZERO
	return ((_move_current - _move_origin) / _joystick_radius).limit_length(1.0)

func consume_look() -> Vector2:
	var result := _look_delta * look_sensitivity
	_look_delta = Vector2.ZERO
	return result

func is_firing() -> bool:
	return _fire_touch >= 0 or _mouse_firing

func consume_reload() -> bool:
	var requested := _reload_requested
	_reload_requested = false
	return requested

func is_action_held(action_flag: int) -> bool:
	for action in ACTION_BUTTONS:
		if _action_bit(action) == action_flag and _action_touches.has(action):
			return true
	return false

func consume_action_edges() -> int:
	var requested := _pending_action_edges
	_pending_action_edges = 0
	return requested

func clear_input() -> void:
	var had_input := _move_touch >= 0 or _look_touch >= 0 or _fire_touch >= 0 \
		or not _action_touches.is_empty() or _mouse_firing or _reload_requested \
		or _pending_action_edges != 0 or _look_delta != Vector2.ZERO
	_move_touch = -1
	_look_touch = -1
	_fire_touch = -1
	_action_touches.clear()
	_mouse_firing = false
	_reload_requested = false
	_pending_action_edges = 0
	_look_delta = Vector2.ZERO
	_move_current = _move_origin
	if had_input:
		input_cleared.emit()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear_input()

func update_state(local: PlayerState, states: Dictionary, phase: int, time_left: float, countdown: float, status: String, local_id: int) -> void:
	if not is_instance_valid(health_bar):
		return
	_current_phase = phase
	_gameplay_input_allowed = local != null and local.alive and (phase == Rules.Phase.PLAYING or phase == Rules.Phase.COUNTDOWN)
	_refresh_controls()
	if local != null:
		callsign_label.text = local.callsign + ("  ·  BOT" if local.is_bot else "")
		health_label.text = "%d HP%s" % [ceili(local.health), "  ·  PROTECTED" if local.spawn_protection > 0.0 else ""]
		health_bar.value = local.health
		var health_bucket := 0 if local.health <= 34.0 else 1
		if health_bucket != _last_health_bucket:
			_last_health_bucket = health_bucket
			var health_color := ORANGE if health_bucket == 0 else CYAN
			health_bar.add_theme_stylebox_override("fill", _style(health_color.darkened(0.25), health_color, 3))
		var definition := local.weapon.definition
		weapon_label.text = "%s  //  %s" % [definition.display_name, definition.classification]
		if local.weapon.reload_remaining > 0.0:
			ammo_label.text = "RELOADING  %.1f" % local.weapon.reload_remaining
		else:
			ammo_label.text = "%02d / %02d" % [local.weapon.ammo, definition.magazine_size]
		respawn_label.text = "REDEPLOY IN  %.1f" % local.respawn_remaining if not local.alive and phase == Rules.Phase.PLAYING else ""
	else:
		respawn_label.text = ""
	var total_seconds := int(ceil(time_left))
	var minutes := floori(float(total_seconds) / 60.0)
	var seconds := total_seconds % 60
	timer_label.text = "%02d:%02d" % [minutes, seconds]
	connection_label.text = status
	var opponent: PlayerState = null
	for id in states:
		if int(id) != local_id:
			opponent = states[id]
			break
	if local != null and opponent != null:
		score_label.text = "%s %d  //  %d %s" % [local.callsign, local.score, opponent.score, opponent.callsign]
	elif local != null:
		score_label.text = "%s %d  //  WAITING" % [local.callsign, local.score]
	else:
		score_label.text = "CONNECTING"
	match phase:
		Rules.Phase.WAITING:
			phase_label.text = "STAGING"
			if _announcement_time <= 0.0:
				announcement_label.text = status
		Rules.Phase.COUNTDOWN:
			phase_label.text = "DEPLOYMENT"
			announcement_label.text = "DEPLOY IN  %d" % ceili(countdown)
			_announcement_time = 0.0
		Rules.Phase.PLAYING:
			phase_label.text = "WEAPONS FREE"
			if _announcement_time <= 0.0:
				announcement_label.text = ""
		Rules.Phase.COMPLETE:
			phase_label.text = "COMPLETE"
			announcement_label.text = ""

func _refresh_controls() -> void:
	controls_enabled = _gameplay_input_allowed and not _menu_visible and not _complete_visible
	if not controls_enabled:
		clear_input()
	if is_instance_valid(pause_button):
		pause_button.visible = not _complete_visible
	if is_instance_valid(move_label):
		move_label.visible = touch_visible and controls_enabled
		fire_label.visible = touch_visible and controls_enabled
		for label in action_labels.values():
			label.visible = touch_visible and controls_enabled
	queue_redraw()

func announce(text_value: String, duration: float = 2.0) -> void:
	announcement_label.text = text_value
	_announcement_time = duration

func show_hit_marker(killed: bool = false) -> void:
	_hit_marker_time = 0.24 if killed else 0.15
	queue_redraw()

func flash_damage() -> void:
	damage_flash.color = Color(1.0, 0.12, 0.10, 0.24)
	var tween := create_tween()
	tween.tween_property(damage_flash, "color:a", 0.0, 0.28)

func add_kill_feed(text_value: String) -> void:
	var previous := killfeed_label.text.split("\n", false)
	var lines := PackedStringArray()
	lines.append(text_value)
	for line in previous:
		if lines.size() >= 3:
			break
		lines.append(line)
	killfeed_label.text = "\n".join(lines)
	_killfeed_time = 4.0

func show_match_complete(winner_id: int, local_id: int, scores: Dictionary, names: Dictionary, reason: String) -> void:
	_complete_visible = true
	_menu_visible = false
	menu_overlay.visible = false
	complete_overlay.visible = true
	if winner_id < 0:
		complete_title.text = "DRAW"
		complete_title.add_theme_color_override("font_color", TEXT)
	elif winner_id == local_id:
		complete_title.text = "VICTORY"
		complete_title.add_theme_color_override("font_color", CYAN)
	else:
		complete_title.text = "DEFEAT"
		complete_title.add_theme_color_override("font_color", ORANGE)
	var lines := PackedStringArray()
	for id in scores:
		lines.append("%s   %d" % [names.get(id, "OPERATIVE"), int(scores[id])])
	complete_score.text = "\n".join(lines)
	complete_reason.text = reason + "  ·  FIRST TO %d / %.0f SECONDS" % [Rules.SCORE_LIMIT, Rules.MATCH_DURATION]
	_refresh_controls()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func hide_match_complete() -> void:
	_complete_visible = false
	complete_overlay.visible = false
	_announcement_time = 0.0
	_refresh_controls()

func set_menu_open(open: bool) -> void:
	if _complete_visible:
		return
	_menu_visible = open
	menu_overlay.visible = open
	_refresh_controls()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED

func toggle_menu() -> void:
	if _complete_visible:
		return
	set_menu_open(not _menu_visible)
	if _menu_visible:
		menu_opened.emit()
	else:
		resume_requested.emit()

func is_menu_open() -> bool:
	return _menu_visible

func _process(delta: float) -> void:
	_announcement_time = maxf(0.0, _announcement_time - delta)
	_hit_marker_time = maxf(0.0, _hit_marker_time - delta)
	_killfeed_time = maxf(0.0, _killfeed_time - delta)
	if _announcement_time == 0.0 and _current_phase == Rules.Phase.PLAYING and is_instance_valid(announcement_label) and not _complete_visible:
		announcement_label.text = ""
	if _killfeed_time == 0.0 and is_instance_valid(killfeed_label):
		killfeed_label.text = ""
	queue_redraw()
