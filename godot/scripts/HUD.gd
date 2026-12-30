class_name BabelHUD
extends CanvasLayer

signal enter_pressed()
signal waypoint_clicked(index: int)
signal music_toggle_clicked()
signal skip_cycle_clicked()

var _start_overlay: ColorRect
var _hud_root: Control
var _zone_label: Label
var _mode_badge: Label
var _ground_badge: Label
var _cam_badge: Label
var _hit_label: Label
var _coords_label: Label
var _music_btn: Button
var _start_music_btn: Button
var _wp_buttons: Array[Button] = []
var _cycle_label: Label
var _cycle_fill: ColorRect
var _cycle_panel: PanelContainer
var _skip_btn: Button
var _flash_rect: ColorRect

const GOLD := Color(0.90, 0.76, 0.51)
const CREAM := Color(0.96, 0.90, 0.81)
const BG_PANEL := Color(0.07, 0.055, 0.04, 0.72)


func _ready() -> void:
	layer = 10
	_build_hud()
	_build_start_overlay()


func _make_box_style(bg: Color, border: Color, border_w: int = 1, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# Top-left Zone & Physics badge
	var badge := PanelContainer.new()
	badge.position = Vector2(20, 18)
	badge.add_theme_stylebox_override("panel", _make_box_style(BG_PANEL, Color(GOLD.r, GOLD.g, GOLD.b, 0.35)))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(badge)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	badge.add_child(hbox)

	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = GOLD
	hbox.add_child(dot)

	_zone_label = Label.new()
	_zone_label.text = "OVERLOOK RIDGE"
	_zone_label.add_theme_font_size_override("font_size", 12)
	_zone_label.add_theme_color_override("font_color", CREAM)
	hbox.add_child(_zone_label)

	_mode_badge = Label.new()
	_mode_badge.text = " WALK "
	_mode_badge.add_theme_font_size_override("font_size", 10)
	_mode_badge.add_theme_color_override("font_color", Color(0.11, 0.08, 0.04))
	_mode_badge.add_theme_stylebox_override("normal", _make_box_style(GOLD, GOLD, 0, 2))
	hbox.add_child(_mode_badge)

	_ground_badge = Label.new()
	_ground_badge.text = " GROUNDED "
	_ground_badge.add_theme_font_size_override("font_size", 10)
	_ground_badge.add_theme_color_override("font_color", Color(0.08, 0.14, 0.08))
	_ground_badge.add_theme_stylebox_override("normal", _make_box_style(Color(0.62, 0.82, 0.56), Color(0.62, 0.82, 0.56), 0, 2))
	hbox.add_child(_ground_badge)

	_cam_badge = Label.new()
	_cam_badge.text = " 1ST PERSON "
	_cam_badge.add_theme_font_size_override("font_size", 10)
	_cam_badge.add_theme_color_override("font_color", CREAM)
	_cam_badge.add_theme_stylebox_override("normal", _make_box_style(Color(0.24, 0.19, 0.13, 0.85), Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 1, 2))
	hbox.add_child(_cam_badge)

	_hit_label = Label.new()
	_hit_label.text = ""
	_hit_label.add_theme_font_size_override("font_size", 11)
	_hit_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.56))
	hbox.add_child(_hit_label)

	# Top-right Altitude & Music Toggle bar
	var right_bar := HBoxContainer.new()
	right_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_bar.offset_left = -335
	right_bar.offset_top = 18
	right_bar.offset_right = -20
	right_bar.alignment = BoxContainer.ALIGNMENT_END
	right_bar.add_theme_constant_override("separation", 8)
	right_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(right_bar)

	_music_btn = Button.new()
	_music_btn.text = "MUSIC: ON"
	_music_btn.focus_mode = Control.FOCUS_NONE
	_music_btn.add_theme_font_size_override("font_size", 11)
	_music_btn.add_theme_color_override("font_color", GOLD)
	_music_btn.add_theme_stylebox_override("normal", _make_box_style(BG_PANEL, Color(GOLD.r, GOLD.g, GOLD.b, 0.40)))
	_music_btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.24, 0.18, 0.12, 0.88), GOLD))
	_music_btn.pressed.connect(func(): music_toggle_clicked.emit())
	right_bar.add_child(_music_btn)

	var coords_panel := PanelContainer.new()
	coords_panel.add_theme_stylebox_override("panel", _make_box_style(BG_PANEL, Color(GOLD.r, GOLD.g, GOLD.b, 0.28)))
	coords_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_bar.add_child(coords_panel)

	_coords_label = Label.new()
	_coords_label.text = "0m alt · Godot 4 Physics"
	_coords_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coords_label.add_theme_font_size_override("font_size", 11)
	_coords_label.add_theme_color_override("font_color", Color(CREAM.r, CREAM.g, CREAM.b, 0.88))
	coords_panel.add_child(_coords_label)

	# Top-center 5-minute construction cycle bar
	var center_top := CenterContainer.new()
	center_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	center_top.offset_top = 56
	center_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(center_top)

	_cycle_panel = PanelContainer.new()
	_cycle_panel.add_theme_stylebox_override("panel", _make_box_style(BG_PANEL, Color(GOLD.r, GOLD.g, GOLD.b, 0.35)))
	center_top.add_child(_cycle_panel)

	var chbox := HBoxContainer.new()
	chbox.add_theme_constant_override("separation", 10)
	_cycle_panel.add_child(chbox)

	var cvbox := VBoxContainer.new()
	cvbox.add_theme_constant_override("separation", 4)
	chbox.add_child(cvbox)

	_cycle_label = Label.new()
	_cycle_label.text = "CONSTRUCTION · 0% · 00:00 / 05:00"
	_cycle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cycle_label.add_theme_font_size_override("font_size", 10)
	_cycle_label.add_theme_color_override("font_color", GOLD)
	cvbox.add_child(_cycle_label)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(270, 4)
	bar_bg.color = Color(1.0, 1.0, 1.0, 0.14)
	cvbox.add_child(bar_bg)

	_cycle_fill = ColorRect.new()
	_cycle_fill.position = Vector2.ZERO
	_cycle_fill.size = Vector2(0, 4)
	_cycle_fill.color = GOLD
	bar_bg.add_child(_cycle_fill)

	_skip_btn = Button.new()
	_skip_btn.text = "SKIP >>"
	_skip_btn.tooltip_text = "Skip ahead in construction cycle (])"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.add_theme_font_size_override("font_size", 10)
	_skip_btn.add_theme_color_override("font_color", CREAM)
	_skip_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.24, 0.18, 0.12, 0.72), Color(GOLD.r, GOLD.g, GOLD.b, 0.35)))
	_skip_btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.45, 0.32, 0.16, 0.88), GOLD))
	_skip_btn.pressed.connect(func(): skip_cycle_clicked.emit())
	chbox.add_child(_skip_btn)

	# Full-screen lightning flash overlay
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.96, 0.82, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	# Center crosshair
	var ch := ColorRect.new()
	ch.set_anchors_preset(Control.PRESET_CENTER)
	ch.offset_left = -3; ch.offset_top = -3; ch.offset_right = 3; ch.offset_bottom = 3
	ch.color = Color(1.0, 0.94, 0.82, 0.65)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(ch)

	# Bottom bar: waypoints + hint line
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -78
	bottom.offset_bottom = -14
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 6)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bottom)

	var wp_row := HBoxContainer.new()
	wp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wp_row.add_theme_constant_override("separation", 6)
	bottom.add_child(wp_row)

	var labels := ["1 Overlook", "2 Kilns & Yard", "3 Inside Tower", "4 Spiral Ramp", "5 Cloud Summit"]
	for i in range(labels.size()):
		var btn := Button.new()
		btn.text = labels[i]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_color_override("font_color", CREAM)
		btn.add_theme_stylebox_override("normal", _make_box_style(BG_PANEL, Color(GOLD.r, GOLD.g, GOLD.b, 0.28)))
		btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.24, 0.18, 0.12, 0.85), GOLD))
		btn.pressed.connect(func(): waypoint_clicked.emit(i))
		wp_row.add_child(btn)
		_wp_buttons.append(btn)

	var hints := Label.new()
	hints.text = "WASD Walk  ·  Shift Sprint  ·  Space Jump  ·  V 3rd-Person  ·  N Switch Char  ·  M Music  ·  F Fly  ·  G Toss Stone"
	hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hints.add_theme_font_size_override("font_size", 10)
	hints.add_theme_color_override("font_color", Color(CREAM.r, CREAM.g, CREAM.b, 0.65))
	bottom.add_child(hints)


