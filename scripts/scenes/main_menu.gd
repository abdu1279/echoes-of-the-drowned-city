extends Node3D

var _world: FloodedCityWorld
var _cam: Camera3D
var _cam_time: float = 0.0
var _settings_panel: SettingsPanel
var _credits_modal: Control
var _fade_rect: ColorRect
var _starting: bool = false


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	GameState.is_modal_open = false
	GameState.is_cutscene = false
	GameState.danger_level = 0.0

	# Build real live 3D Flooded Coastal City behind the menu!
	_world = FloodedCityWorld.new()
	add_child(_world)
	_world.build_world(true)

	# Cinematic slow camera over the flooded coastal avenue looking toward the sweeping Lighthouse!
	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.near = 0.1
	_cam.far = 180.0
	_cam.position = Vector3(-4.5, 4.2, 24.5)
	add_child(_cam)
	_cam.make_current()

	# Falling rain in front of menu camera
	var rain := CPUParticles3D.new()
	rain.position = Vector3(0.0, 12.0, 14.0)
	rain.amount = 200
	rain.lifetime = 0.9
	rain.preprocess = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(16.0, 2.0, 16.0)
	rain.direction = Vector3(-0.15, -1.0, 0.05).normalized()
	rain.gravity = Vector3(0.0, -9.8, 0.0)
	rain.initial_velocity_min = 14.0
	rain.initial_velocity_max = 19.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.024, 0.65)
	var rmat := StandardMaterial3D.new()
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rmat.albedo_color = Color(0.68, 0.82, 0.92, 0.28)
	qm.material = rmat
	rain.mesh = qm
	add_child(rain)

	# Place protagonist Tariq silhouette standing in the flooded street looking toward the lighthouse
	var rig := CharacterRigHelper.build_protagonist_rig()
	var hero: Node3D = rig["root"]
	hero.position = Vector3(-5.6, 0.16, 17.6)
	hero.rotation.y = PI - 0.22
	add_child(hero)
	var ap: AnimationPlayer = rig["anim_player"]
	if ap and ap.has_animation("Idle_Torch"):
		ap.play("Idle_Torch")

	AudioManager.start_ambience("menu")
	_build_menu_ui()
	GameState.settings_changed.connect(func(): _world.apply_graphics_quality(GameState.graphics_quality))


func _build_menu_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)

	# Subtle vignette overlay
	var vig := ColorRect.new()
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://shaders/horror_post.gdshader")
	vmat.set_shader_parameter("vignette_strength", 0.68)
	vig.material = vmat
	cl.add_child(vig)

	# Right-aligned translucent Arabic RTL menu card (leaving the flooded city & lighthouse dramatically visible on the left!)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_right", 52)
	margin.add_theme_constant_override("margin_left", 52)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 44)
	cl.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN  # With RTL this aligns cleanly on the RIGHT side!
	margin.add_child(hbox)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.03, 0.055, 0.078, 0.84), ThemeHelper.COL_BORDER_GOLD, 18, 2, 30))
	hbox.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var badge := Label.new()
	badge.text = StoryData.CHAPTER_SUBTITLE
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color", ThemeHelper.COL_ACCENT_TEAL)
	badge.add_theme_font_size_override("font_size", 17)
	vb.add_child(badge)

	var title := Label.new()
	title.text = StoryData.GAME_TITLE_AR
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_title_label(title, 44, ThemeHelper.COL_ACCENT_GOLD)
	vb.add_child(title)

	var sub_en := Label.new()
	sub_en.text = StoryData.GAME_TITLE_EN
	sub_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_en.add_theme_color_override("font_color", ThemeHelper.COL_TEXT_MUTED)
	sub_en.add_theme_font_size_override("font_size", 16)
	vb.add_child(sub_en)

	var sep := HSeparator.new()
	vb.add_child(sep)

	var start_btn := Button.new()
	start_btn.text = "ابدأ الرحلة"
	start_btn.custom_minimum_size = Vector2(0, 62)
	start_btn.add_theme_font_size_override("font_size", 24)
	start_btn.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(Color(0.14, 0.25, 0.27, 0.96), ThemeHelper.COL_ACCENT_GOLD, 12))
	start_btn.pressed.connect(_on_start_pressed)
	vb.add_child(start_btn)

	var settings_btn := Button.new()
	settings_btn.text = "الإعدادات"
	settings_btn.custom_minimum_size = Vector2(0, 54)
	settings_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		_settings_panel.visible = true
	)
	vb.add_child(settings_btn)

	var credits_btn := Button.new()
	credits_btn.text = "المصادر وحقوق الأصول"
	credits_btn.custom_minimum_size = Vector2(0, 54)
	credits_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		_credits_modal.visible = true
	)
	vb.add_child(credits_btn)

	var quit_btn := Button.new()
	quit_btn.text = "خروج"
	quit_btn.custom_minimum_size = Vector2(0, 50)
	quit_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		get_tree().quit()
	)
	vb.add_child(quit_btn)

	var hint := Label.new()
	hint.text = "سماعات الرأس موصى بها لتجربة رعب غامرة"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(0.62, 0.72, 0.76, 0.82))
	hint.add_theme_font_size_override("font_size", 15)
	vb.add_child(hint)

	ThemeHelper.apply_rtl(margin)

	# Settings overlay
	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.closed.connect(func(): _settings_panel.visible = false)
	cl.add_child(_settings_panel)

	# Credits / Sources overlay
	_credits_modal = _build_credits_modal()
	cl.add_child(_credits_modal)

	# Fade rect
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_fade_rect)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 1.0)


func _build_credits_modal() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.02, 0.035, 0.84)
	root.add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(760, 480)
	p.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.04, 0.07, 0.095, 0.96), ThemeHelper.COL_BORDER_GOLD, 16, 2, 24))
	c.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)

	var t := Label.new()
	t.text = "المصادر وحقوق الأصول المجانية"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_title_label(t, 30, ThemeHelper.COL_ACCENT_GOLD)
	vb.add_child(t)

	var body := Label.new()
	body.text = StoryData.CREDITS_TEXT
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("font_size", 18)
	vb.add_child(body)

	var btn := Button.new()
	btn.text = "إغلاق"
	btn.custom_minimum_size = Vector2(200, 50)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func():
		AudioManager.play_ui_click()
		root.visible = false
	)
	vb.add_child(btn)
	ThemeHelper.apply_rtl(root)
	ThemeHelper.make_fullscreen_root(root)
	return root


func _on_start_pressed() -> void:
	if _starting:
		return
	_starting = true
	AudioManager.play_sfx("horror_hit", -3.0)
	GameState.reset_run(false)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.75)
	await tw.finished
	get_tree().change_scene_to_file("res://scenes/game_world.tscn")


func _process(delta: float) -> void:
	_cam_time += delta
	if _cam:
		# Cinematic slow drift panning over the flooded city street toward the glowing Lighthouse
		_cam.position = Vector3(-5.2 + sin(_cam_time * 0.22) * 2.2, 4.1 + cos(_cam_time * 0.18) * 0.35, 25.2 + cos(_cam_time * 0.14) * 1.6)
		_cam.look_at(Vector3(-3.0, 3.2, -16.0), Vector3.UP)
