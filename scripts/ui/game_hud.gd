extends CanvasLayer
class_name GameHUD

signal pause_toggled(paused: bool)
signal restart_requested()
signal main_menu_requested()

var touch_controls: TouchControls
var clue_journal: ClueJournalUI
var settings_panel: SettingsPanel

var _post_rect: ColorRect
var _post_mat: ShaderMaterial
var _letterbox_top: ColorRect
var _letterbox_bot: ColorRect
var _fade_rect: ColorRect

var _hud_root: Control
var _obj_label: Label
var _counters_label: Label
var _status_badge: Label
var _stamina_bar: ProgressBar
var _battery_label: Label
var _battery_bar: ProgressBar
var _battery_fill: StyleBoxFlat
var _health_label: Label
var _journal_btn: Button

var _chase_banner: PanelContainer
var _chase_label: Label

var _hide_vis_panel: PanelContainer
var _hide_vis_label: Label
var _hide_vis_bar: ProgressBar
var _hide_vis_fill: StyleBoxFlat

var _subtitle_panel: PanelContainer
var _sub_speaker: Label
var _sub_body: Label
var _sub_timer: float = 0.0

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_style: StyleBoxFlat
var _toast_timer: float = 0.0

var _pause_modal: Control
var _death_modal: Control
var _ending_modal: Control
var _ending_stats_lbl: Label

var _hiding_mask_val: float = 0.0
var _chase_pulse_t: float = 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_post_overlay()
	_build_hud_elements()
	_build_modals()
	_connect_signals()
	_update_subtitle_font_scale()
	_refresh_hud()


func _build_post_overlay() -> void:
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = load("res://shaders/horror_post.gdshader")
	_post_rect.material = _post_mat
	add_child(_post_rect)

	_letterbox_top = ColorRect.new()
	_letterbox_top.color = ThemeHelper.COL_SHADOW_BLACK
	_letterbox_top.anchor_left = 0.0
	_letterbox_top.anchor_right = 1.0
	_letterbox_top.anchor_top = 0.0
	_letterbox_top.anchor_bottom = 0.0
	_letterbox_top.offset_bottom = 0.0
	_letterbox_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_letterbox_top)

	_letterbox_bot = ColorRect.new()
	_letterbox_bot.color = ThemeHelper.COL_SHADOW_BLACK
	_letterbox_bot.anchor_left = 0.0
	_letterbox_bot.anchor_right = 1.0
	_letterbox_bot.anchor_top = 1.0
	_letterbox_bot.anchor_bottom = 1.0
	_letterbox_bot.offset_top = 0.0
	_letterbox_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_letterbox_bot)