func _build_start_overlay() -> void:
	_start_overlay = ColorRect.new()
	_start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.color = Color(0.05, 0.04, 0.03, 0.62)
	add_child(_start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	var style := _make_box_style(Color(0.09, 0.07, 0.05, 0.90), Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 1, 2)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 30
	style.content_margin_bottom = 30
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var eyebrow := Label.new()
	eyebrow.text = "GODOT 4.8 ENGINE  ·  FULL 3D COLLISION PHYSICS"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 10)
	eyebrow.add_theme_color_override("font_color", GOLD)
	vbox.add_child(eyebrow)

	var title := Label.new()
	title.text = "THE TOWER OF BABEL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Walk the Babylonian construction yards, enter the vaulted atrium, and climb the spiral ramp with full Godot 3D collision physics, rigid-body stone blocks, crates, logs, and NPC collision."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(CREAM.r, CREAM.g, CREAM.b, 0.80))
	vbox.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	var controls := [
		["WASD / Arrows", "Move"], ["Mouse", "Look Around"],
		["Shift", "Sprint"], ["Space", "Jump / Ascend"],
		["F", "Toggle Fly Mode"], ["1–5", "Waypoints"],
		["V", "1st / 3rd Person"], ["N", "Switch Character"],
		["G / Right-Click", "Toss Stone Block"], ["R", "Reset Physics Props"],
		["M", "Music On / Off"], ["H", "Toggle HUD"],
	]
	for pair in controls:
		var lbl := Label.new()
		lbl.text = "%s — %s" % [pair[0], pair[1]]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(GOLD.r, GOLD.g, GOLD.b, 0.95))
		grid.add_child(lbl)
	vbox.add_child(grid)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var enter := Button.new()
	enter.text = "CLICK TO EXPLORE"
	enter.custom_minimum_size = Vector2(210, 44)
	enter.add_theme_font_size_override("font_size", 12)
	enter.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
	enter.add_theme_stylebox_override("normal", _make_box_style(Color(0.55, 0.39, 0.18, 0.65), GOLD, 1, 2))
	enter.add_theme_stylebox_override("hover", _make_box_style(Color(0.72, 0.52, 0.24, 0.82), Color(0.98, 0.87, 0.66), 1, 2))
	enter.pressed.connect(func():
		_start_overlay.visible = false
		enter_pressed.emit()
	)
	btn_row.add_child(enter)

	_start_music_btn = Button.new()
	_start_music_btn.text = "MUSIC: ON"
	_start_music_btn.custom_minimum_size = Vector2(140, 44)
	_start_music_btn.add_theme_font_size_override("font_size", 11)
	_start_music_btn.add_theme_color_override("font_color", GOLD)
	_start_music_btn.add_theme_stylebox_override("normal", _make_box_style(BG_PANEL, Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 1, 2))
	_start_music_btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.24, 0.18, 0.12, 0.88), GOLD, 1, 2))
	_start_music_btn.pressed.connect(func(): music_toggle_clicked.emit())
	btn_row.add_child(_start_music_btn)


