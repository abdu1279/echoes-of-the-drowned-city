extends Control
class_name KeypadUI

signal unlocked()
signal closed()

var _entered: String = ""
var _display_lbl: Label
var _status_lbl: Label
var _hints_lbl: Label
var _grid: GridContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	ThemeHelper.apply_rtl(self)
	ThemeHelper.make_fullscreen_root(self)
	if _grid:
		_grid.layout_direction = Control.LAYOUT_DIRECTION_LTR


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.02, 0.035, 0.84)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 560)
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.045, 0.075, 0.10, 0.97), ThemeHelper.COL_BORDER_GOLD, 16, 2, 22))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "لوحة رمز الطوارئ — بوابة المنارة"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(title, 28, ThemeHelper.COL_ACCENT_GOLD)
	vb.add_child(title)

	_hints_lbl = Label.new()
	_hints_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hints_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hints_lbl.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_TEAL)
	_hints_lbl.add_theme_font_size_override("font_size", 17)
	vb.add_child(_hints_lbl)

	var screen_panel := PanelContainer.new()
	screen_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.02, 0.055, 0.05, 1.0), Color(0.28, 0.72, 0.56, 0.85), 10, 2, 10))
	vb.add_child(screen_panel)

	_display_lbl = Label.new()
	_display_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_display_lbl.add_theme_font_size_override("font_size", 38)
	_display_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.72))
	_display_lbl.text = "_  _  _"
	screen_panel.add_child(_display_lbl)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 18)
	_status_lbl.text = "أدخل الرمز المكوّن من 3 أرقام"
	vb.add_child(_status_lbl)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(_grid)

	var digits := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "مسح", "0", "تأكيد"]
	var ar_map := {"1":"1 (١)", "2":"2 (٢)", "3":"3 (٣)", "4":"4 (٤)", "5":"5 (٥)", "6":"6 (٦)", "7":"7 (٧)", "8":"8 (٨)", "9":"9 (٩)", "0":"0 (٠)"}
	for d in digits:
		var b := Button.new()
		b.custom_minimum_size = Vector2(128, 60)
		b.text = ar_map.get(d, d)
		b.add_theme_font_size_override("font_size", 21)
		if d == "تأكيد":
			b.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(Color(0.12, 0.30, 0.22, 0.95), Color(0.35, 0.9, 0.6), 10))
		elif d == "مسح":
			b.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(Color(0.28, 0.10, 0.10, 0.95), ThemeHelper.COL_DANGER, 10))
		b.pressed.connect(_on_key_pressed.bind(d))
		_grid.add_child(b)

	var cancel_btn := Button.new()
	cancel_btn.text = "تراجع"
	cancel_btn.custom_minimum_size = Vector2(200, 48)
	cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		closed.emit()
	)
	vb.add_child(cancel_btn)


func open_keypad() -> void:
	_entered = ""
	_update_display()
	var d1 := "4" if GameState.has_clue("watchman_log") else "؟"
	var d2 := "7" if GameState.has_clue("pumping_report") else "؟"
	var d3 := "2" if GameState.has_clue("layla_note") else "؟"
	_hints_lbl.text = "الأرقام المكتشفة من مذكّراتك (من اليسار لليمين):  [ %s  -  %s  -  %s ]" % [d1, d2, d3]
	_status_lbl.text = "أدخل الرمز المكوّن من 3 أرقام لفتح البوابة"
	_status_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT_MUTED)
	visible = true


func _on_key_pressed(k: String) -> void:
	AudioManager.play_ui_click()
	if k == "مسح":
		_entered = ""
		_update_display()
		return
	if k == "تأكيد":
		_submit()
		return
	if _entered.length() < 3:
		_entered += k
		_update_display()
		if _entered.length() == 3:
			_submit()


func _update_display() -> void:
	var slots: Array[String] = []
	for i in range(3):
		if i < _entered.length():
			slots.append(_entered[i])
		else:
			slots.append("_")
	_display_lbl.text = "   ".join(slots)


func _submit() -> void:
	if _entered == GameState.GATE_CODE:
		AudioManager.play_sfx("circuit_breaker", 1.0)
		_status_lbl.text = "✓ تم قبول الرمز! جاري فتح بوابة المنارة..."
		_status_lbl.add_theme_color_override("font_color", Color(0.35, 0.96, 0.62))
		GameState.vibrate_ms(120)
		await get_tree().create_timer(0.65).timeout
		visible = false
		unlocked.emit()
	else:
		AudioManager.play_sfx("door_lock", 0.0, 0.72, 0.80)
		GameState.vibrate_ms(160)
		_status_lbl.text = "✕ رمز خاطئ! راجع دفاتر الحراسة في المذكّرات"
		_status_lbl.add_theme_color_override("font_color", ThemeHelper.COL_DANGER)
		_entered = ""
		_update_display()
