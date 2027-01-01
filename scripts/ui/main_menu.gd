class_name RiftMainMenu
extends Control
## Offline deployment menu. All connection information stays on this device.

signal solo_requested
signal host_requested
signal join_requested(address: String, port: int)
signal quit_requested

const Rules = preload("res://scripts/core/match_rules.gd")
const Catalog = preload("res://scripts/core/weapon_catalog.gd")
const CYAN := Color("20e3d4")
const ORANGE := Color("ff5b55")
const TEXT := Color("d9fbff")
const MUTED := Color("7894b8")

var callsign_edit: LineEdit
var primary_option: OptionButton
var loadout_summary: Label
var address_edit: LineEdit
var port_edit: SpinBox
var error_label: Label
var status_label: Label
var solo_button: Button
var host_button: Button
var join_button: Button
var margin: MarginContainer
var scroll: ScrollContainer
var page: VBoxContainer
var columns: GridContainer
var deployment_panel: PanelContainer
var manual_panel: PanelContainer
var brand: Label
var touch_layout: bool = OS.has_feature("android")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	refresh_from_config()
	resized.connect(queue_redraw)
	resized.connect(_update_layout)
	call_deferred("_update_layout")

func _build_ui() -> void:
	margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	margin.add_child(scroll)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 18)
	scroll.add_child(page)

	brand = _label("RIFT // OPS", 44, TEXT)
	page.add_child(brand)
	var subtitle := _label("AUTONOMOUS ARENA PROTOCOL  ·  PROTOTYPE 0.1.0", 15, CYAN)
	page.add_child(subtitle)

	columns = GridContainer.new()
	columns.columns = 2
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("h_separation", 22)
	columns.add_theme_constant_override("v_separation", 22)
	page.add_child(columns)

	deployment_panel = PanelContainer.new()
	deployment_panel.custom_minimum_size = Vector2(300, 0)
	deployment_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	callsign_edit.custom_minimum_size.y = 56 if touch_layout else 44
	deployment.add_child(callsign_edit)
	deployment.add_child(_label("PRIMARY  //  P-11 SIDEARM INCLUDED", 13, MUTED))
	primary_option = OptionButton.new()
	primary_option.custom_minimum_size.y = 56 if touch_layout else 44
	for weapon_id in Catalog.primary_identifiers():
		var definition: RiftWeaponDefinition = Catalog.get_definition(weapon_id)
		primary_option.add_item("%s  //  %s" % [definition.display_name, definition.classification])
		primary_option.set_item_metadata(primary_option.item_count - 1, weapon_id)
	primary_option.item_selected.connect(_on_primary_selected)
	deployment.add_child(primary_option)
	loadout_summary = _label("", 14, TEXT)
	loadout_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deployment.add_child(loadout_summary)
	solo_button = _button("SOLO TRAINING  //  OFFLINE BOT", CYAN)
	solo_button.pressed.connect(_on_solo)
	deployment.add_child(solo_button)
	deployment.add_child(HSeparator.new())
	deployment.add_child(_label("LAN  //  TWO PLAYERS · ENet", 17, TEXT))
	host_button = _button("HOST WI-FI MATCH", CYAN)
	host_button.pressed.connect(_on_host)
	deployment.add_child(host_button)
	address_edit = LineEdit.new()
	address_edit.placeholder_text = "Host numeric IP · e.g. 192.168.43.1"
	address_edit.custom_minimum_size.y = 56 if touch_layout else 42
	deployment.add_child(address_edit)
	var port_row := HBoxContainer.new()
	port_row.add_child(_label("UDP PORT", 13, MUTED))
	port_edit = SpinBox.new()
	port_edit.min_value = 1024
	port_edit.max_value = 65535
	port_edit.step = 1
	port_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_edit.custom_minimum_size.y = 56 if touch_layout else 0
	port_row.add_child(port_edit)
	deployment.add_child(port_row)
	join_button = _button("JOIN HOST", ORANGE)
	join_button.pressed.connect(_on_join)
	deployment.add_child(join_button)
	error_label = _label("", 14, ORANGE)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.custom_minimum_size.y = 38
	deployment.add_child(error_label)

	manual_panel = PanelContainer.new()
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
	var default_weapon: RiftWeaponDefinition = Catalog.default_definition()
	var hits_to_kill := ceili(Rules.MAX_HEALTH / default_weapon.damage)
	var weapon_title := "%s %s" % [default_weapon.display_name, default_weapon.classification]
	manual.add_child(_label(weapon_title, 18, TEXT))
	var magazine_text := "%d-round magazine · %.0f damage · %d hits per elimination" % [
		default_weapon.magazine_size, default_weapon.damage, hits_to_kill,
	]
	var score_text := "First to %d eliminations or highest score at %02d:00 wins." % [
		Rules.SCORE_LIMIT, floori(Rules.MATCH_DURATION / 60.0),
	]
	var respawn_text := "Respawn: %.1f s · Spawn protection: %.1f s" % [
		Rules.RESPAWN_DELAY, Rules.SPAWN_PROTECTION,
	]
	var manual_summary := magazine_text + "\n" + score_text + "\n" + respawn_text
	manual.add_child(_label(manual_summary, 15, MUTED))
	manual.add_child(_label(
		"P-11: 15 rounds · 29 damage · semi-automatic · 1.4 s reload", 15, TEXT))
	manual.add_child(_label(
		"SWITCH / Tab: host-authoritative primary ↔ P-11. "
		+ "Reload cancels on switch; holstered ammo persists.", 15, MUTED))
	manual.add_child(HSeparator.new())
	manual.add_child(_label("HOTSPOT SETUP", 16, ORANGE))
	manual.add_child(_label("One phone hosts its Wi-Fi hotspot. Both phones join it.\nThe host waiting screen shows detected IPv4 candidates; if none\nappear, use the hotspot details. Mobile data/internet is not required.\nKeep UDP 4757 unchanged on both phones.", 15, TEXT))

	var footer := HBoxContainer.new()
	page.add_child(footer)
	status_label = _label("OFFLINE READY  ·  NO ACCOUNT  ·  NO CLOUD", 14, MUTED)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(status_label)
	var quit_button := _button("QUIT", MUTED)
	quit_button.custom_minimum_size = Vector2(100, 88 if touch_layout else 40)
	quit_button.pressed.connect(func() -> void: quit_requested.emit())
	footer.add_child(quit_button)