func set_hud_visible(vis: bool) -> void:
	_hud_root.visible = vis


func set_active_waypoint(idx: int) -> void:
	for i in range(_wp_buttons.size()):
		var btn := _wp_buttons[i]
		if i == idx:
			btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.51, 0.36, 0.16, 0.62), GOLD))
		else:
			btn.add_theme_stylebox_override("normal", _make_box_style(BG_PANEL, Color(GOLD.r, GOLD.g, GOLD.b, 0.28)))


func update_music_state(enabled: bool) -> void:
	var txt := "MUSIC: ON" if enabled else "MUSIC: OFF"
	var col := GOLD if enabled else Color(CREAM.r, CREAM.g, CREAM.b, 0.50)
	if _music_btn != null:
		_music_btn.text = txt
		_music_btn.add_theme_color_override("font_color", col)
	if _start_music_btn != null:
		_start_music_btn.text = txt
		_start_music_btn.add_theme_color_override("font_color", col)


func update_cycle(phase: String, progress: float, time_sec: float, duration_sec: float) -> void:
	if _cycle_label == null or _cycle_fill == null:
		return
	var pct := int(roundf(progress * 100.0))
	var mm := int(floorf(time_sec / 60.0))
	var ss := int(floorf(fmod(time_sec, 60.0)))
	var dmm := int(floorf(duration_sec / 60.0))
	if phase == "SMITING":
		_cycle_label.text = "DIVINE WRATH · THE TOWER FALLS"
		_cycle_label.add_theme_color_override("font_color", Color(1.0, 0.46, 0.28))
		_cycle_fill.color = Color(1.0, 0.36, 0.20)
		_cycle_fill.size = Vector2(270.0, 4.0)
		if _skip_btn != null:
			_skip_btn.visible = false
	elif phase == "COMPLETE":
		_cycle_label.text = "TOWER COMPLETE · ASCEND THE STAIR TO HEAVEN"
		_cycle_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
		_cycle_fill.color = Color(1.0, 0.92, 0.52)
		_cycle_fill.size = Vector2(270.0, 4.0)
		if _skip_btn != null:
			_skip_btn.visible = false
	else:
		_cycle_label.text = "CONSTRUCTION · %d%% · %02d:%02d / %02d:00" % [pct, mm, ss, dmm]
		_cycle_label.add_theme_color_override("font_color", GOLD)
		_cycle_fill.color = GOLD
		_cycle_fill.size = Vector2(270.0 * clampf(progress, 0.0, 1.0), 4.0)
		if _skip_btn != null:
			_skip_btn.visible = true


