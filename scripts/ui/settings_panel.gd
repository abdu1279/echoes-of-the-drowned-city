extends Control
class_name SettingsPanel

signal closed()

var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _amb_slider: HSlider
var _bright_slider: HSlider
var _sens_slider: HSlider
var _sub_slider: HSlider
var _quality_btn: Button
var _vib_btn: CheckButton
var _shake_btn: CheckButton
var _subs_btn: CheckButton
var _invert_btn: CheckButton


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_sync_from_state()
	ThemeHelper.apply_rtl(self)
	ThemeHelper.make_fullscreen_root(self)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.012, 0.020, 0.032, 0.86)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 600)
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.027, 0.078, 0.149, 0.96), ThemeHelper.COL_PUZZLE_CYAN, 16, 2, 24))
	center.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	panel.add_child(root_vb)

	var title := Label.new()
	title.text = "الإعدادات"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(title, 34, ThemeHelper.COL_ENDING_LIGHT)
	root_vb.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 11)
	scroll.add_child(list)

	# === AUDIO SECTION (الصوت) ===
	_add_section_hdr(list, "الصوت")
	_master_slider = _add_slider_row(list, "الصوت العام", 0.0, 1.0, 0.05)
	_music_slider = _add_slider_row(list, "الموسيقى", 0.0, 1.0, 0.05)
	_sfx_slider = _add_slider_row(list, "المؤثرات الصوتية", 0.0, 1.0, 0.05)
	_amb_slider = _add_slider_row(list, "الأجواء والمطر", 0.0, 1.0, 0.05)

	# === DISPLAY & GRAPHICS SECTION ===
	_add_section_hdr(list, "العرض والأداء")
	_bright_slider = _add_slider_row(list, "سطوع الشاشة", -0.25, 0.30, 0.05, true)

	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 16)
	var q_lbl := Label.new()
	q_lbl.text = "جودة الرسومات"
	q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_row.add_child(q_lbl)
	_quality_btn = Button.new()
	_quality_btn.custom_minimum_size = Vector2(210, 48)
	_quality_btn.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(ThemeHelper.COL_COLD_OCEAN, ThemeHelper.COL_PUZZLE_CYAN, 10))
	_quality_btn.pressed.connect(_cycle_quality)
	q_row.add_child(_quality_btn)
	list.add_child(q_row)

	# === CONTROLS & ACCESSIBILITY ===
	_add_section_hdr(list, "التحكم والترجمة")
	_sens_slider = _add_slider_row(list, "حساسية اللمس والكاميرا", 0.4, 2.0, 0.1)
	_sub_slider = _add_slider_row(list, "حجم الترجمة العربية", 0.85, 1.4, 0.05)
	_vib_btn = _add_toggle_row(list, "الاهتزاز")
	_shake_btn = _add_toggle_row(list, "اهتزاز الكاميرا السينمائي")
	_subs_btn = _add_toggle_row(list, "إظهار الترجمة العربية")
	_invert_btn = _add_toggle_row(list, "عكس محور النظر العمودي")

	_master_slider.value_changed.connect(func(v): GameState.master_volume = v; GameState.save_settings())
	_music_slider.value_changed.connect(func(v): GameState.music_volume = v; GameState.save_settings())
	_sfx_slider.value_changed.connect(func(v): GameState.sfx_volume = v; GameState.save_settings())
	_amb_slider.value_changed.connect(func(v): GameState.ambience_volume = v; GameState.save_settings())
	_bright_slider.value_changed.connect(func(v): GameState.screen_brightness = v; GameState.save_settings())
	_sens_slider.value_changed.connect(func(v): GameState.touch_sensitivity = v; GameState.save_settings())
	_sub_slider.value_changed.connect(func(v): GameState.subtitle_scale = v; GameState.save_settings())
	_vib_btn.toggled.connect(func(b): GameState.vibration = b; GameState.save_settings())
	_shake_btn.toggled.connect(func(b): GameState.camera_shake = b; GameState.save_settings())
	_subs_btn.toggled.connect(func(b): GameState.show_subtitles = b; GameState.save_settings())
	_invert_btn.toggled.connect(func(b): GameState.invert_y = b; GameState.save_settings())

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18)
	root_vb.add_child(btn_row)

	var reset_btn := Button.new()
	reset_btn.text = "استعادة الافتراضي"
	reset_btn.custom_minimum_size = Vector2(210, 52)
	reset_btn.pressed.connect(_reset_defaults)
	btn_row.add_child(reset_btn)

	var close_btn := Button.new()
	close_btn.text = "حفظ وإغلاق"
	close_btn.custom_minimum_size = Vector2(220, 52)
	close_btn.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(ThemeHelper.COL_COLD_OCEAN, ThemeHelper.COL_PUZZLE_CYAN, 10))
	close_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		GameState.save_settings()
		closed.emit()
	)
	btn_row.add_child(close_btn)


