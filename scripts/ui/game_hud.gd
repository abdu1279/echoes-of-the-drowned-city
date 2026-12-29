extends CanvasLayer
class_name GameHUD

signal pause_toggled(paused: bool)
signal restart_requested()
signal main_menu_requested()
signal skip_intro_requested()
signal keypad_unlocked()

var touch_controls: TouchControls
var clue_journal: ClueJournalUI
var keypad_ui: KeypadUI
var settings_panel: SettingsPanel

var _post_rect: ColorRect
var _post_mat: ShaderMaterial
var _letterbox_top: ColorRect
var _letterbox_bot: ColorRect
var _skip_intro_btn: Button
var _fade_rect: ColorRect

var _hud_root: Control
var _obj_label: Label
var _counters_label: Label
var _status_badge: Label
var _stamina_bar: ProgressBar
var _health_label: Label
var _journal_btn: Button

var _subtitle_panel: PanelContainer
var _sub_speaker: Label
var _sub_body: Label
var _sub_timer: float = 0.0

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _repair_panel: PanelContainer
var _repair_label: Label
var _repair_bar: ProgressBar

var _pause_modal: Control
var _death_modal: Control
var _ending_modal: Control
var _ending_stats_lbl: Label

var _hiding_slats_val: float = 0.0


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

	# Cinematic cutscene letterbox bars
	_letterbox_top = ColorRect.new()
	_letterbox_top.color = Color(0.0, 0.0, 0.0, 1.0)
	_letterbox_top.anchor_left = 0.0
	_letterbox_top.anchor_right = 1.0
	_letterbox_top.anchor_top = 0.0
	_letterbox_top.anchor_bottom = 0.0
	_letterbox_top.offset_bottom = 0.0
	_letterbox_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_letterbox_top)

	_letterbox_bot = ColorRect.new()
	_letterbox_bot.color = Color(0.0, 0.0, 0.0, 1.0)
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

	# Touch Controls Layer
	touch_controls = TouchControls.new()
	_hud_root.add_child(touch_controls)

	# TOP-RIGHT RTL Objective & Progress Card
	var obj_card := PanelContainer.new()
	obj_card.anchor_left = 1.0
	obj_card.anchor_right = 1.0
	obj_card.anchor_top = 0.0
	obj_card.anchor_bottom = 0.0
	obj_card.offset_left = -450.0
	obj_card.offset_right = -18.0
	obj_card.offset_top = 16.0
	obj_card.offset_bottom = 122.0
	obj_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.03, 0.055, 0.075, 0.78), ThemeHelper.COL_BORDER_GOLD, 12, 1, 12))
	_hud_root.add_child(obj_card)

	var obj_vb := VBoxContainer.new()
	obj_vb.add_theme_constant_override("separation", 4)
	obj_card.add_child(obj_vb)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 12)
	obj_vb.add_child(top_line)

	var hdr := Label.new()
	hdr.text = "المهمة الحالية"
	hdr.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_GOLD)
	hdr.add_theme_font_size_override("font_size", 15)
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_child(hdr)

	_counters_label = Label.new()
	_counters_label.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_TEAL)
	_counters_label.add_theme_font_size_override("font_size", 15)
	top_line.add_child(_counters_label)

	_obj_label = Label.new()
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_label.add_theme_font_size_override("font_size", 17)
	obj_vb.add_child(_obj_label)

	# TOP-LEFT Action Bar (Pause, Journal, Health & Stamina)
	var left_vb := VBoxContainer.new()
	left_vb.anchor_left = 0.0
	left_vb.anchor_top = 0.0
	left_vb.offset_left = 18.0
	left_vb.offset_top = 16.0
	left_vb.offset_right = 330.0
	left_vb.add_theme_constant_override("separation", 8)
	_hud_root.add_child(left_vb)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	left_vb.add_child(btn_row)

	var pause_btn := Button.new()
	pause_btn.text = "إيقاف مؤقت"
	pause_btn.custom_minimum_size = Vector2(126, 46)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.add_theme_font_size_override("font_size", 16)
	pause_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		open_pause_menu()
	)
	btn_row.add_child(pause_btn)

	_journal_btn = Button.new()
	_journal_btn.text = "المذكّرات (0/4)"
	_journal_btn.custom_minimum_size = Vector2(148, 46)
	_journal_btn.focus_mode = Control.FOCUS_NONE
	_journal_btn.add_theme_font_size_override("font_size", 16)
	_journal_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		open_journal()
	)
	btn_row.add_child(_journal_btn)

	# Compact Survival Vital Card
	var vital_panel := PanelContainer.new()
	vital_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vital_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.03, 0.055, 0.075, 0.72), ThemeHelper.COL_BORDER_SUBTLE, 10, 1, 8))
	left_vb.add_child(vital_panel)

	var v_vb := VBoxContainer.new()
	v_vb.add_theme_constant_override("separation", 4)
	vital_panel.add_child(v_vb)

	var vit_row := HBoxContainer.new()
	v_vb.add_child(vit_row)

	_health_label = Label.new()
	_health_label.text = "الحالة: سليم"
	_health_label.add_theme_font_size_override("font_size", 15)
	_health_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vit_row.add_child(_health_label)

	_status_badge = Label.new()
	_status_badge.text = "هادئ"
	_status_badge.add_theme_font_size_override("font_size", 15)
	_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_TEAL)
	vit_row.add_child(_status_badge)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.min_value = 0.0
	_stamina_bar.max_value = 100.0
	_stamina_bar.value = 100.0
	_stamina_bar.show_percentage = false
	_stamina_bar.custom_minimum_size = Vector2(240, 10)
	v_vb.add_child(_stamina_bar)

	# Center Breaker Repair Progress Panel
	_repair_panel = PanelContainer.new()
	_repair_panel.anchor_left = 0.5
	_repair_panel.anchor_right = 0.5
	_repair_panel.anchor_top = 0.5
	_repair_panel.anchor_bottom = 0.5
	_repair_panel.offset_left = -210.0
	_repair_panel.offset_right = 210.0
	_repair_panel.offset_top = 44.0
	_repair_panel.offset_bottom = 122.0
	_repair_panel.visible = false
	_repair_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_repair_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.03, 0.06, 0.08, 0.92), ThemeHelper.COL_ACCENT_GOLD, 12, 2, 12))
	_hud_root.add_child(_repair_panel)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 6)
	_repair_panel.add_child(r_vb)
	_repair_label = Label.new()
	_repair_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_repair_label.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_GOLD)
	r_vb.add_child(_repair_label)
	_repair_bar = ProgressBar.new()
	_repair_bar.min_value = 0.0
	_repair_bar.max_value = 1.0
	_repair_bar.show_percentage = false
	_repair_bar.custom_minimum_size = Vector2(0, 14)
	r_vb.add_child(_repair_bar)

	# Center-Top Toast Banner
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.offset_left = -250.0
	_toast_panel.offset_right = 250.0
	_toast_panel.offset_top = 132.0
	_toast_panel.offset_bottom = 180.0
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.06, 0.12, 0.15, 0.92), ThemeHelper.COL_ACCENT_GOLD, 10, 1, 10))
	_hud_root.add_child(_toast_panel)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_GOLD)
	_toast_panel.add_child(_toast_label)

	# Bottom-Center Arabic Subtitles Panel (clean clearance between thumbstick and right action buttons!)
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.anchor_left = 0.5
	_subtitle_panel.anchor_right = 0.5
	_subtitle_panel.anchor_top = 1.0
	_subtitle_panel.anchor_bottom = 1.0
	_subtitle_panel.offset_left = -310.0
	_subtitle_panel.offset_right = 310.0
	_subtitle_panel.offset_top = -132.0
	_subtitle_panel.offset_bottom = -22.0
	_subtitle_panel.visible = false
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.02, 0.035, 0.05, 0.86), Color(0.72, 0.60, 0.38, 0.55), 12, 1, 12))
	add_child(_subtitle_panel)

	var sub_vb := VBoxContainer.new()
	sub_vb.add_theme_constant_override("separation", 3)
	_subtitle_panel.add_child(sub_vb)
	_sub_speaker = Label.new()
	_sub_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_speaker.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_GOLD)
	sub_vb.add_child(_sub_speaker)
	_sub_body = Label.new()
	_sub_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_vb.add_child(_sub_body)

	# Skip Intro Button (visible only during intro cutscene)
	_skip_intro_btn = Button.new()
	_skip_intro_btn.text = "تخطّي المقدمة ◀"
	_skip_intro_btn.anchor_left = 1.0
	_skip_intro_btn.anchor_right = 1.0
	_skip_intro_btn.anchor_top = 0.0
	_skip_intro_btn.offset_left = -210.0
	_skip_intro_btn.offset_right = -24.0
	_skip_intro_btn.offset_top = 20.0
	_skip_intro_btn.offset_bottom = 68.0
	_skip_intro_btn.visible = false
	_skip_intro_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		skip_intro_requested.emit()
	)
	add_child(_skip_intro_btn)

	ThemeHelper.apply_rtl(_hud_root)
	ThemeHelper.make_fullscreen_root(_hud_root)
	ThemeHelper.make_fullscreen_root(touch_controls)
	ThemeHelper.apply_rtl(_subtitle_panel)
	ThemeHelper.apply_rtl(_skip_intro_btn)