func _build_hud_elements() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	touch_controls = TouchControls.new()
	_hud_root.add_child(touch_controls)

	# === TOP-RIGHT RTL Objective & Progress Card (compact 356px -> leaves wide 600px clear center gap!) ===
	var obj_card := PanelContainer.new()
	obj_card.anchor_left = 1.0
	obj_card.anchor_right = 1.0
	obj_card.anchor_top = 0.0
	obj_card.anchor_bottom = 0.0
	obj_card.offset_left = -376.0
	obj_card.offset_right = -20.0
	obj_card.offset_top = 14.0
	obj_card.offset_bottom = 110.0
	obj_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.027, 0.078, 0.149, 0.80), ThemeHelper.COL_CYAN_MUTED, 12, 1, 10))
	_hud_root.add_child(obj_card)

	var obj_vb := VBoxContainer.new()
	obj_vb.add_theme_constant_override("separation", 3)
	obj_card.add_child(obj_vb)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 8)
	obj_vb.add_child(top_line)

	var hdr := Label.new()
	hdr.text = "المهمة الحالية"
	hdr.add_theme_color_override("font_color", ThemeHelper.COL_PUZZLE_CYAN)
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_child(hdr)

	_counters_label = Label.new()
	_counters_label.add_theme_color_override("font_color", ThemeHelper.COL_ENDING_LIGHT)
	_counters_label.add_theme_font_size_override("font_size", 13)
	top_line.add_child(_counters_label)

	_obj_label = Label.new()
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_label.add_theme_font_size_override("font_size", 15)
	obj_vb.add_child(_obj_label)

	# === TOP-LEFT Action Bar (Pause, Journal, Battery, Health & Stamina — compact 280px) ===
	var left_vb := VBoxContainer.new()
	left_vb.anchor_left = 0.0
	left_vb.anchor_top = 0.0
	left_vb.offset_left = 20.0
	left_vb.offset_top = 14.0
	left_vb.offset_right = 300.0
	left_vb.add_theme_constant_override("separation", 6)
	_hud_root.add_child(left_vb)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	left_vb.add_child(btn_row)

	var pause_btn := Button.new()
	pause_btn.text = "إيقاف"
	pause_btn.custom_minimum_size = Vector2(104, 44)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.add_theme_font_size_override("font_size", 15)
	pause_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		open_pause_menu()
	)
	btn_row.add_child(pause_btn)

	_journal_btn = Button.new()
	_journal_btn.text = "الأدلة (0/3)"
	_journal_btn.custom_minimum_size = Vector2(140, 44)
	_journal_btn.focus_mode = Control.FOCUS_NONE
	_journal_btn.add_theme_font_size_override("font_size", 15)
	_journal_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		open_journal()
	)
	btn_row.add_child(_journal_btn)

	# Vital & Flashlight Battery Card
	var vital_panel := PanelContainer.new()
	vital_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vital_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.027, 0.078, 0.149, 0.78), ThemeHelper.COL_CYAN_MUTED, 10, 1, 8))
	left_vb.add_child(vital_panel)

	var v_vb := VBoxContainer.new()
	v_vb.add_theme_constant_override("separation", 4)
	vital_panel.add_child(v_vb)

	var vit_row := HBoxContainer.new()
	v_vb.add_child(vit_row)

	_health_label = Label.new()
	_health_label.text = "الحالة: سليم"
	_health_label.add_theme_font_size_override("font_size", 13)
	_health_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vit_row.add_child(_health_label)

	_status_badge = Label.new()
	_status_badge.text = "هادئ"
	_status_badge.add_theme_font_size_override("font_size", 13)
	_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_SAFE_ROOM)
	vit_row.add_child(_status_badge)

	var bat_row := HBoxContainer.new()
	bat_row.add_theme_constant_override("separation", 8)
	v_vb.add_child(bat_row)

	_battery_label = Label.new()
	_battery_label.text = "البطارية: 100%"
	_battery_label.add_theme_font_size_override("font_size", 13)
	_battery_label.add_theme_color_override("font_color", ThemeHelper.COL_WARM_WHITE)
	bat_row.add_child(_battery_label)

	_battery_bar = ProgressBar.new()
	_battery_bar.min_value = 0.0
	_battery_bar.max_value = 100.0
	_battery_bar.value = 100.0
	_battery_bar.show_percentage = false
	_battery_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_battery_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_battery_bar.custom_minimum_size = Vector2(100, 10)
	_battery_fill = StyleBoxFlat.new()
	_battery_fill.bg_color = ThemeHelper.COL_WARM_WHITE
	_battery_fill.set_corner_radius_all(3)
	_battery_bar.add_theme_stylebox_override("fill", _battery_fill)
	bat_row.add_child(_battery_bar)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.min_value = 0.0
	_stamina_bar.max_value = 100.0
	_stamina_bar.value = 100.0
	_stamina_bar.show_percentage = false
	_stamina_bar.custom_minimum_size = Vector2(220, 7)
	v_vb.add_child(_stamina_bar)

	# === TOP-CENTER CHASE ALERT BANNER (fits cleanly inside unobstructed center gap!) ===
	_chase_banner = PanelContainer.new()
	_chase_banner.anchor_left = 0.5
	_chase_banner.anchor_right = 0.5
	_chase_banner.anchor_top = 0.0
	_chase_banner.offset_left = -180.0
	_chase_banner.offset_right = 180.0
	_chase_banner.offset_top = 16.0
	_chase_banner.offset_bottom = 66.0
	_chase_banner.visible = false
	_chase_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chase_banner.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.28, 0.04, 0.06, 0.90), ThemeHelper.COL_DANGER_RED, 12, 2, 8))
	_hud_root.add_child(_chase_banner)

	_chase_label = Label.new()
	_chase_label.text = "اهرب!  —  لا تنظر خلفك"
	_chase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(_chase_label, 22, ThemeHelper.COL_ENDING_LIGHT)
	_chase_banner.add_child(_chase_label)

	# === TOP-CENTER HIDING VISIBILITY INDICATOR (fits cleanly with ZERO overlap!) ===
	_hide_vis_panel = PanelContainer.new()
	_hide_vis_panel.anchor_left = 0.5
	_hide_vis_panel.anchor_right = 0.5
	_hide_vis_panel.anchor_top = 0.0
	_hide_vis_panel.offset_left = -195.0
	_hide_vis_panel.offset_right = 195.0
	_hide_vis_panel.offset_top = 16.0
	_hide_vis_panel.offset_bottom = 88.0
	_hide_vis_panel.visible = false
	_hide_vis_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hide_vis_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.027, 0.078, 0.149, 0.90), ThemeHelper.COL_SAFE_ROOM, 12, 2, 9))
	_hud_root.add_child(_hide_vis_panel)

	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 5)
	_hide_vis_panel.add_child(hvb)
	_hide_vis_label = Label.new()
	_hide_vis_label.text = "لا تصدر صوتًا — مؤشر الانكشاف"
	_hide_vis_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hide_vis_label.add_theme_color_override("font_color", ThemeHelper.COL_SAFE_ROOM)
	_hide_vis_label.add_theme_font_size_override("font_size", 15)
	hvb.add_child(_hide_vis_label)

	_hide_vis_bar = ProgressBar.new()
	_hide_vis_bar.min_value = 0.0
	_hide_vis_bar.max_value = 1.0
	_hide_vis_bar.value = 0.1
	_hide_vis_bar.show_percentage = false
	_hide_vis_bar.custom_minimum_size = Vector2(0, 12)
	_hide_vis_fill = StyleBoxFlat.new()
	_hide_vis_fill.bg_color = ThemeHelper.COL_SAFE_ROOM
	_hide_vis_fill.set_corner_radius_all(6)
	_hide_vis_bar.add_theme_stylebox_override("fill", _hide_vis_fill)
	hvb.add_child(_hide_vis_bar)

	# === CENTER-TOP TOAST NOTIFICATION (cleanly positioned below center banners, zero corner overlap!) ===
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.offset_left = -215.0
	_toast_panel.offset_right = 215.0
	_toast_panel.offset_top = 104.0
	_toast_panel.offset_bottom = 148.0
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_style = ThemeHelper.make_panel_style(Color(0.027, 0.078, 0.149, 0.92), ThemeHelper.COL_PUZZLE_CYAN, 10, 2, 8)
	_toast_panel.add_theme_stylebox_override("panel", _toast_style)
	_hud_root.add_child(_toast_panel)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.add_theme_color_override("font_color", ThemeHelper.COL_ENDING_LIGHT)
	_toast_panel.add_child(_toast_label)

	# === BOTTOM-CENTER ARABIC SUBTITLES (generous vertical clearance so 2-line Arabic never clips!) ===
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.anchor_left = 0.5
	_subtitle_panel.anchor_right = 0.5
	_subtitle_panel.anchor_top = 1.0
	_subtitle_panel.anchor_bottom = 1.0
	_subtitle_panel.offset_left = -315.0
	_subtitle_panel.offset_right = 315.0
	_subtitle_panel.offset_top = -148.0
	_subtitle_panel.offset_bottom = -16.0
	_subtitle_panel.visible = false
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.012, 0.032, 0.062, 0.88), ThemeHelper.COL_CYAN_MUTED, 12, 1, 12))
	add_child(_subtitle_panel)

	var sub_vb := VBoxContainer.new()
	sub_vb.add_theme_constant_override("separation", 3)
	_subtitle_panel.add_child(sub_vb)
	_sub_speaker = Label.new()
	_sub_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_speaker.add_theme_color_override("font_color", ThemeHelper.COL_PUZZLE_CYAN)
	sub_vb.add_child(_sub_speaker)
	_sub_body = Label.new()
	_sub_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_vb.add_child(_sub_body)

	ThemeHelper.apply_rtl(_hud_root)
	ThemeHelper.make_fullscreen_root(_hud_root)
	ThemeHelper.make_fullscreen_root(touch_controls)
	ThemeHelper.apply_rtl(_subtitle_panel)


