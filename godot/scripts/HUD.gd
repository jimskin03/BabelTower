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
var _interact_prompt: PanelContainer
var _interact_label: Label
var _dialogue_panel: PanelContainer
var _dialogue_speaker: Label
var _dialogue_role: Label
var _dialogue_counter: Label
var _dialogue_text: Label
var _dialogue_footer: Label
var _dialogue_divider: ColorRect

# Cohesive Babylonian palette: Ishtar lapis-obsidian, temple gold, warm ivory, desert bronze
const GOLD := Color(0.92, 0.76, 0.42)
const GOLD_SOFT := Color(0.84, 0.68, 0.36, 0.48)
const GOLD_BRIGHT := Color(1.0, 0.89, 0.58)
const IVORY := Color(0.98, 0.93, 0.84)
const IVORY_DIM := Color(0.92, 0.86, 0.74, 0.76)
const LAPIS_BG := Color(0.075, 0.085, 0.125, 0.80)
const LAPIS_DEEP := Color(0.055, 0.062, 0.095, 0.88)
const BRONZE := Color(0.58, 0.39, 0.18, 0.86)
const TURQUOISE := Color(0.32, 0.68, 0.80)
const TERRACOTTA := Color(0.76, 0.46, 0.24)
const BAR_WIDTH := 220.0


func _ready() -> void:
	layer = 10
	_build_hud()
	_build_start_overlay()