func _add_section_hdr(parent: Control, txt: String) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_color_override("font_color", ThemeHelper.COL_PUZZLE_CYAN)
	lbl.add_theme_font_size_override("font_size", 19)
	parent.add_child(lbl)


func _add_slider_row(parent: Control, label_text: String, min_v: float, max_v: float, step_v: float, is_signed: bool = false) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(64, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.add_theme_color_override("font_color", ThemeHelper.COL_PUZZLE_CYAN)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.custom_minimum_size = Vector2(240, 34)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(v):
		if is_signed:
			var pct := int(round(v * 100.0))
			val_lbl.text = ("+%d%%" % pct) if pct > 0 else ("%d%%" % pct)
		else:
			val_lbl.text = "%d%%" % int(round(v * 100.0))
	)
	row.add_child(slider)
	row.add_child(val_lbl)
	parent.add_child(row)
	return slider


func _add_toggle_row(parent: Control, label_text: String) -> CheckButton:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var cb := CheckButton.new()
	cb.custom_minimum_size = Vector2(72, 42)
	row.add_child(cb)
	parent.add_child(row)
	return cb


func _cycle_quality() -> void:
	AudioManager.play_ui_click()
	GameState.graphics_quality = (GameState.graphics_quality + 1) % 3
	_update_quality_label()
	GameState.save_settings()


func _update_quality_label() -> void:
	match GameState.graphics_quality:
		0: _quality_btn.text = "منخفض"
		1: _quality_btn.text = "متوسط"
		_: _quality_btn.text = "عالٍ"


func _sync_from_state() -> void:
	_master_slider.set_value_no_signal(GameState.master_volume)
	_master_slider.value_changed.emit(GameState.master_volume)
	_music_slider.set_value_no_signal(GameState.music_volume)
	_music_slider.value_changed.emit(GameState.music_volume)
	_sfx_slider.set_value_no_signal(GameState.sfx_volume)
	_sfx_slider.value_changed.emit(GameState.sfx_volume)
	_amb_slider.set_value_no_signal(GameState.ambience_volume)
	_amb_slider.value_changed.emit(GameState.ambience_volume)
	_bright_slider.set_value_no_signal(GameState.screen_brightness)
	_bright_slider.value_changed.emit(GameState.screen_brightness)
	_sens_slider.set_value_no_signal(GameState.touch_sensitivity)
	_sens_slider.value_changed.emit(GameState.touch_sensitivity)
	_sub_slider.set_value_no_signal(GameState.subtitle_scale)
	_sub_slider.value_changed.emit(GameState.subtitle_scale)
	_vib_btn.set_pressed_no_signal(GameState.vibration)
	_shake_btn.set_pressed_no_signal(GameState.camera_shake)
	_subs_btn.set_pressed_no_signal(GameState.show_subtitles)
	_invert_btn.set_pressed_no_signal(GameState.invert_y)
	_update_quality_label()


func _reset_defaults() -> void:
	AudioManager.play_ui_click()
	GameState.master_volume = 0.88
	GameState.music_volume = 0.78
	GameState.ambience_volume = 0.86
	GameState.sfx_volume = 0.92
	GameState.screen_brightness = 0.0
	GameState.touch_sensitivity = 1.0
	GameState.graphics_quality = 1
	GameState.subtitle_scale = 1.0
	GameState.camera_shake = true
	GameState.vibration = true
	GameState.invert_y = false
	GameState.show_subtitles = true
	_sync_from_state()
	GameState.save_settings()