func _build_modals() -> void:
	clue_journal = ClueJournalUI.new()
	clue_journal.visible = false
	clue_journal.closed.connect(func():
		clue_journal.visible = false
		GameState.is_modal_open = false
		touch_controls.set_controls_enabled(not GameState.is_cutscene)
	)
	add_child(clue_journal)

	settings_panel = SettingsPanel.new()
	settings_panel.visible = false
	settings_panel.closed.connect(func():
		settings_panel.visible = false
		_pause_modal.visible = true
	)
	add_child(settings_panel)

	# Pause Menu with exact requested Arabic labels ("إعادة التشغيل", "العودة للقائمة")
	_pause_modal = _make_centered_modal("إيقاف مؤقت", "تلتقط ليان أنفاسها وسط العاصفة...", [
		{"text": "استئناف اللعب", "primary": true, "cb": close_pause_menu},
		{"text": "المذكّرات والأدلة", "cb": _on_pause_open_journal},
		{"text": "الإعدادات", "cb": _on_pause_open_settings},
		{"text": "إعادة التشغيل", "cb": _on_pause_restart},
		{"text": "العودة للقائمة", "cb": _on_pause_main_menu},
	], ThemeHelper.COL_ENDING_LIGHT)
	add_child(_pause_modal)

	# Death Modal
	_death_modal = _make_centered_modal("ابتلعتك المياه المظلمة...", "أمسك بك «الغارق» في الظلام.\nتذكّري: اختبئي داخل سيارة الإسعاف أو غرفة التخزين أو نفق الصيانة وأطفئي المصباح!", [
		{"text": "إعادة التشغيل", "primary": true, "cb": func(): restart_requested.emit()},
		{"text": "العودة للقائمة", "cb": func(): main_menu_requested.emit()},
	], ThemeHelper.COL_DANGER_RED)
	add_child(_death_modal)

	# === CLIMAX ENDING SCREEN (Deep Navy #071426 + Cyan Glow #36D7D4 + Deep Red Eyes #D91F3D) ===
	_ending_modal = _build_ending_screen()
	add_child(_ending_modal)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = ThemeHelper.COL_SHADOW_BLACK
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _build_ending_screen() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false

	# Deep Navy background (#071426)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.027, 0.078, 0.149, 0.96)
	root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 520)
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.020, 0.055, 0.108, 0.96), ThemeHelper.COL_PUZZLE_CYAN, 18, 2, 28))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	# Sinister Glowing Deep Red Eyes (#D91F3D) emblem peering from the drowned depths!
	var eyes_canvas := Control.new()
	eyes_canvas.custom_minimum_size = Vector2(260, 74)
	eyes_canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	eyes_canvas.draw.connect(_draw_ending_red_eyes.bind(eyes_canvas))
	vb.add_child(eyes_canvas)

	# Exact required Arabic ending line
	var final_line := Label.new()
	final_line.text = StoryData.ENDING_FINAL_LINE
	final_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(final_line, 40, ThemeHelper.COL_ENDING_LIGHT)
	vb.add_child(final_line)

	var sub := Label.new()
	sub.text = "إشارة سالم لا تزال حيّة... لكنها تصدر من أعماق ما تحت المدينة الغارقة.\nنهاية الفصل الأول — أصداء المدينة الغارقة"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", ThemeHelper.COL_PUZZLE_CYAN)
	sub.add_theme_font_size_override("font_size", 19)
	vb.add_child(sub)

	_ending_stats_lbl = Label.new()
	_ending_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_stats_lbl.add_theme_font_size_override("font_size", 19)
	_ending_stats_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT_MAIN)
	vb.add_child(_ending_stats_lbl)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 20)
	vb.add_child(btns)

	var replay_btn := Button.new()
	replay_btn.text = "إعادة التشغيل"
	replay_btn.custom_minimum_size = Vector2(220, 54)
	replay_btn.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(ThemeHelper.COL_COLD_OCEAN, ThemeHelper.COL_PUZZLE_CYAN, 12))
	replay_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		restart_requested.emit()
	)
	btns.add_child(replay_btn)

	var menu_btn := Button.new()
	menu_btn.text = "العودة للقائمة"
	menu_btn.custom_minimum_size = Vector2(220, 54)
	menu_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		main_menu_requested.emit()
	)
	btns.add_child(menu_btn)

	ThemeHelper.apply_rtl(root)
	ThemeHelper.make_fullscreen_root(root)
	return root