func _make_plaque_style(
	bg: Color,
	border: Color,
	radius: int = 5,
	pad_h: int = 12,
	pad_v: int = 7,
	top_accent: int = 2,
	shadow: bool = true
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_width_top = top_accent
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if shadow:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
		sb.shadow_size = 7
		sb.shadow_offset = Vector2(0, 2)
	return sb


func _make_chip_style(bg: Color, border: Color, radius: int = 3) -> StyleBoxFlat:
	return _make_plaque_style(bg, border, radius, 8, 3, 1, false)


func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# === UNIFIED TOP BAR (left / center / right aligned on one clean baseline, ZERO overlap) ===
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_left", 18)
	top_margin.add_theme_constant_override("margin_right", 18)
	top_margin.add_theme_constant_override("margin_top", 14)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(top_margin)

	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 12)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_row)

	# --- Left Plaque: Zone + Mode + Ground + Camera ---
	var left_wrap := HBoxContainer.new()
	left_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(left_wrap)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _make_plaque_style(LAPIS_BG, GOLD_SOFT, 5, 13, 7, 2, true))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_wrap.add_child(badge)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	badge.add_child(hbox)

	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = GOLD
	dot.rotation = PI * 0.25
	dot.pivot_offset = Vector2(3.5, 3.5)
	hbox.add_child(dot)

	_zone_label = Label.new()
	_zone_label.text = "OVERLOOK RIDGE"
	_zone_label.add_theme_font_size_override("font_size", 12)
	_zone_label.add_theme_color_override("font_color", IVORY)
	hbox.add_child(_zone_label)

	_mode_badge = Label.new()
	_mode_badge.text = "WALK"
	_mode_badge.add_theme_font_size_override("font_size", 10)
	_mode_badge.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
	_mode_badge.add_theme_stylebox_override("normal", _make_chip_style(GOLD, GOLD_BRIGHT, 3))
	hbox.add_child(_mode_badge)

	_ground_badge = Label.new()
	_ground_badge.text = "GROUNDED"
	_ground_badge.add_theme_font_size_override("font_size", 10)
	_ground_badge.add_theme_color_override("font_color", IVORY)
	_ground_badge.add_theme_stylebox_override("normal", _make_chip_style(Color(0.24, 0.34, 0.26, 0.90), Color(0.60, 0.78, 0.56, 0.65), 3))
	hbox.add_child(_ground_badge)

	_cam_badge = Label.new()
	_cam_badge.text = "1ST PERSON"
	_cam_badge.add_theme_font_size_override("font_size", 10)
	_cam_badge.add_theme_color_override("font_color", GOLD)
	_cam_badge.add_theme_stylebox_override("normal", _make_chip_style(Color(0.12, 0.14, 0.20, 0.92), GOLD_SOFT, 3))
	hbox.add_child(_cam_badge)

	_hit_label = Label.new()
	_hit_label.text = ""
	_hit_label.add_theme_font_size_override("font_size", 10)
	_hit_label.add_theme_color_override("font_color", GOLD_BRIGHT)
	hbox.add_child(_hit_label)

	# --- Center Plaque: 5-Minute Construction Cycle Tablet ---
	var center_wrap := CenterContainer.new()
	center_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(center_wrap)

	_cycle_panel = PanelContainer.new()
	_cycle_panel.add_theme_stylebox_override("panel", _make_plaque_style(LAPIS_BG, GOLD_SOFT, 5, 14, 6, 2, true))
	center_wrap.add_child(_cycle_panel)

	var chbox := HBoxContainer.new()
	chbox.add_theme_constant_override("separation", 10)
	chbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_cycle_panel.add_child(chbox)

	var cvbox := VBoxContainer.new()
	cvbox.add_theme_constant_override("separation", 4)
	cvbox.alignment = BoxContainer.ALIGNMENT_CENTER
	chbox.add_child(cvbox)

	_cycle_label = Label.new()
	_cycle_label.text = "CONSTRUCTION · 0% · 00:00 / 05:00"
	_cycle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cycle_label.add_theme_font_size_override("font_size", 10)
	_cycle_label.add_theme_color_override("font_color", GOLD_BRIGHT)
	cvbox.add_child(_cycle_label)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(BAR_WIDTH, 5)
	bar_bg.color = Color(1.0, 0.96, 0.84, 0.14)
	cvbox.add_child(bar_bg)

	_cycle_fill = ColorRect.new()
	_cycle_fill.position = Vector2.ZERO
	_cycle_fill.size = Vector2(0, 5)
	_cycle_fill.color = GOLD
	bar_bg.add_child(_cycle_fill)

	_skip_btn = Button.new()
	_skip_btn.text = "SKIP >>"
	_skip_btn.tooltip_text = "Skip ahead in construction cycle (])"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.add_theme_font_size_override("font_size", 10)
	_skip_btn.add_theme_color_override("font_color", IVORY)
	_skip_btn.add_theme_color_override("font_hover_color", Color(0.10, 0.07, 0.03))
	_skip_btn.add_theme_stylebox_override("normal", _make_chip_style(Color(0.15, 0.16, 0.22, 0.90), GOLD_SOFT, 3))
	_skip_btn.add_theme_stylebox_override("hover", _make_chip_style(GOLD, GOLD_BRIGHT, 3))
	_skip_btn.pressed.connect(func(): skip_cycle_clicked.emit())
	chbox.add_child(_skip_btn)

	# --- Right Plaque: Music Toggle + Altitude ---
	var right_wrap := HBoxContainer.new()
	right_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_wrap.alignment = BoxContainer.ALIGNMENT_END
	right_wrap.add_theme_constant_override("separation", 8)
	right_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(right_wrap)

	_music_btn = Button.new()
	_music_btn.text = "MUSIC: ON"
	_music_btn.focus_mode = Control.FOCUS_NONE
	_music_btn.add_theme_font_size_override("font_size", 10)
	_music_btn.add_theme_color_override("font_color", GOLD_BRIGHT)
	_music_btn.add_theme_color_override("font_hover_color", Color(0.10, 0.07, 0.03))
	_music_btn.add_theme_stylebox_override("normal", _make_plaque_style(LAPIS_BG, GOLD_SOFT, 5, 12, 7, 2, true))
	_music_btn.add_theme_stylebox_override("hover", _make_plaque_style(GOLD, GOLD_BRIGHT, 5, 12, 7, 2, true))
	_music_btn.pressed.connect(func(): music_toggle_clicked.emit())
	right_wrap.add_child(_music_btn)

	var coords_panel := PanelContainer.new()
	coords_panel.add_theme_stylebox_override("panel", _make_plaque_style(LAPIS_BG, GOLD_SOFT, 5, 12, 7, 2, true))
	coords_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_wrap.add_child(coords_panel)

	_coords_label = Label.new()
	_coords_label.text = "0m ALT"
	_coords_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coords_label.add_theme_font_size_override("font_size", 11)
	_coords_label.add_theme_color_override("font_color", IVORY)
	coords_panel.add_child(_coords_label)

	# === SUBTLE CENTER RETICLE ===
	var ch := ColorRect.new()
	ch.set_anchors_preset(Control.PRESET_CENTER)
	ch.offset_left = -2.5; ch.offset_top = -2.5; ch.offset_right = 2.5; ch.offset_bottom = 2.5
	ch.color = Color(1.0, 0.94, 0.78, 0.62)
	ch.rotation = PI * 0.25
	ch.pivot_offset = Vector2(2.5, 2.5)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(ch)

	# === INTERACTION PROMPT PILL (centered slightly below reticle) ===
	var prompt_wrap := CenterContainer.new()
	prompt_wrap.set_anchors_preset(Control.PRESET_CENTER)
	prompt_wrap.offset_left = -220
	prompt_wrap.offset_right = 220
	prompt_wrap.offset_top = 24
	prompt_wrap.offset_bottom = 64
	prompt_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(prompt_wrap)

	_interact_prompt = PanelContainer.new()
	_interact_prompt.add_theme_stylebox_override("panel", _make_plaque_style(LAPIS_DEEP, GOLD_SOFT, 14, 14, 5, 2, true))
	_interact_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_prompt.visible = false
	prompt_wrap.add_child(_interact_prompt)

	var phbox := HBoxContainer.new()
	phbox.add_theme_constant_override("separation", 8)
	phbox.alignment = BoxContainer.ALIGNMENT_CENTER
	phbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_prompt.add_child(phbox)

	var key_chip := Label.new()
	key_chip.text = "E"
	key_chip.add_theme_font_size_override("font_size", 11)
	key_chip.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
	key_chip.add_theme_stylebox_override("normal", _make_chip_style(GOLD, GOLD_BRIGHT, 3))
	phbox.add_child(key_chip)

	_interact_label = Label.new()
	_interact_label.text = "Speak"
	_interact_label.add_theme_font_size_override("font_size", 12)
	_interact_label.add_theme_color_override("font_color", IVORY)
	phbox.add_child(_interact_label)

	# === BABYLONIAN DIALOGUE TABLET (cleanly above bottom waypoint dock, ZERO overlap) ===
	var dlg_anchor := Control.new()
	dlg_anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dlg_anchor.offset_top = -258
	dlg_anchor.offset_bottom = -96
	dlg_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(dlg_anchor)

	var dlg_center := CenterContainer.new()
	dlg_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dlg_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_anchor.add_child(dlg_center)

	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.custom_minimum_size = Vector2(620, 0)
	_dialogue_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_dialogue_panel.add_theme_stylebox_override("panel", _make_plaque_style(LAPIS_DEEP, Color(GOLD.r, GOLD.g, GOLD.b, 0.65), 7, 22, 14, 3, true))
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.visible = false
	dlg_center.add_child(_dialogue_panel)

	var dvbox := VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 8)
	dvbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.add_child(dvbox)

	var dhdr := HBoxContainer.new()
	dhdr.add_theme_constant_override("separation", 10)
	dhdr.alignment = BoxContainer.ALIGNMENT_BEGIN
	dhdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dvbox.add_child(dhdr)

	var ddot := ColorRect.new()
	ddot.custom_minimum_size = Vector2(8, 8)
	ddot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ddot.color = GOLD
	ddot.rotation = PI * 0.25
	ddot.pivot_offset = Vector2(4.0, 4.0)
	dhdr.add_child(ddot)

	_dialogue_speaker = Label.new()
	_dialogue_speaker.text = "MERCHANT"
	_dialogue_speaker.add_theme_font_size_override("font_size", 14)
	_dialogue_speaker.add_theme_color_override("font_color", GOLD_BRIGHT)
	dhdr.add_child(_dialogue_speaker)

	_dialogue_role = Label.new()
	_dialogue_role.text = "·  BAZAAR"
	_dialogue_role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_role.add_theme_font_size_override("font_size", 11)
	_dialogue_role.add_theme_color_override("font_color", GOLD)
	dhdr.add_child(_dialogue_role)

	_dialogue_counter = Label.new()
	_dialogue_counter.text = "1 / 3"
	_dialogue_counter.add_theme_font_size_override("font_size", 10)
	_dialogue_counter.add_theme_color_override("font_color", IVORY_DIM)
	dhdr.add_child(_dialogue_counter)

	_dialogue_divider = ColorRect.new()
	_dialogue_divider.custom_minimum_size = Vector2(0, 1)
	_dialogue_divider.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.35)
	dvbox.add_child(_dialogue_divider)

	_dialogue_text = Label.new()
	_dialogue_text.text = ""
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.custom_minimum_size = Vector2(576, 38)
	_dialogue_text.add_theme_font_size_override("font_size", 14)
	_dialogue_text.add_theme_color_override("font_color", IVORY)
	dvbox.add_child(_dialogue_text)

	_dialogue_footer = Label.new()
	_dialogue_footer.text = "[E] Continue  ·  [Esc] Close"
	_dialogue_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dialogue_footer.add_theme_font_size_override("font_size", 10)
	_dialogue_footer.add_theme_color_override("font_color", IVORY_DIM)
	dvbox.add_child(_dialogue_footer)

	# === BOTTOM WAYPOINT DOCK + LEGIBLE HINT PILL ===
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -84
	bottom.offset_bottom = -12
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 6)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bottom)

	var dock_center := CenterContainer.new()
	dock_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(dock_center)

	var dock_panel := PanelContainer.new()
	dock_panel.add_theme_stylebox_override("panel", _make_plaque_style(LAPIS_BG, GOLD_SOFT, 6, 8, 6, 2, true))
	dock_center.add_child(dock_panel)

	var wp_row := HBoxContainer.new()
	wp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wp_row.add_theme_constant_override("separation", 5)
	dock_panel.add_child(wp_row)

	var labels := ["1 Overlook", "2 Kilns & Yard", "3 Inside Tower", "4 Spiral Ramp", "5 Cloud Summit"]
	for i in range(labels.size()):
		var btn := Button.new()
		btn.text = labels[i]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_color_override("font_color", IVORY)
		btn.add_theme_color_override("font_hover_color", Color(0.10, 0.07, 0.03))
		btn.add_theme_stylebox_override("normal", _make_chip_style(Color(0.13, 0.14, 0.20, 0.72), Color(GOLD.r, GOLD.g, GOLD.b, 0.22), 4))
		btn.add_theme_stylebox_override("hover", _make_chip_style(GOLD, GOLD_BRIGHT, 4))
		btn.pressed.connect(func(): waypoint_clicked.emit(i))
		wp_row.add_child(btn)
		_wp_buttons.append(btn)

	var hint_center := CenterContainer.new()
	hint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(hint_center)

	var hint_panel := PanelContainer.new()
	hint_panel.add_theme_stylebox_override("panel", _make_plaque_style(Color(0.06, 0.07, 0.10, 0.62), Color(GOLD.r, GOLD.g, GOLD.b, 0.18), 10, 14, 3, 1, false))
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_center.add_child(hint_panel)

	var hints := Label.new()
	hints.text = "WASD Move  ·  Shift Sprint  ·  Space Jump  ·  E Talk  ·  V Camera  ·  N Character  ·  M Music  ·  F Fly  ·  G Stone"
	hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hints.add_theme_font_size_override("font_size", 10)
	hints.add_theme_color_override("font_color", IVORY_DIM)
	hint_panel.add_child(hints)

	# Full-screen lightning flash overlay
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.96, 0.82, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)


