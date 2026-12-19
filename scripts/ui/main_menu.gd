class_name RiftMainMenu
extends Control
## Offline deployment menu. All connection information stays on this device.

signal solo_requested
signal host_requested
signal join_requested(address: String, port: int)
signal quit_requested

const CYAN := Color("20e3d4")
const ORANGE := Color("ff5b55")
const TEXT := Color("d9fbff")
const MUTED := Color("7894b8")

var callsign_edit: LineEdit
var address_edit: LineEdit
var port_edit: SpinBox
var error_label: Label
var status_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	refresh_from_config()
	resized.connect(queue_redraw)

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 34)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 18)
	margin.add_child(page)

	var brand := Label.new()
	brand.text = "RIFT // OPS"
	brand.add_theme_font_size_override("font_size", 44)
	brand.add_theme_color_override("font_color", TEXT)
	page.add_child(brand)
	var subtitle := Label.new()
	subtitle.text = "AUTONOMOUS ARENA PROTOCOL  ·  PROTOTYPE 0.1.0"
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", CYAN)
	page.add_child(subtitle)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 22)
	page.add_child(columns)

	var deployment_panel := PanelContainer.new()
	deployment_panel.custom_minimum_size = Vector2(500, 0)
	deployment_panel.add_theme_stylebox_override("panel", _panel_style(CYAN))
	columns.add_child(deployment_panel)
	var deployment_margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		deployment_margin.add_theme_constant_override("margin_" + side, 24)
	deployment_panel.add_child(deployment_margin)
	var deployment := VBoxContainer.new()
	deployment.add_theme_constant_override("separation", 11)
	deployment_margin.add_child(deployment)
	deployment.add_child(_label("DEPLOYMENT", 20, CYAN))
	deployment.add_child(_label("CALLSIGN", 13, MUTED))
	callsign_edit = LineEdit.new()
	callsign_edit.max_length = 12
	callsign_edit.placeholder_text = "OPERATIVE"
	callsign_edit.custom_minimum_size.y = 44
	deployment.add_child(callsign_edit)
	var solo_button := _button("SOLO TRAINING  //  OFFLINE BOT", CYAN)
	solo_button.pressed.connect(_on_solo)
	deployment.add_child(solo_button)
	deployment.add_child(HSeparator.new())
	deployment.add_child(_label("LAN  //  TWO PLAYERS · ENet", 17, TEXT))
	var host_button := _button("HOST WI-FI MATCH", CYAN)
	host_button.pressed.connect(_on_host)
	deployment.add_child(host_button)
	address_edit = LineEdit.new()
	address_edit.placeholder_text = "Host numeric IP · e.g. 192.168.43.1"
	address_edit.custom_minimum_size.y = 42
	deployment.add_child(address_edit)
	var port_row := HBoxContainer.new()
	port_row.add_child(_label("UDP PORT", 13, MUTED))
	port_edit = SpinBox.new()
	port_edit.min_value = 1024
	port_edit.max_value = 65535
	port_edit.step = 1
	port_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_row.add_child(port_edit)
	deployment.add_child(port_row)
	var join_button := _button("JOIN HOST", ORANGE)
	join_button.pressed.connect(_on_join)
	deployment.add_child(join_button)
	error_label = _label("", 14, ORANGE)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.custom_minimum_size.y = 38
	deployment.add_child(error_label)

	var manual_panel := PanelContainer.new()
	manual_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	manual_panel.add_theme_stylebox_override("panel", _panel_style(Color("29415a")))
	columns.add_child(manual_panel)
	var manual_margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		manual_margin.add_theme_constant_override("margin_" + side, 26)
	manual_panel.add_child(manual_margin)
	var manual := VBoxContainer.new()
	manual.add_theme_constant_override("separation", 13)
	manual_margin.add_child(manual)
	manual.add_child(_label("FIELD MANUAL", 20, ORANGE))
	manual.add_child(_label("01  MOVE", 16, CYAN))
	manual.add_child(_label("Left touch stick · WASD / arrow keys", 16, TEXT))
	manual.add_child(_label("02  AIM", 16, CYAN))
	manual.add_child(_label("Drag the right side · mouse look on desktop", 16, TEXT))
	manual.add_child(_label("03  ENGAGE", 16, CYAN))
	manual.add_child(_label("FIRE button / left mouse · R to reload", 16, TEXT))
	manual.add_child(HSeparator.new())
	manual.add_child(_label("VX-9 PULSE RIFLE", 18, TEXT))
	manual.add_child(_label("12-round magazine · 34 damage · 3 hits per elimination\nFirst to 5 eliminations or highest score at 03:00 wins.\nRespawn: 2.5 s · Spawn protection: 1.5 s", 15, MUTED))
	manual.add_child(HSeparator.new())
	manual.add_child(_label("HOTSPOT SETUP", 16, ORANGE))
	manual.add_child(_label("One phone hosts its Wi-Fi hotspot. Both phones join it,\nthen the client enters the host's hotspot IP. Mobile data\nand internet access are not required. UDP 4757 must be allowed.", 15, TEXT))

	var footer := HBoxContainer.new()
	page.add_child(footer)
	status_label = _label("OFFLINE READY  ·  NO ACCOUNT  ·  NO CLOUD", 14, MUTED)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(status_label)
	var quit_button := _button("QUIT", MUTED)
	quit_button.custom_minimum_size = Vector2(100, 40)
	quit_button.pressed.connect(func() -> void: quit_requested.emit())
	footer.add_child(quit_button)