func _draw_ending_red_eyes(ctrl: Control) -> void:
	var c := ctrl.size * 0.5
	# Subtle cyan abyssal halo behind the dark silhouette
	ctrl.draw_circle(c, 58.0, Color(0.212, 0.843, 0.831, 0.10))
	ctrl.draw_circle(c, 36.0, Color(0.012, 0.020, 0.032, 0.88))
	# Twin piercing Deep Red Creature Eyes (#D91F3D)
	for side in [-1.0, 1.0]:
		var eye_pos := c + Vector2(side * 42.0, 0.0)
		ctrl.draw_circle(eye_pos, 22.0, Color(0.851, 0.122, 0.239, 0.18))
		ctrl.draw_circle(eye_pos, 13.0, Color(0.851, 0.122, 0.239, 0.48))
		var pts := PackedVector2Array([
			eye_pos + Vector2(-14.0, 0.0),
			eye_pos + Vector2(0.0, -6.5),
			eye_pos + Vector2(14.0, 0.0),
			eye_pos + Vector2(0.0, 6.5),
		])
		ctrl.draw_colored_polygon(pts, ThemeHelper.COL_CREATURE_EYE)
		ctrl.draw_circle(eye_pos, 3.2, Color(1.0, 0.78, 0.82, 0.95))