func _build_modals() -> void:
	# Clue Journal Modal
	clue_journal = ClueJournalUI.new()
	clue_journal.visible = false
	clue_journal.closed.connect(func():
		clue_journal.visible = false
		GameState.is_modal_open = false
		touch_controls.set_controls_enabled(not GameState.is_cutscene)
	)
	add_child(clue_journal)

	# Keypad Puzzle Modal
	keypad_ui = KeypadUI.new()
	keypad_ui.visible = false
	keypad_ui.closed.connect(func():
		keypad_ui.visible = false
		GameState.is_modal_open = false
		touch_controls.set_controls_enabled(true)
	)
	keypad_ui.unlocked.connect(func():
		GameState.is_modal_open = false
		touch_controls.set_controls_enabled(true)
		keypad_unlocked.emit()
	)
	add_child(keypad_ui)

	# Settings Modal
	settings_panel = SettingsPanel.new()
	settings_panel.visible = false
	settings_panel.closed.connect(func():
		settings_panel.visible = false
		_pause_modal.visible = true
	)
	add_child(settings_panel)

	# Pause Modal
	_pause_modal = _make_centered_modal("إيقاف مؤقت", "تلتقط أنفاسك وسط العاصفة...", [
		{"text": "استئناف اللعب", "primary": true, "cb": close_pause_menu},
		{"text": "المذكّرات والأدلة", "cb": _on_pause_open_journal},
		{"text": "الإعدادات", "cb": _on_pause_open_settings},
		{"text": "إعادة المحاولة", "cb": _on_pause_restart},
		{"text": "القائمة الرئيسية", "cb": _on_pause_main_menu},
	])
	add_child(_pause_modal)

	# Death / Game Over Modal
	_death_modal = _make_centered_modal("ابتلعتك الظلمة...", "أمسك بك المتربّص الغارق وسط الأمواج السوداء.\nتذكّر: أطفئ المصباح، انحنِ بصمت، واختبئ داخل الخزائن قبل أن يلمحك.", [
		{"text": "حاول مجدداً", "primary": true, "cb": func(): restart_requested.emit()},
		{"text": "العودة للقائمة الرئيسية", "cb": func(): main_menu_requested.emit()},
	], ThemeHelper.COL_DANGER)
	add_child(_death_modal)

	# Strong Climax Ending Summary Modal
	_ending_modal = Control.new()
	_ending_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ending_modal.visible = false
	var ebg := ColorRect.new()
	ebg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ebg.color = Color(0.015, 0.03, 0.045, 0.90)
	_ending_modal.add_child(ebg)
	var ec := CenterContainer.new()
	ec.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ending_modal.add_child(ec)
	var ep := PanelContainer.new()
	ep.custom_minimum_size = Vector2(720, 490)
	ep.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.04, 0.072, 0.098, 0.97), ThemeHelper.COL_ACCENT_GOLD, 16, 2, 28))
	ec.add_child(ep)
	var evb := VBoxContainer.new()
	evb.add_theme_constant_override("separation", 14)
	ep.add_child(evb)

	var etitle := Label.new()
	etitle.text = "نجوت من المدّ الأسود"
	etitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(etitle, 38, ThemeHelper.COL_ACCENT_GOLD)
	evb.add_child(etitle)

	var esub := Label.new()
	esub.text = "نهاية الفصل التمهيدي — أصداء المدينة الغارقة\nإشارة ليلى لا تزال تومض في قمة المنارة... الرحلة لم تنتهِ بعد."
	esub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	esub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	esub.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_TEAL)
	evb.add_child(esub)

	_ending_stats_lbl = Label.new()
	_ending_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_stats_lbl.add_theme_font_size_override("font_size", 20)
	evb.add_child(_ending_stats_lbl)

	var e_btns := HBoxContainer.new()
	e_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	e_btns.add_theme_constant_override("separation", 18)
	evb.add_child(e_btns)

	var replay_btn := Button.new()
	replay_btn.text = "العب مجدداً"
	replay_btn.custom_minimum_size = Vector2(220, 56)
	replay_btn.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(Color(0.14, 0.28, 0.24, 0.95), ThemeHelper.COL_ACCENT_GOLD, 12))
	replay_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		restart_requested.emit()
	)
	e_btns.add_child(replay_btn)

	var menu_btn := Button.new()
	menu_btn.text = "القائمة الرئيسية"
	menu_btn.custom_minimum_size = Vector2(220, 56)
	menu_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		main_menu_requested.emit()
	)
	e_btns.add_child(menu_btn)

	ThemeHelper.apply_rtl(_ending_modal)
	ThemeHelper.make_fullscreen_root(_ending_modal)
	add_child(_ending_modal)

	# Fullscreen black fade overlay for smooth transitions
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _make_centered_modal(title_txt: String, sub_txt: String, buttons: Array, title_col: Color = ThemeHelper.COL_ACCENT_GOLD) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.02, 0.032, 0.84)
	root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.04, 0.07, 0.095, 0.96), title_col, 16, 2, 26))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var title := Label.new()
	title.text = title_txt
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(title, 34, title_col)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = sub_txt
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", ThemeHelper.COL_TEXT_MUTED)
	vb.add_child(sub)

	for item in buttons:
		var b := Button.new()
		b.text = item["text"]
		b.custom_minimum_size = Vector2(320, 52)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if item.get("primary", false):
			b.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(Color(0.15, 0.25, 0.28, 0.95), ThemeHelper.COL_ACCENT_GOLD, 10))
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
	GameState.breaker_repaired.connect(func(_id, _c, _tot): _refresh_hud())
	GameState.player_damaged.connect(func(_hp): _refresh_hud())
	GameState.hiding_changed.connect(func(_h): _refresh_hud())
	GameState.subtitle_requested.connect(_on_subtitle)
	GameState.toast_requested.connect(_on_toast)
	GameState.repair_progress_changed.connect(_on_repair_progress)
	GameState.settings_changed.connect(_update_subtitle_font_scale)
	GameState.player_died.connect(_on_player_died)


