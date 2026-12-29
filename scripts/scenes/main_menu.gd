extends Node3D

var _world: FloodedCityWorld
var _cam: Camera3D
var _cam_time: float = 0.0
var _settings_panel: SettingsPanel
var _fade_rect: ColorRect
var _post_mat: ShaderMaterial
var _starting: bool = false


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	GameState.is_modal_open = false
	GameState.is_cutscene = false
	GameState.danger_level = 0.0
	GameState.chase_active = false

	# Live 3D Flooded Street with Blue Fog, Abandoned Police Cruiser, Neon Arabic Warning Sign & Distant Red Lighthouse!
	_world = FloodedCityWorld.new()
	add_child(_world)
	_world.build_world(true)

	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.near = 0.1
	_cam.far = 190.0
	_cam.position = Vector3(-3.8, 3.3, 28.5)
	add_child(_cam)
	_cam.make_current()

	# Falling midnight storm rain in front of menu camera
	var rain := CPUParticles3D.new()
	rain.position = Vector3(0.0, 11.5, 16.0)
	rain.amount = 220
	rain.lifetime = 0.85
	rain.preprocess = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(16.0, 2.0, 16.0)
	rain.direction = Vector3(-0.15, -1.0, 0.06).normalized()
	rain.gravity = Vector3(0.0, -9.8, 0.0)
	rain.initial_velocity_min = 14.0
	rain.initial_velocity_max = 19.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.025, 0.68)
	var rmat := StandardMaterial3D.new()
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rmat.albedo_color = Color(0.58, 0.78, 0.90, 0.34)
	qm.material = rmat
	rain.mesh = qm
	add_child(rain)

	# Place female rescue diver Layan standing in the flooded street looking down toward the red lighthouse
	var rig := CharacterRigHelper.build_protagonist_rig()
	var hero: Node3D = rig["root"]
	hero.position = Vector3(-2.4, 0.16, 23.2)
	hero.rotation.y = PI - 0.14
	add_child(hero)
	var ap: AnimationPlayer = rig["anim_player"]
	if ap and ap.has_animation("Idle_Torch"):
		ap.play("Idle_Torch")

	AudioManager.start_ambience("menu")
	_build_menu_ui()
	GameState.settings_changed.connect(_on_settings_changed)


func _on_settings_changed() -> void:
	_world.apply_graphics_quality(GameState.graphics_quality)
	_world.apply_brightness(GameState.screen_brightness)
	if _post_mat:
		_post_mat.set_shader_parameter("brightness_offset", GameState.screen_brightness)


