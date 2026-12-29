extends Node

var font_ui: Font
var font_ui_bold: Font
var font_title: Font
var font_body_serif: Font
var horror_theme: Theme

const COL_BG_DARK := Color(0.035, 0.06, 0.082, 0.90)
const COL_BG_CARD := Color(0.055, 0.095, 0.125, 0.92)
const COL_BORDER_GOLD := Color(0.76, 0.63, 0.40, 0.72)
const COL_BORDER_SUBTLE := Color(0.32, 0.47, 0.55, 0.52)
const COL_TEXT_MAIN := Color(0.91, 0.94, 0.95, 1.0)
const COL_TEXT_MUTED := Color(0.67, 0.76, 0.80, 1.0)
const COL_ACCENT_GOLD := Color(0.89, 0.74, 0.46, 1.0)
const COL_ACCENT_TEAL := Color(0.36, 0.78, 0.82, 1.0)
const COL_DANGER := Color(0.86, 0.24, 0.24, 1.0)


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
		fv_reg.variation_opentype = { 2003265652: 500 }  # 'wght' = 500
		font_ui = fv_reg

		var fv_bold := FontVariation.new()
		fv_bold.base_font = base_cairo
		fv_bold.variation_opentype = { 2003265652: 750 }  # 'wght' = 750
		font_ui_bold = fv_bold
	else:
		font_ui = base_amiri
		font_ui_bold = base_amiri_b

	font_body_serif = base_amiri if base_amiri else font_ui
	font_title = base_amiri_b if base_amiri_b else font_ui_bold


func make_panel_style(bg: Color = COL_BG_DARK, border: Color = COL_BORDER_GOLD, radius: int = 12, border_w: int = 2, pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 10
	return sb


func make_button_style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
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
	t.set_color("font_color", "Button", COL_TEXT_MAIN)
	t.set_color("font_hover_color", "Button", COL_ACCENT_GOLD)
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.92, 0.72, 1.0))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.50, 0.55, 0.7))

	t.set_stylebox("panel", "PanelContainer", make_panel_style())
	t.set_stylebox("panel", "Panel", make_panel_style())

	var btn_normal := make_button_style(Color(0.06, 0.10, 0.14, 0.88), COL_BORDER_SUBTLE, 10)
	var btn_hover := make_button_style(Color(0.11, 0.18, 0.23, 0.95), COL_BORDER_GOLD, 10)
	var btn_pressed := make_button_style(Color(0.18, 0.26, 0.30, 0.98), COL_ACCENT_GOLD, 10)
	var btn_disabled := make_button_style(Color(0.05, 0.07, 0.09, 0.55), Color(0.2, 0.24, 0.28, 0.4), 10)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("focus", "Button", btn_hover)
	t.set_stylebox("disabled", "Button", btn_disabled)

	# Sliders
	var slider_bg := StyleBoxFlat.new()
	slider_bg.bg_color = Color(0.10, 0.16, 0.21, 0.95)
	slider_bg.set_corner_radius_all(5)
	slider_bg.content_margin_top = 6
	slider_bg.content_margin_bottom = 6
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = COL_ACCENT_GOLD
	slider_fill.set_corner_radius_all(5)
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	# Progress bar
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.05, 0.08, 0.11, 0.88)
	pb_bg.border_color = COL_BORDER_SUBTLE
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(6)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = COL_ACCENT_TEAL
	pb_fill.set_corner_radius_all(5)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	return t


func apply_rtl(root: Control) -> void:
	if not root:
		return
	root.theme = horror_theme
	# Preserve LTR on full-screen CenterContainer / viewport roots so anchors & centering never drift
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


func style_title_label(lbl: Label, size: int = 44, col: Color = COL_ACCENT_GOLD) -> void:
	if font_title:
		lbl.add_theme_font_override("font", font_title)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 3)
	lbl.text_direction = Control.TEXT_DIRECTION_RTL