func _make_centered_modal(title_txt: String, sub_txt: String, buttons: Array, border_col: Color) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.012, 0.020, 0.032, 0.85)
	root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(530, 0)
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.027, 0.078, 0.149, 0.96), border_col, 16, 2, 26))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var title := Label.new()
	title.text = title_txt
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(title, 34, border_col)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = sub_txt
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", ThemeHelper.COL_FOG_BLUE)
	vb.add_child(sub)

	for item in buttons:
		var b := Button.new()
		b.text = item["text"]
		b.custom_minimum_size = Vector2(320, 52)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if item.get("primary", false):
			b.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(ThemeHelper.COL_COLD_OCEAN, ThemeHelper.COL_PUZZLE_CYAN, 10))
		b.pressed.connect(func():
			AudioManager.play_ui_click()
			item["cb"].call()
		)
		vb.add_child(b)

	ThemeHelper.apply_rtl(root)
	ThemeHelper.make_fullscreen_root(root)
	return root


func _connect_signals() -> void:
	GameState.objective_changed.connect(func(_t): _refresh_hud())
	GameState.clue_discovered.connect(func(_c): _refresh_hud())
	GameState.generator_updated.connect(func(_p, _s): _refresh_hud())
	GameState.battery_changed.connect(func(_v): _refresh_battery_bar())
	GameState.player_damaged.connect(func(_hp): _refresh_hud())
	GameState.hiding_changed.connect(func(h, _s):
		if not h:
			_toast_panel.visible = false
			_toast_timer = 0.0
		_refresh_hud()
	)
	GameState.chase_state_changed.connect(func(_c): _refresh_hud())
	GameState.subtitle_requested.connect(_on_subtitle)
	GameState.toast_requested.connect(_on_toast)
	GameState.settings_changed.connect(_update_subtitle_font_scale)
	GameState.player_died.connect(_on_player_died)