func _refresh_hud() -> void:
	_obj_label.text = GameState.current_objective
	_counters_label.text = "القواطع: %d/%d  |  الأدلة: %d/%d" % [
		GameState.breakers_repaired.size(), GameState.TOTAL_BREAKERS,
		GameState.discovered_clues.size(), GameState.TOTAL_CLUES
	]
	_journal_btn.text = "المذكّرات (%d/%d)" % [GameState.discovered_clues.size(), GameState.TOTAL_CLUES]
	if GameState.health >= 2:
		_health_label.text = "الحالة: سليم"
		_health_label.add_theme_color_override("font_color", Color(0.55, 0.92, 0.72))
	elif GameState.health == 1:
		_health_label.text = "الحالة: جريح!"
		_health_label.add_theme_color_override("font_color", ThemeHelper.COL_DANGER)
	else:
		_health_label.text = "الحالة: ساقط"
		_health_label.add_theme_color_override("font_color", ThemeHelper.COL_DANGER)


func _update_subtitle_font_scale() -> void:
	var s := GameState.subtitle_scale
	_sub_speaker.add_theme_font_size_override("font_size", int(round(17 * s)))
	_sub_body.add_theme_font_size_override("font_size", int(round(22 * s)))
	if not GameState.show_subtitles:
		_subtitle_panel.visible = false


