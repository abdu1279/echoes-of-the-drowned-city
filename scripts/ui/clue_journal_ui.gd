extends Control
class_name ClueJournalUI

signal closed()

var _list_box: VBoxContainer
var _title_lbl: Label
var _loc_lbl: Label
var _badge_lbl: Label
var _clue_img: TextureRect
var _body_lbl: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	ThemeHelper.apply_rtl(self)
	ThemeHelper.make_fullscreen_root(self)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.012, 0.020, 0.032, 0.86)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(940, 580)
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.027, 0.078, 0.149, 0.96), ThemeHelper.COL_PUZZLE_CYAN, 16, 2, 22))
	center.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)

	var header := Label.new()
	header.text = "مذكّرات ليان — الأدلة المكتشفة"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(header, 30, ThemeHelper.COL_ENDING_LIGHT)
	outer.add_child(header)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	outer.add_child(split)

	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(275, 0)
	left_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.043, 0.114, 0.200, 0.92), ThemeHelper.COL_CYAN_MUTED, 12, 1, 12))
	split.add_child(left_panel)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 10)
	left_panel.add_child(_list_box)

	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.043, 0.114, 0.200, 0.95), ThemeHelper.COL_PUZZLE_CYAN, 12, 1, 18))
	split.add_child(right_panel)

	var read_vb := VBoxContainer.new()
	read_vb.add_theme_constant_override("separation", 8)
	right_panel.add_child(read_vb)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_title_label(_title_lbl, 25, ThemeHelper.COL_ENDING_LIGHT)
	read_vb.add_child(_title_lbl)

	_loc_lbl = Label.new()
	_loc_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CYAN_MUTED)
	_loc_lbl.add_theme_font_size_override("font_size", 16)
	read_vb.add_child(_loc_lbl)

	_badge_lbl = Label.new()
	_badge_lbl.add_theme_color_override("font_color", ThemeHelper.COL_PUZZLE_CYAN)
	_badge_lbl.add_theme_font_size_override("font_size", 17)
	read_vb.add_child(_badge_lbl)

	var sep := HSeparator.new()
	read_vb.add_child(sep)

	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	read_vb.add_child(body_scroll)

	var content_vb := VBoxContainer.new()
	content_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vb.add_theme_constant_override("separation", 12)
	body_scroll.add_child(content_vb)

	# Visual Evidence Viewer (displays torn_map_clue.png or wall_warning_graffiti.png directly!)
	_clue_img = TextureRect.new()
	_clue_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_clue_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_clue_img.custom_minimum_size = Vector2(0, 175)
	_clue_img.visible = false
	content_vb.add_child(_clue_img)

	_body_lbl = Label.new()
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if ThemeHelper.font_body_serif:
		_body_lbl.add_theme_font_override("font", ThemeHelper.font_body_serif)
	_body_lbl.add_theme_font_size_override("font_size", 20)
	_body_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT_MAIN)
	content_vb.add_child(_body_lbl)

	var close_btn := Button.new()
	close_btn.text = "إغلاق المذكّرات"
	close_btn.custom_minimum_size = Vector2(240, 50)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(ThemeHelper.COL_COLD_OCEAN, ThemeHelper.COL_PUZZLE_CYAN, 10))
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
		b.custom_minimum_size = Vector2(0, 58)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if found:
			if first_found == "":
				first_found = cid
			b.text = "✓ " + info["title"]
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
		_title_lbl.text = "لم تعثري على أدلة بعد"
		_loc_lbl.text = "استكشفي الشارع الغارق ومحطة الإنقاذ البحري للبحث عن أثرٍ لسالم."
		_badge_lbl.text = ""
		_clue_img.visible = false
		_body_lbl.text = "كل دليل تجدينه (راديو سالم، الخريطة الممزّقة، ورسالة التحذير) سيُحفظ هنا للرجوع إليه في أي وقت."


func _show_clue(cid: String) -> void:
	var info: Dictionary = StoryData.CLUES[cid]
	_title_lbl.text = info["title"]
	_loc_lbl.text = "الموقع: " + info["location"]
	_badge_lbl.text = info["hint_badge"]
	_body_lbl.text = info["body"]
	var img_path: String = info.get("image_path", "")
	if img_path != "" and ResourceLoader.exists(img_path):
		_clue_img.texture = load(img_path)
		_clue_img.visible = true
	else:
		_clue_img.visible = false
