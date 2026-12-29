extends Node

var font_ui: Font
var font_ui_bold: Font
var font_title: Font
var font_body_serif: Font
var horror_theme: Theme

# EXACT SPECIFIED PALETTE
const COL_DEEP_NAVY := Color("#071426")
const COL_MIDNIGHT := Color("#0B1D33")
const COL_COLD_OCEAN := Color("#123B5A")
const COL_CYAN_MUTED := Color("#4C9CB5")
const COL_WET_STEEL := Color("#53616B")
const COL_SHADOW_BLACK := Color("#030508")
const COL_FOG_BLUE := Color("#718692")
const COL_RUST_BROWN := Color("#6B3E2E")
const COL_DANGER_RED := Color("#C83232")
const COL_WARN_ORANGE := Color("#E87832")
const COL_WARM_WHITE := Color("#FFF1C7")
const COL_CREATURE_EYE := Color("#D91F3D")
const COL_PUZZLE_CYAN := Color("#36D7D4")
const COL_SAFE_ROOM := Color("#7ED6C4")
const COL_ENDING_LIGHT := Color("#D9F3FF")

# Aliases for UI readability
const COL_BG_DARK := Color(0.027, 0.078, 0.149, 0.90)     # #071426 @ 90%
const COL_BG_CARD := Color(0.043, 0.114, 0.200, 0.92)     # #0B1D33 @ 92%
const COL_TEXT_MAIN := Color("#D9F3FF")
const COL_TEXT_MUTED := Color("#718692")


func _ready() -> void:
	_load_fonts()
	horror_theme = _build_theme()


func _load_fonts() -> void:
	var cairo_path := "res://assets/fonts/Cairo-Variable.ttf"
	var amiri_reg := "res://assets/fonts/Amiri-Regular.ttf"
	var amiri_bold := "res://assets/fonts/Amiri-Bold.ttf"

	var base_cairo: FontFile = load(cairo_path) if ResourceLoader.exists(cairo_path) else null
	var base_amiri: FontFile = load(amiri_reg) if ResourceLoader.exists(amiri_reg) else null
	var base_amiri_b: FontFile = load(amiri_bold) if ResourceLoader.exists(amiri_bold) else null

	if base_cairo:
		var fv_reg := FontVariation.new()
		fv_reg.base_font = base_cairo
		fv_reg.variation_opentype = { 2003265652: 550 }
		font_ui = fv_reg

		var fv_bold := FontVariation.new()
		fv_bold.base_font = base_cairo
		fv_bold.variation_opentype = { 2003265652: 800 }
		font_ui_bold = fv_bold
	else:
		font_ui = base_amiri
		font_ui_bold = base_amiri_b

	font_body_serif = base_amiri if base_amiri else font_ui
	font_title = base_amiri_b if base_amiri_b else font_ui_bold


func make_panel_style(bg: Color = COL_BG_DARK, border: Color = COL_CYAN_MUTED, radius: int = 12, border_w: int = 2, pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0.012, 0.020, 0.032, 0.60)
	sb.shadow_size = 12
	return sb


func make_button_style(bg: Color, border: Color, radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


func _build_theme() -> Theme:
	var t := Theme.new()
	if font_ui:
		t.default_font = font_ui
		t.default_font_size = 20

	t.set_color("font_color", "Label", COL_TEXT_MAIN)
	t.set_color("font_color", "Button", COL_ENDING_LIGHT)
	t.set_color("font_hover_color", "Button", COL_PUZZLE_CYAN)
	t.set_color("font_pressed_color", "Button", COL_WARM_WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.35, 0.43, 0.49, 0.60))

	t.set_stylebox("panel", "PanelContainer", make_panel_style())
	t.set_stylebox("panel", "Panel", make_panel_style())

	var btn_normal := make_button_style(Color(0.043, 0.114, 0.200, 0.88), Color(0.298, 0.612, 0.710, 0.65), 10)
	var btn_hover := make_button_style(Color(0.071, 0.231, 0.353, 0.96), COL_PUZZLE_CYAN, 10)
	var btn_pressed := make_button_style(Color(0.11, 0.32, 0.46, 0.98), COL_ENDING_LIGHT, 10)
	var btn_disabled := make_button_style(Color(0.027, 0.06, 0.11, 0.55), Color(0.22, 0.30, 0.36, 0.35), 10)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("focus", "Button", btn_hover)
	t.set_stylebox("disabled", "Button", btn_disabled)

	# Sliders in Cold Ocean & Puzzle Cyan
	var slider_bg := StyleBoxFlat.new()
	slider_bg.bg_color = Color(0.043, 0.114, 0.200, 0.96)
	slider_bg.set_corner_radius_all(5)
	slider_bg.content_margin_top = 6
	slider_bg.content_margin_bottom = 6
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = COL_PUZZLE_CYAN
	slider_fill.set_corner_radius_all(5)
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	# Progress bars (crisp flush edges in RTL with zero corner-cap overhang)
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.020, 0.055, 0.105, 0.92)
	pb_bg.border_color = Color(0.24, 0.48, 0.58, 0.65)
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(4)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = COL_PUZZLE_CYAN
	pb_fill.set_corner_radius_all(3)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	return t


func _exit_tree() -> void:
	horror_theme = null
	font_ui = null
	font_ui_bold = null
	font_title = null
	font_body_serif = null


func apply_rtl(root: Control) -> void:
	if not root:
		return
	root.theme = horror_theme
	if not (root is CenterContainer):
		root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	if root is Label:
		root.text_direction = Control.TEXT_DIRECTION_RTL
	elif root is RichTextLabel:
		root.text_direction = Control.TEXT_DIRECTION_RTL
	elif root is Button:
		root.text_direction = Control.TEXT_DIRECTION_RTL
	for child in root.get_children():
		if child is Control:
			apply_rtl(child)


func make_fullscreen_root(ctrl: Control) -> void:
	ctrl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctrl.anchor_left = 0.0
	ctrl.anchor_top = 0.0
	ctrl.anchor_right = 1.0
	ctrl.anchor_bottom = 1.0
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0


func style_title_label(lbl: Label, size: int = 44, col: Color = COL_ENDING_LIGHT) -> void:
	if font_title:
		lbl.add_theme_font_override("font", font_title)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.012, 0.020, 0.032, 0.92))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 3)
	lbl.text_direction = Control.TEXT_DIRECTION_RTL