func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", _scaled_font_size(font_size))
	label.add_theme_color_override("font_color", color)
	return label

func _button(text_value: String, accent: Color) -> Button:
	var button := Button.new()
	button.text = text_value
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 88 if touch_layout else 46
	button.add_theme_font_size_override("font_size", _scaled_font_size(17))
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(Color("101f31"), accent.darkened(0.25)))
	button.add_theme_stylebox_override("hover", _button_style(accent.darkened(0.65), accent))
	button.add_theme_stylebox_override("pressed", _button_style(accent.darkened(0.45), accent))
	return button

func _scaled_font_size(font_size: int) -> int:
	return int(round(font_size * 1.5)) if touch_layout else font_size

func _update_layout() -> void:
	if not is_instance_valid(columns) or not is_instance_valid(scroll):
		return
	var compact := size.x < 1000.0 or size.y < 600.0
	columns.columns = 1 if compact else 2
	var outer_margin := 16 if size.x < 700.0 else 34
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, outer_margin)
	deployment_panel.custom_minimum_size.x = 0.0 if compact else 300.0
	manual_panel.custom_minimum_size.x = 0.0
	brand.add_theme_font_size_override("font_size", _scaled_font_size(34 if size.x < 700.0 else 44))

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
	for index in range(primary_option.item_count):
		if StringName(str(primary_option.get_item_metadata(index))) == GameConfig.primary_weapon:
			primary_option.select(index)
			break
	_update_loadout_summary()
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

func _selected_primary() -> StringName:
	var index := primary_option.selected
	if index < 0 or index >= primary_option.item_count:
		return Catalog.DEFAULT_WEAPON
	return StringName(str(primary_option.get_item_metadata(index)))

func _on_primary_selected(_index: int) -> void:
	GameConfig.sanitize_primary(_selected_primary())
	_update_loadout_summary()

func _update_loadout_summary() -> void:
	if not is_instance_valid(loadout_summary) or not is_instance_valid(primary_option):
		return
	var definition: RiftWeaponDefinition = Catalog.get_definition(_selected_primary())
	var loadout_format := (
		"%s: %.0f dmg · %.0f RPM · %d rounds · %.1f s reload / %.2f s equip\n"
		+ "P-11: 29 dmg · 400 RPM · 15 rounds · 1.4 s reload / 0.25 s equip"
	)
	loadout_summary.text = loadout_format % [
		definition.display_name, definition.damage, definition.rpm, definition.magazine_size,
		definition.reload_time, definition.equip_time,
	]

func _save_loadout() -> void:
	GameConfig.sanitize_primary(_selected_primary())

func _on_solo() -> void:
	_save_callsign()
	_save_loadout()
	GameConfig.save_settings()
	solo_requested.emit()

func _on_host() -> void:
	_save_callsign()
	_save_loadout()
	GameConfig.port = int(port_edit.value)
	GameConfig.save_settings()
	host_requested.emit()

func _on_join() -> void:
	_save_callsign()
	_save_loadout()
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
