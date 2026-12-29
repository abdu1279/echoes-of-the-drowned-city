extends Control
class_name ClueJournalUI

signal closed()

var _list_box: VBoxContainer
var _title_lbl: Label
var _loc_lbl: Label
var _digit_lbl: Label
var _body_lbl: Label
var _selected_id: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	ThemeHelper.apply_rtl(self)
	ThemeHelper.make_fullscreen_root(self)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.02, 0.035, 0.82)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(920, 560)
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.04, 0.068, 0.09, 0.96), ThemeHelper.COL_BORDER_GOLD, 16, 2, 22))
	center.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	panel.add_child(outer)

	var header := Label.new()
	header.text = "مذكّرات التحقيق والأدلة"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(header, 32, ThemeHelper.COL_ACCENT_GOLD)
	outer.add_child(header)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	outer.add_child(split)

	# Clue list column
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(290, 0)
	left_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.03, 0.05, 0.07, 0.92), ThemeHelper.COL_BORDER_SUBTLE, 12, 1, 12))
	split.add_child(left_panel)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 10)
	left_panel.add_child(_list_box)

	# Clue reading pane
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.06, 0.085, 0.105, 0.95), ThemeHelper.COL_BORDER_GOLD, 12, 1, 20))
	split.add_child(right_panel)

	var read_vb := VBoxContainer.new()
	read_vb.add_theme_constant_override("separation", 10)
	right_panel.add_child(read_vb)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_title_label(_title_lbl, 26, ThemeHelper.COL_ACCENT_GOLD)
	read_vb.add_child(_title_lbl)

	_loc_lbl = Label.new()
	_loc_lbl.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_TEAL)
	_loc_lbl.add_theme_font_size_override("font_size", 17)
	read_vb.add_child(_loc_lbl)

	_digit_lbl = Label.new()
	_digit_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_digit_lbl.add_theme_font_size_override("font_size", 19)
	read_vb.add_child(_digit_lbl)

	var sep := HSeparator.new()
	read_vb.add_child(sep)

	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	read_vb.add_child(body_scroll)

	_body_lbl = Label.new()
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if ThemeHelper.font_body_serif:
		_body_lbl.add_theme_font_override("font", ThemeHelper.font_body_serif)
	_body_lbl.add_theme_font_size_override("font_size", 22)
	_body_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT_MAIN)
	body_scroll.add_child(_body_lbl)

	var close_btn := Button.new()
	close_btn.text = "إغلاق المذكّرات"
	close_btn.custom_minimum_size = Vector2(240, 52)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		closed.emit()
	)
	outer.add_child(close_btn)


func open_journal(focus_clue_id: String = "") -> void:
	_rebuild_list(focus_clue_id)
	ThemeHelper.apply_rtl(self)
	ThemeHelper.make_fullscreen_root(self)
	visible = true


func _rebuild_list(focus_clue_id: String) -> void:
	for c in _list_box.get_children():
		c.queue_free()

	var first_found := ""
	for cid in StoryData.CLUE_ORDER:
		var found := GameState.has_clue(cid)
		var info: Dictionary = StoryData.CLUES[cid]
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 56)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if found:
			if first_found == "":
				first_found = cid
			var suffix := ("  [%s]" % info["digit"]) if info["digit"] != "" else ""
			b.text = "✓ " + info["title"] + suffix
			b.pressed.connect(func():
				AudioManager.play_ui_click()
				_show_clue(cid)
			)
		else:
			b.text = "؟ دليل لم يُكتشف بعد"
			b.disabled = true
		_list_box.add_child(b)

	if focus_clue_id != "" and GameState.has_clue(focus_clue_id):
		_show_clue(focus_clue_id)
	elif first_found != "":
		_show_clue(first_found)
	else:
		_title_lbl.text = "لم تجمع أي أدلة بعد"
		_loc_lbl.text = "استكشف رصيف الوصول والشارع الغارق للعثور على الدفاتر والتسجيلات."
		_digit_lbl.text = ""
		_body_lbl.text = "كل دليل تكتشفه سيُحفظ هنا مع أرقام رمز بوابة المنارة."


func _show_clue(cid: String) -> void:
	_selected_id = cid
	var info: Dictionary = StoryData.CLUES[cid]
	_title_lbl.text = info["title"]
	_loc_lbl.text = "الموقع: " + info["location"]
	if info["digit"] != "":
		_digit_lbl.text = "★ %s: %s" % [info["digit_label"], info["digit"]]
	else:
		_digit_lbl.text = "★ دليل إرشادي"
	_body_lbl.text = info["body"]