func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text_value: String, accent: Color) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size.y = 46
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(Color("101f31"), accent.darkened(0.25)))
	button.add_theme_stylebox_override("hover", _button_style(accent.darkened(0.65), accent))
	button.add_theme_stylebox_override("pressed", _button_style(accent.darkened(0.45), accent))
	return button

func _panel_style(border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.055, 0.095, 0.94)
	style.border_color = border.darkened(0.25)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	return style

func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style

func refresh_from_config() -> void:
	if not is_instance_valid(callsign_edit):
		return
	callsign_edit.text = GameConfig.callsign
	address_edit.text = GameConfig.host_address
	port_edit.value = GameConfig.port
	error_label.text = GameConfig.last_error

func show_error(message: String) -> void:
	GameConfig.last_error = message
	if is_instance_valid(error_label):
		error_label.text = message
	if is_instance_valid(status_label):
		status_label.text = "CONNECTION FAILED  ·  CHECK HOTSPOT / IP / UDP PORT"

func _save_callsign() -> void:
	GameConfig.sanitize_callsign(callsign_edit.text)
	callsign_edit.text = GameConfig.callsign

func _on_solo() -> void:
	_save_callsign()
	GameConfig.save_settings()
	solo_requested.emit()

func _on_host() -> void:
	_save_callsign()
	GameConfig.port = int(port_edit.value)
	GameConfig.save_settings()
	host_requested.emit()

func _on_join() -> void:
	_save_callsign()
	var address := address_edit.text.strip_edges()
	if not address.is_valid_ip_address() or not address.contains("."):
		show_error("Enter the host's numeric IPv4 address (not a website).")
		return
	GameConfig.port = int(port_edit.value)
	GameConfig.save_settings()
	join_requested.emit(address, GameConfig.port)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("050a14"))
	var grid := Color(0.08, 0.35, 0.40, 0.18)
	for x in range(0, int(size.x) + 1, 64):
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid, 1.0)
	for y in range(0, int(size.y) + 1, 64):
		draw_line(Vector2(0, y), Vector2(size.x, y), grid, 1.0)
	var ox := size.x * 0.78
	var oy := size.y * 0.48
	var cyan_poly := PackedVector2Array([
		Vector2(ox - 90, oy + 260), Vector2(ox + 90, oy - 280),
		Vector2(ox + 145, oy - 280), Vector2(ox - 35, oy + 260),
	])
	draw_colored_polygon(cyan_poly, Color(0.12, 0.89, 0.83, 0.055))
	var orange_poly := PackedVector2Array([
		Vector2(ox + 30, oy + 300), Vector2(ox + 220, oy - 220),
		Vector2(ox + 260, oy - 220), Vector2(ox + 70, oy + 300),
	])
	draw_colored_polygon(orange_poly, Color(1.0, 0.36, 0.33, 0.045))