func _build_start_overlay() -> void:
	_start_overlay = ColorRect.new()
	_start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.color = Color(0.04, 0.045, 0.07, 0.62)
	add_child(_start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", _make_plaque_style(LAPIS_DEEP, Color(GOLD.r, GOLD.g, GOLD.b, 0.58), 8, 38, 30, 3, true))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var eyebrow := Label.new()
	eyebrow.text = "MESOPOTAMIA  ·  GODOT 4.8 PHYSICS EDITION"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 10)
	eyebrow.add_theme_color_override("font_color", GOLD)
	vbox.add_child(eyebrow)

	var title := Label.new()
	title.text = "THE TOWER OF BABEL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", IVORY)
	vbox.add_child(title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(180, 2)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	divider.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
	vbox.add_child(divider)

	var sub := Label.new()
	sub.text = "Explore the Babylonian kilns and grand atrium as workers raise the tower in a perpetual 5-minute cycle toward the Kingdom of Heaven. Ascend the Golden Stairway — dare to step through the Gate of Heaven."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", IVORY_DIM)
	vbox.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var controls := [
		["WASD / Arrows", "Move"], ["Mouse", "Look Around"],
		["Shift", "Sprint"], ["Space", "Jump / Ascend"],
		["E", "Talk / Continue"], ["F", "Toggle Fly Mode"],
		["1–5", "Waypoints"], ["V", "1st / 3rd Person"],
		["N", "Switch Character"], ["G / Right-Click", "Toss Stone Block"],
		["R", "Reset Props"], ["M", "Music On / Off"],
		["H", "Toggle HUD"],
	]
	for pair in controls:
		var lbl := Label.new()
		lbl.text = "%s  —  %s" % [pair[0], pair[1]]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
		grid.add_child(lbl)
	vbox.add_child(grid)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var enter := Button.new()
	enter.text = "ENTER BABYLON"
	enter.custom_minimum_size = Vector2(210, 44)
	enter.add_theme_font_size_override("font_size", 12)
	enter.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
	enter.add_theme_stylebox_override("normal", _make_plaque_style(GOLD, GOLD_BRIGHT, 5, 20, 10, 2, true))
	enter.add_theme_stylebox_override("hover", _make_plaque_style(GOLD_BRIGHT, IVORY, 5, 20, 10, 2, true))
	enter.pressed.connect(func():
		_start_overlay.visible = false
		enter_pressed.emit()
	)
	btn_row.add_child(enter)

	_start_music_btn = Button.new()
	_start_music_btn.text = "MUSIC: ON"
	_start_music_btn.custom_minimum_size = Vector2(140, 44)
	_start_music_btn.add_theme_font_size_override("font_size", 11)
	_start_music_btn.add_theme_color_override("font_color", GOLD_BRIGHT)
	_start_music_btn.add_theme_color_override("font_hover_color", Color(0.10, 0.07, 0.03))
	_start_music_btn.add_theme_stylebox_override("normal", _make_plaque_style(LAPIS_BG, GOLD_SOFT, 5, 16, 10, 2, false))
	_start_music_btn.add_theme_stylebox_override("hover", _make_plaque_style(GOLD, GOLD_BRIGHT, 5, 16, 10, 2, false))
	_start_music_btn.pressed.connect(func(): music_toggle_clicked.emit())
	btn_row.add_child(_start_music_btn)


func set_hud_visible(vis: bool) -> void:
	_hud_root.visible = vis


func set_active_waypoint(idx: int) -> void:
	for i in range(_wp_buttons.size()):
		var btn := _wp_buttons[i]
		if i == idx:
			btn.add_theme_stylebox_override("normal", _make_chip_style(GOLD, GOLD_BRIGHT, 4))
			btn.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
		else:
			btn.add_theme_stylebox_override("normal", _make_chip_style(Color(0.13, 0.14, 0.20, 0.72), Color(GOLD.r, GOLD.g, GOLD.b, 0.22), 4))
			btn.add_theme_color_override("font_color", IVORY)


func update_music_state(enabled: bool) -> void:
	var txt := "MUSIC: ON" if enabled else "MUSIC: OFF"
	var col := GOLD_BRIGHT if enabled else Color(IVORY.r, IVORY.g, IVORY.b, 0.50)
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
		_cycle_label.add_theme_color_override("font_color", Color(1.0, 0.50, 0.30))
		_cycle_fill.color = Color(1.0, 0.38, 0.22)
		_cycle_fill.size = Vector2(BAR_WIDTH, 5.0)
		if _skip_btn != null:
			_skip_btn.visible = false
	elif phase == "COMPLETE":
		_cycle_label.text = "TOWER COMPLETE · ASCEND THE STAIR"
		_cycle_label.add_theme_color_override("font_color", GOLD_BRIGHT)
		_cycle_fill.color = GOLD_BRIGHT
		_cycle_fill.size = Vector2(BAR_WIDTH, 5.0)
		if _skip_btn != null:
			_skip_btn.visible = false
	else:
		_cycle_label.text = "CONSTRUCTION · %d%% · %02d:%02d / %02d:00" % [pct, mm, ss, dmm]
		_cycle_label.add_theme_color_override("font_color", GOLD_BRIGHT)
		_cycle_fill.color = GOLD
		_cycle_fill.size = Vector2(BAR_WIDTH * clampf(progress, 0.0, 1.0), 5.0)
		if _skip_btn != null:
			_skip_btn.visible = true


func set_screen_flash(alpha: float) -> void:
	if _flash_rect != null:
		_flash_rect.color = Color(1.0, 0.96, 0.82, clampf(alpha, 0.0, 1.0))


func show_interact_prompt(npc_name: String, role: String) -> void:
	if _interact_prompt == null or _interact_label == null:
		return
	var target_str := role if (not role.is_empty() and npc_name != role) else npc_name
	_interact_label.text = "Speak with %s" % target_str
	_interact_prompt.visible = true


func hide_interact_prompt() -> void:
	if _interact_prompt != null:
		_interact_prompt.visible = false


func show_dialogue(speaker: String, role: String, text: String, line_idx: int, total_lines: int, phase: String = "BUILDING") -> void:
	if _dialogue_panel == null:
		return
	_dialogue_speaker.text = speaker.to_upper()
	_dialogue_role.text = ("·  %s" % role.to_upper()) if (not role.is_empty() and role.to_upper() != speaker.to_upper()) else ""
	_dialogue_counter.text = "%d / %d" % [line_idx + 1, max(1, total_lines)]
	_dialogue_text.text = text
	var is_last := line_idx >= total_lines - 1
	_dialogue_footer.text = "[E] Close  ·  [Esc] Close" if is_last else "[E] Continue  ·  [Esc] Close"

	if phase == "SMITING":
		var wrath := Color(1.0, 0.44, 0.24)
		_dialogue_panel.add_theme_stylebox_override("panel", _make_plaque_style(Color(0.11, 0.055, 0.055, 0.92), wrath, 7, 22, 14, 3, true))
		_dialogue_speaker.add_theme_color_override("font_color", Color(1.0, 0.62, 0.36))
		_dialogue_divider.color = Color(1.0, 0.42, 0.22, 0.45)
	elif phase == "COMPLETE":
		_dialogue_panel.add_theme_stylebox_override("panel", _make_plaque_style(LAPIS_DEEP, GOLD_BRIGHT, 7, 22, 14, 3, true))
		_dialogue_speaker.add_theme_color_override("font_color", GOLD_BRIGHT)
		_dialogue_divider.color = Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, 0.50)
	else:
		_dialogue_panel.add_theme_stylebox_override("panel", _make_plaque_style(LAPIS_DEEP, Color(GOLD.r, GOLD.g, GOLD.b, 0.65), 7, 22, 14, 3, true))
		_dialogue_speaker.add_theme_color_override("font_color", GOLD_BRIGHT)
		_dialogue_divider.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.35)

	_dialogue_panel.visible = true