func _refresh_hud() -> void:
	_obj_label.text = GameState.current_objective
	var gen_str := "المولّد: يعمل" if GameState.generator_solved else ("المفاتيح: %d/3" % GameState.generator_pressed.size())
	_counters_label.text = "%s  |  الأدلة: %d/%d" % [gen_str, GameState.discovered_clues.size(), GameState.TOTAL_CLUES]
	_journal_btn.text = "الأدلة (%d/%d)" % [GameState.discovered_clues.size(), GameState.TOTAL_CLUES]

	if GameState.health >= 2:
		_health_label.text = "الحالة: سليم"
		_health_label.add_theme_color_override("font_color", ThemeHelper.COL_SAFE_ROOM)
	elif GameState.health == 1:
		_health_label.text = "الحالة: جريح!"
		_health_label.add_theme_color_override("font_color", ThemeHelper.COL_DANGER_RED)
	else:
		_health_label.text = "الحالة: ساقط"
		_health_label.add_theme_color_override("font_color", ThemeHelper.COL_DANGER_RED)

	_chase_banner.visible = GameState.chase_active and not GameState.is_hiding and not GameState.is_ending
	_hide_vis_panel.visible = GameState.is_hiding and not GameState.is_ending
	_refresh_battery_bar()


func _refresh_battery_bar() -> void:
	var b := GameState.battery
	_battery_bar.value = b
	var col := ThemeHelper.COL_WARM_WHITE
	if b <= 12.0:
		col = ThemeHelper.COL_DANGER_RED
		_battery_label.text = "البطارية منخفضة! %d%%" % int(ceil(b))
	elif b <= 28.0:
		col = ThemeHelper.COL_WARN_ORANGE
		_battery_label.text = "البطارية: %d%%" % int(ceil(b))
	else:
		col = ThemeHelper.COL_PUZZLE_CYAN if GameState.flashlight_on else ThemeHelper.COL_WARM_WHITE
		_battery_label.text = "البطارية: %d%%" % int(ceil(b))
	_battery_fill.bg_color = col
	_battery_label.add_theme_color_override("font_color", col)


func _update_subtitle_font_scale() -> void:
	var s := GameState.subtitle_scale
	_sub_speaker.add_theme_font_size_override("font_size", int(round(16 * s)))
	_sub_body.add_theme_font_size_override("font_size", int(round(20 * s)))
	if not GameState.show_subtitles:
		_subtitle_panel.visible = false


func _on_subtitle(speaker: String, text: String, duration: float) -> void:
	if not GameState.show_subtitles:
		return
	_sub_speaker.text = speaker
	_sub_body.text = text
	_subtitle_panel.visible = true
	_sub_timer = duration


func _on_toast(text: String, accent_col: Color) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", accent_col)
	_toast_style.border_color = accent_col
	_toast_panel.visible = true
	_toast_timer = 3.4


func _on_player_died() -> void:
	touch_controls.set_controls_enabled(false)
	await get_tree().create_timer(1.5).timeout
	_death_modal.visible = true


func open_journal(focus_clue_id: String = "") -> void:
	GameState.is_modal_open = true
	touch_controls.set_controls_enabled(false)
	clue_journal.open_journal(focus_clue_id)


func open_pause_menu() -> void:
	if GameState.is_dead or GameState.is_ending or GameState.is_cutscene:
		return
	GameState.is_modal_open = true
	get_tree().paused = true
	_pause_modal.visible = true
	touch_controls.set_controls_enabled(false)
	pause_toggled.emit(true)


func close_pause_menu() -> void:
	_pause_modal.visible = false
	settings_panel.visible = false
	GameState.is_modal_open = false
	get_tree().paused = false
	touch_controls.set_controls_enabled(true)
	pause_toggled.emit(false)


func _on_pause_open_journal() -> void:
	_pause_modal.visible = false
	get_tree().paused = false
	open_journal()


func _on_pause_open_settings() -> void:
	_pause_modal.visible = false
	settings_panel.visible = true


func _on_pause_restart() -> void:
	get_tree().paused = false
	restart_requested.emit()


func _on_pause_main_menu() -> void:
	get_tree().paused = false
	main_menu_requested.emit()


func set_cutscene_mode(active: bool) -> void:
	_hud_root.visible = not active
	touch_controls.set_controls_enabled(not active)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_letterbox_top, "offset_bottom", 64.0 if active else 0.0, 0.65)
	tw.tween_property(_letterbox_bot, "offset_top", -64.0 if active else 0.0, 0.65)