func set_screen_flash(alpha: float) -> void:
	if _flash_rect != null:
		_flash_rect.color = Color(1.0, 0.96, 0.82, clampf(alpha, 0.0, 1.0))


func update_character(archetype_label: String, is_third_person: bool) -> void:
	if _cam_badge == null:
		return
	if is_third_person:
		_cam_badge.text = " 3RD PERSON · %s " % archetype_label.to_upper()
	else:
		_cam_badge.text = " 1ST PERSON "


func update_status(zone_name: String, fly_mode: bool, altitude: int, is_grounded: bool, last_collider: String) -> void:
	_zone_label.text = zone_name.to_upper()
	_coords_label.text = "%dm alt · Godot 4 Physics" % altitude
	if fly_mode:
		_mode_badge.text = " FLY "
		_mode_badge.add_theme_stylebox_override("normal", _make_box_style(Color(0.49, 0.78, 0.91), Color(0.49, 0.78, 0.91), 0, 2))
		_ground_badge.visible = false
	else:
		_mode_badge.text = " WALK "
		_mode_badge.add_theme_stylebox_override("normal", _make_box_style(GOLD, GOLD, 0, 2))
		_ground_badge.visible = true
		if is_grounded:
			_ground_badge.text = " GROUNDED "
			_ground_badge.add_theme_stylebox_override("normal", _make_box_style(Color(0.62, 0.82, 0.56), Color(0.62, 0.82, 0.56), 0, 2))
		else:
			_ground_badge.text = " AIR "
			_ground_badge.add_theme_stylebox_override("normal", _make_box_style(Color(0.92, 0.68, 0.42), Color(0.92, 0.68, 0.42), 0, 2))
	_hit_label.text = ("Hit: %s" % last_collider) if not last_collider.is_empty() else ""