func _build_menu_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)

	var vig := ColorRect.new()
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = load("res://shaders/horror_post.gdshader")
	_post_mat.set_shader_parameter("vignette_strength", 0.62)
	_post_mat.set_shader_parameter("brightness_offset", GameState.screen_brightness)
	vig.material = _post_mat
	cl.add_child(vig)

	# Right-aligned Arabic RTL Main Menu Card leaving the flooded street, neon sign, police car & red lighthouse dramatically visible!
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_right", 52)
	margin.add_theme_constant_override("margin_left", 52)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 40)
	cl.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN  # RTL places card cleanly on the RIGHT edge
	margin.add_child(hbox)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(455, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color(0.027, 0.078, 0.149, 0.86), ThemeHelper.COL_PUZZLE_CYAN, 18, 2, 28))
	hbox.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 13)
	card.add_child(vb)

	# Subtle emergency red danger accent bar (#C83232) at top of card
	var danger_bar := ColorRect.new()
	danger_bar.custom_minimum_size = Vector2(0, 4)
	danger_bar.color = ThemeHelper.COL_DANGER_RED
	vb.add_child(danger_bar)

	var badge := Label.new()
	badge.text = StoryData.CHAPTER_SUBTITLE
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color", ThemeHelper.COL_CYAN_MUTED)
	badge.add_theme_font_size_override("font_size", 16)
	vb.add_child(badge)

	# Exact title color #D9F3FF
	var title := Label.new()
	title.text = StoryData.GAME_TITLE_AR
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_title_label(title, 44, ThemeHelper.COL_ENDING_LIGHT)
	vb.add_child(title)

	var sub_en := Label.new()
	sub_en.text = StoryData.GAME_TITLE_EN
	sub_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_en.add_theme_color_override("font_color", ThemeHelper.COL_FOG_BLUE)
	sub_en.add_theme_font_size_override("font_size", 15)
	vb.add_child(sub_en)

	var sep := HSeparator.new()
	vb.add_child(sep)

	# Exact Start Button: "ابدأ اللعبة" in #123B5A with cyan border #36D7D4
	var start_btn := Button.new()
	start_btn.text = "ابدأ اللعبة"
	start_btn.custom_minimum_size = Vector2(0, 62)
	start_btn.add_theme_font_size_override("font_size", 24)
	start_btn.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(ThemeHelper.COL_COLD_OCEAN, ThemeHelper.COL_PUZZLE_CYAN, 12, 2))
	start_btn.add_theme_stylebox_override("hover", ThemeHelper.make_button_style(ThemeHelper.COL_COLD_OCEAN.lightened(0.12), ThemeHelper.COL_ENDING_LIGHT, 12, 2))
	start_btn.pressed.connect(_on_start_pressed)
	vb.add_child(start_btn)

	# Exact Continue Button: "استكمال"
	var continue_btn := Button.new()
	continue_btn.text = "استكمال"
	continue_btn.custom_minimum_size = Vector2(0, 54)
	continue_btn.add_theme_font_size_override("font_size", 21)
	continue_btn.disabled = not GameState.has_save_game()
	continue_btn.pressed.connect(_on_continue_pressed)
	vb.add_child(continue_btn)

	# Exact Settings Button: "الإعدادات"
	var settings_btn := Button.new()
	settings_btn.text = "الإعدادات"
	settings_btn.custom_minimum_size = Vector2(0, 54)
	settings_btn.add_theme_font_size_override("font_size", 21)
	settings_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		_settings_panel.visible = true
	)
	vb.add_child(settings_btn)

	# Exact Quit Button: "خروج" (danger red border accent #C83232)
	var quit_btn := Button.new()
	quit_btn.text = "خروج"
	quit_btn.custom_minimum_size = Vector2(0, 50)
	quit_btn.add_theme_font_size_override("font_size", 20)
	quit_btn.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(Color(0.14, 0.04, 0.06, 0.84), ThemeHelper.COL_DANGER_RED, 10, 2))
	quit_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		get_tree().quit()
	)
	vb.add_child(quit_btn)

	var hint := Label.new()
	hint.text = "سماعات الرأس موصى بها لتجربة رعب سينمائية غامرة"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", ThemeHelper.COL_FOG_BLUE)
	hint.add_theme_font_size_override("font_size", 14)
	vb.add_child(hint)

	ThemeHelper.apply_rtl(margin)

	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.closed.connect(func(): _settings_panel.visible = false)
	cl.add_child(_settings_panel)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = ThemeHelper.COL_SHADOW_BLACK
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_fade_rect)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.9)


func _on_start_pressed() -> void:
	if _starting:
		return
	_starting = true
	AudioManager.play_sfx("horror_hit", -3.0)
	GameState.pending_continue_load = false
	GameState.reset_run(false)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.70)
	await tw.finished
	get_tree().change_scene_to_file("res://scenes/game_world.tscn")


func _on_continue_pressed() -> void:
	if _starting or not GameState.has_save_game():
		return
	_starting = true
	AudioManager.play_sfx("horror_hit", -4.0)
	GameState.pending_continue_load = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.70)
	await tw.finished
	get_tree().change_scene_to_file("res://scenes/game_world.tscn")


func _process(delta: float) -> void:
	_cam_time += delta
	if _cam:
		# Frame flooded street, neon sign, Layan, police cruiser & distant red lighthouse cleanly on left 60% of screen!
		_cam.position = Vector3(1.2 + sin(_cam_time * 0.22) * 0.9, 3.1 + cos(_cam_time * 0.18) * 0.18, 28.6 + cos(_cam_time * 0.14) * 0.8)
		_cam.look_at(Vector3(-3.8, 2.5, -18.0), Vector3.UP)