func _on_subtitle(speaker: String, text: String, duration: float) -> void:
	if not GameState.show_subtitles:
		return
	_sub_speaker.text = speaker
	_sub_body.text = text
	_subtitle_panel.visible = true
	_sub_timer = duration


func _on_toast(text: String) -> void:
	_toast_label.text = text
	_toast_panel.visible = true
	_toast_timer = 3.2


func _on_repair_progress(active: bool, progress: float, label: String) -> void:
	_repair_panel.visible = active
	if active:
		_repair_label.text = label
		_repair_bar.value = progress


func _on_player_died() -> void:
	touch_controls.set_controls_enabled(false)
	await get_tree().create_timer(1.5).timeout
	_death_modal.visible = true


func open_journal(focus_clue_id: String = "") -> void:
	GameState.is_modal_open = true
	touch_controls.set_controls_enabled(false)
	clue_journal.open_journal(focus_clue_id)


func open_keypad() -> void:
	GameState.is_modal_open = true
	touch_controls.set_controls_enabled(false)
	keypad_ui.open_keypad()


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


func set_cutscene_mode(active: bool, allow_skip: bool = false) -> void:
	_hud_root.visible = not active
	touch_controls.set_controls_enabled(not active)
	_skip_intro_btn.visible = active and allow_skip
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_letterbox_top, "offset_bottom", 68.0 if active else 0.0, 0.65)
	tw.tween_property(_letterbox_bot, "offset_top", -68.0 if active else 0.0, 0.65)