func fade_from_black(dur: float = 1.1) -> void:
	_fade_rect.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, dur)


func fade_to_black(dur: float = 1.1) -> void:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, dur)


func show_ending_screen() -> void:
	_subtitle_panel.visible = false
	_toast_panel.visible = false
	_sub_timer = 0.0
	_ending_stats_lbl.text = (
		"الزمن المستغرق:  %s   |   الأدلة المكتشفة:  %d / %d\n" +
		"البطاريات الملتقطة:  %d   |   مرات الاختباء الناجح:  %d"
	) % [
		GameState.format_time(GameState.play_time_sec),
		GameState.discovered_clues.size(), GameState.TOTAL_CLUES,
		GameState.batteries_found,
		GameState.times_hidden
	]
	_ending_modal.visible = true
	_fade_rect.color.a = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _pause_modal.visible or settings_panel.visible:
			close_pause_menu()
		elif clue_journal.visible:
			clue_journal.visible = false
			GameState.is_modal_open = false
			touch_controls.set_controls_enabled(true)
		elif not GameState.is_cutscene and not GameState.is_dead and not GameState.is_ending:
			open_pause_menu()


func _process(delta: float) -> void:
	_stamina_bar.value = GameState.stamina

	# Dynamic Arabic status badge
	if GameState.is_hiding:
		_status_badge.text = "لا تصدر صوتًا"
		_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_SAFE_ROOM)
	elif GameState.chase_active:
		_status_badge.text = "اهرب!"
		_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_DANGER_RED)
	elif GameState.is_crouching:
		_status_badge.text = "تسلّل صامت"
		_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_PUZZLE_CYAN)
	elif GameState.danger_level > 0.35:
		_status_badge.text = "خطر قريب"
		_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_WARN_ORANGE)
	else:
		_status_badge.text = "آمن نسبياً"
		_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_FOG_BLUE)

	# Hiding Visibility Meter live color feedback
	if GameState.is_hiding and _hide_vis_panel.visible:
		var hv := GameState.hiding_visibility
		_hide_vis_bar.value = hv
		if hv > 0.65:
			_hide_vis_fill.bg_color = ThemeHelper.COL_DANGER_RED
			_hide_vis_label.text = "مكشوف! أطفئي المصباح وابقَي ساكنة!"
			_hide_vis_label.add_theme_color_override("font_color", ThemeHelper.COL_DANGER_RED)
		elif hv > 0.30:
			_hide_vis_fill.bg_color = ThemeHelper.COL_WARN_ORANGE
			_hide_vis_label.text = "انتباه — لا تتحركي..."
			_hide_vis_label.add_theme_color_override("font_color", ThemeHelper.COL_WARN_ORANGE)
		else:
			_hide_vis_fill.bg_color = ThemeHelper.COL_SAFE_ROOM
			_hide_vis_label.text = "لا تصدر صوتًا — " + GameState.current_shelter_name
			_hide_vis_label.add_theme_color_override("font_color", ThemeHelper.COL_SAFE_ROOM)

	# Subtle chase banner heartbeat pulse
	if _chase_banner.visible:
		_chase_pulse_t += delta * 7.0
		_chase_banner.modulate.a = 0.78 + 0.22 * sin(_chase_pulse_t)

	# Fullscreen horror shader uniforms
	_hiding_mask_val = move_toward(_hiding_mask_val, 1.0 if GameState.is_hiding else 0.0, delta * 3.8)
	_post_mat.set_shader_parameter("danger_intensity", GameState.danger_level)
	_post_mat.set_shader_parameter("damage_flash", GameState.damage_flash)
	_post_mat.set_shader_parameter("hiding_mask", _hiding_mask_val)
	_post_mat.set_shader_parameter("chase_motion", 1.0 if (GameState.chase_active and not GameState.is_hiding) else 0.0)
	_post_mat.set_shader_parameter("brightness_offset", GameState.screen_brightness)
	_post_mat.set_shader_parameter("blackout_amount", GameState.blackout_amount)

	if _sub_timer > 0.0:
		_sub_timer -= delta
		if _sub_timer <= 0.0:
			_subtitle_panel.visible = false

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