func hide_dialogue() -> void:
	if _dialogue_panel != null:
		_dialogue_panel.visible = false


func update_character(archetype_label: String, is_third_person: bool) -> void:
	if _cam_badge == null:
		return
	if is_third_person:
		_cam_badge.text = "3RD PERSON · %s" % archetype_label.to_upper()
	else:
		_cam_badge.text = "1ST PERSON"


func update_status(zone_name: String, fly_mode: bool, altitude: int, is_grounded: bool, last_collider: String) -> void:
	_zone_label.text = zone_name.to_upper()
	_coords_label.text = "%dm ALT" % altitude
	if fly_mode:
		_mode_badge.text = "FLY"
		_mode_badge.add_theme_color_override("font_color", Color(0.06, 0.10, 0.14))
		_mode_badge.add_theme_stylebox_override("normal", _make_chip_style(TURQUOISE, Color(0.68, 0.90, 0.98), 3))
		_ground_badge.visible = false
	else:
		_mode_badge.text = "WALK"
		_mode_badge.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
		_mode_badge.add_theme_stylebox_override("normal", _make_chip_style(GOLD, GOLD_BRIGHT, 3))
		_ground_badge.visible = true
		if is_grounded:
			_ground_badge.text = "GROUNDED"
			_ground_badge.add_theme_color_override("font_color", IVORY)
			_ground_badge.add_theme_stylebox_override("normal", _make_chip_style(Color(0.24, 0.34, 0.26, 0.90), Color(0.60, 0.78, 0.56, 0.65), 3))
		else:
			_ground_badge.text = "AIR"
			_ground_badge.add_theme_color_override("font_color", IVORY)
			_ground_badge.add_theme_stylebox_override("normal", _make_chip_style(TERRACOTTA, GOLD_BRIGHT, 3))
	_hit_label.text = ("· %s" % last_collider) if not last_collider.is_empty() else ""