func fade_from_black(dur: float = 1.2) -> void:
	_fade_rect.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, dur)


func fade_to_black(dur: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, dur)


func show_ending_summary() -> void:
	_ending_stats_lbl.text = (
		"الزمن المستغرق:  %s\n" +
		"الأدلة المكتشفة:  %d / %d\n" +
		"مرات الاختباء الناجح:  %d\n" +
		"المطاردات التي نجوت منها:  %d"
	) % [
		GameState.format_arabic_time(GameState.play_time_sec),
		GameState.discovered_clues.size(), GameState.TOTAL_CLUES,
		GameState.times_hidden,
		GameState.chases_survived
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
		elif keypad_ui.visible:
			keypad_ui.visible = false
			GameState.is_modal_open = false
			touch_controls.set_controls_enabled(true)
		elif not GameState.is_cutscene and not GameState.is_dead and not GameState.is_ending:
			open_pause_menu()


func _process(delta: float) -> void:
	_stamina_bar.value = GameState.stamina

	# Dynamic status badge (Arabic)
	if GameState.is_hiding:
		_status_badge.text = "مختبئ"
		_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_GOLD)
	elif GameState.stalker_state in ["chase", "final_chase"]:
		_status_badge.text = "مطاردة!"
		_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_DANGER)
	elif GameState.is_crouching:
		_status_badge.text = "تسلّل صامت"
		_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_TEAL)
	elif GameState.danger_level > 0.35:
		_status_badge.text = "خطر قريب..."
		_status_badge.add_theme_color_override("font_color", Color(1.0, 0.55, 0.25))
	else:
		_status_badge.text = "آمن نسبياً"
		_status_badge.add_theme_color_override("font_color", ThemeHelper.COL_TEXT_MUTED)

	# Update full-screen horror shader parameters smoothly
	_hiding_slats_val = move_toward(_hiding_slats_val, 1.0 if GameState.is_hiding else 0.0, delta * 3.5)
	_post_mat.set_shader_parameter("danger_intensity", GameState.danger_level)
	_post_mat.set_shader_parameter("damage_flash", GameState.damage_flash)
	_post_mat.set_shader_parameter("hiding_slats", _hiding_slats_val)

	if _sub_timer > 0.0:
		_sub_timer -= delta
		if _sub_timer <= 0.0:
			_subtitle_panel.visible = false

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
