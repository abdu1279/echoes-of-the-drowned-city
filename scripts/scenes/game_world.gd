extends Node3D

var world: FloodedCityWorld
var player: PlayerController
var stalker: StalkerAI
var hud: GameHUD
var cutscene_cam: Camera3D

var _intro_active: bool = false
var _intro_idx: int = 0
var _intro_timer: float = 0.0
var _intro_rumble_pending: bool = false
var _chase_triggered: bool = false
var _ending_started: bool = false
var _climax_t: float = 0.0


func _ready() -> void:
	get_tree().paused = false

	# Check if launching from "استكمال" (Continue saved progress) or fresh "ابدأ اللعبة"
	var loaded_save: Dictionary = {}
	if GameState.pending_continue_load and GameState.has_save_game():
		GameState.pending_continue_load = false
		loaded_save = GameState.load_progress()
	else:
		GameState.pending_continue_load = false
		GameState.reset_run(true)

	# 1. Build V2 Flooded Coastal City World
	world = FloodedCityWorld.new()
	add_child(world)
	world.build_world(false)

	# 2. Spawn Female Rescue Diver Layan on Arrival Causeway facing Flooded Street & Red Lighthouse
	player = PlayerController.new()
	if not loaded_save.is_empty():
		player.position = loaded_save["pos"]
		player.yaw = float(loaded_save["yaw"])
	else:
		player.position = Vector3(0.0, 0.22, 29.5)
		player.yaw = 0.0
	add_child(player)
	player.camera.make_current()

	# 3. Spawn Al-Ghariq (الغارق)
	stalker = StalkerAI.new()
	add_child(stalker)
	stalker.setup(world, player)

	# 4. Build Arabic RTL HUD & Touch Controls
	hud = GameHUD.new()
	add_child(hud)
	player.connect_touch_controls(hud.touch_controls)

	# 5. Climax Cinematic Camera (for Ending Reveal beneath the Lighthouse!)
	cutscene_cam = Camera3D.new()
	cutscene_cam.fov = 58.0
	cutscene_cam.near = 0.08
	cutscene_cam.far = 180.0
	add_child(cutscene_cam)

	# Restore saved world state if continuing
	if not loaded_save.is_empty():
		if GameState.generator_solved:
			world.update_generator_visuals(GameState.GENERATOR_SEQUENCE, true)
		if GameState.floodgate_open:
			world.open_floodgate()
		_chase_triggered = GameState.first_sighting_done and player.position.z < -22.0

	_connect_events()
	AudioManager.start_ambience("gameplay")
	hud.fade_from_black(1.1)

	if loaded_save.is_empty():
		_start_playable_intro()
	else:
		GameState.set_objective(GameState.current_objective)
		GameState.show_toast("تم استكمال رحلتك من آخر نقطة حفظ", ThemeHelper.COL_SAFE_ROOM)


func _connect_events() -> void:
	player.clue_interacted.connect(_on_clue_interacted)
	player.save_station_interacted.connect(_on_save_station_interacted)
	player.generator_switch_interacted.connect(_on_generator_switch_interacted)
	player.lighthouse_radio_interacted.connect(_on_lighthouse_radio_interacted)
	player.entered_hiding.connect(_on_player_entered_hiding)
	stalker.hiding_danger_passed.connect(_on_hiding_danger_passed)
	hud.restart_requested.connect(_on_restart_requested)
	hud.main_menu_requested.connect(_on_main_menu_requested)
	GameState.settings_changed.connect(_on_settings_changed)


func _on_settings_changed() -> void:
	world.apply_graphics_quality(GameState.graphics_quality)
	world.apply_brightness(GameState.screen_brightness)


func _on_restart_requested() -> void:
	GameState.pending_continue_load = false
	get_tree().change_scene_to_file("res://scenes/game_world.tscn")


func _on_main_menu_requested() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _start_playable_intro() -> void:
	# Stage 2: Short PLAYABLE introduction! Layan walks immediately through rain & flooded street while receiving Salem's broken radio distress!
	_intro_active = true
	_intro_idx = 0
	GameState.is_cutscene = false
	GameState.set_objective(StoryData.OBJECTIVES["intro_walk"])

	# Opening thunder clap + camera shake
	world.trigger_lightning_flash()
	player.add_camera_shake(0.55)
	AudioManager.play_radio_static(-5.0)
	_play_intro_line(0)


func _play_intro_line(idx: int) -> void:
	if idx >= StoryData.INTRO_SUBTITLES.size():
		_intro_active = false
		if GameState.discovered_clues.size() < GameState.TOTAL_CLUES and not GameState.generator_solved:
			GameState.set_objective(StoryData.OBJECTIVES["explore_clues"] % GameState.discovered_clues.size())
		return
	var line: Dictionary = StoryData.INTRO_SUBTITLES[idx]
	if idx < 2:
		AudioManager.play_radio_static(-8.0)
	GameState.show_subtitle(line["speaker"], line["text"], line["duration"])
	_intro_timer = float(line["duration"]) - 0.12
	_intro_rumble_pending = (idx == 1)


func _on_clue_interacted(clue_id: String) -> void:
	var is_new := GameState.discover_clue(clue_id)
	hud.open_journal(clue_id)
	if is_new:
		match clue_id:
			"salem_radio":
				AudioManager.play_radio_static(-6.0)
				GameState.show_subtitle("ليان", "هذا جهاز سالم! ترك خريطته الممزّقة هنا... يجب أن أجدها لأعرف ترتيب مفاتيح المولّد.", 4.6)
			"torn_map":
				GameState.show_subtitle("ليان", "وجدتُ الخريطة! ترتيب مفاتيح المولّد واضح: السماوي أولاً، ثم البرتقالي، ثم الأحمر!", 4.8)
			"wall_warning":
				AudioManager.play_monster_sound(false, 19.0)
				GameState.show_subtitle("ليان", "«لا تنظر خلفك»... تحذير عن «الغارق»! إذا طاردني يجب أن أختبئ فوراً وأبقى ساكنة.", 4.8)

		if not GameState.generator_solved:
			if GameState.has_clue("torn_map") or GameState.discovered_clues.size() >= GameState.TOTAL_CLUES:
				GameState.set_objective(StoryData.OBJECTIVES["solve_generator"])
			else:
				GameState.set_objective(StoryData.OBJECTIVES["explore_clues"] % GameState.discovered_clues.size())


func _on_save_station_interacted(station_id: String) -> void:
	GameState.save_progress(station_id, player.global_position, player.yaw)


func _on_generator_switch_interacted(switch_color: String) -> void:
	var res := GameState.press_generator_switch(switch_color)
	world.update_generator_visuals(GameState.generator_pressed, GameState.generator_solved)

	match res:
		"step":
			AudioManager.play_sfx("circuit_breaker", 0.5)
			GameState.vibrate_ms(65)
			var step_num := GameState.generator_pressed.size()
			GameState.show_toast("تم تفعيل المفتاح بنجاح (%d / 3)" % step_num, ThemeHelper.COL_PUZZLE_CYAN)
		"wrong":
			# Short blackout + electric spark + terrifying distant creature roar + reset switches!
			AudioManager.play_sfx("electric_buzz", 1.0)
			AudioManager.play_monster_sound(true, 10.0)
			player.add_camera_shake(0.85)
			GameState.vibrate_ms(180)
			GameState.show_toast("ترتيب خاطئ! انقطاع كهربائي مؤقت...", ThemeHelper.COL_DANGER_RED)
			GameState.show_subtitle("ليان", "تباً! الترتيب خاطئ وانقطع التيار... لقد سمعني ذلك الشيء! عليّ مراجعة خريطة سالم (السماوي ← البرتقالي ← الأحمر).", 5.2)
		"solved":
			# Power restored + Floodgate opens + Auto-save!
			AudioManager.play_sfx("circuit_breaker", 2.0)
			AudioManager.play_metal_door()
			AudioManager.play_thunder()
			player.add_camera_shake(0.65)
			GameState.vibrate_ms(140)
			world.open_floodgate()
			GameState.show_toast("عادت الطاقة! تم فتح بوابة الفيضان", ThemeHelper.COL_PUZZLE_CYAN)
			GameState.show_subtitle("ليان", "نجحتُ! بوابة الفيضان فُتحت... الطريق نحو المنارة مفتوح الآن، لكن الضباب كثيف جداً بالداخل.", 4.8)
			GameState.save_progress("floodgate_open", player.global_position, player.yaw)


func _on_player_entered_hiding(spot: Interactable) -> void:
	GameState.show_toast("لا تصدر صوتًا — مختبئة داخل " + spot.shelter_name, ThemeHelper.COL_SAFE_ROOM)
	if GameState.chase_active:
		GameState.show_subtitle("ليان", "ابقَي ساكنة... لا تتحركي ولا تشغّلي المصباح حتى يمرّ «الغارق»...", 4.2)


func _on_hiding_danger_passed() -> void:
	GameState.set_objective(StoryData.OBJECTIVES["reach_lighthouse"])
	GameState.show_toast("ابتعد «الغارق» — يمكنكِ الخروج والتسلّل نحو المنارة!", ThemeHelper.COL_SAFE_ROOM)
	GameState.show_subtitle("ليان", "لقد ابتعد... سأخرج بصمت وأصل إلى غرفة اللاسلكي في المنارة الآن!", 4.2)


func _on_lighthouse_radio_interacted() -> void:
	if _ending_started:
		return
	_ending_started = true
	_climax_t = 0.0
	GameState.is_ending = true
	GameState.is_cutscene = true
	GameState.set_chase_active(false)
	GameState.danger_level = 0.35

	# Stage 9: Climax Reveal in Lighthouse Radio Room + Submerged Al-Ghariq beneath Lighthouse!
	hud.set_cutscene_mode(true)
	cutscene_cam.make_current()
	AudioManager.play_radio_static(-3.0)
	AudioManager.play_siren()
	world.set_lighthouse_ending_color(true)

	# Position Layan beside the console looking out the North observation window toward the submerged abyss
	player.global_position = Vector3(1.1, 0.48, -55.4)
	player.yaw = 0.0
	player.rig_root.rotation.y = PI
	player.play_anim("Idle")

	# Play Salem's chilling radio lines ("below the city!")
	for i in range(StoryData.ENDING_SUBTITLES.size()):
		var line: Dictionary = StoryData.ENDING_SUBTITLES[i]
		GameState.show_subtitle(line["speaker"], line["text"], line["duration"])
		if i == 2:
			# Cue the submerged creature reveal under pale #D9F3FF ending spotlight!
			world.enable_ending_spotlight(true)
			world.trigger_lightning_flash()
			stalker.stage_submerged_climax_reveal()
			AudioManager.play_monster_sound(true, 4.0)
			AudioManager.play_hit_stinger()
			GameState.danger_level = 0.92
		await get_tree().create_timer(float(line["duration"]) + 0.1).timeout

	hud.fade_to_black(1.3)
	await get_tree().create_timer(1.4).timeout
	hud.show_ending_screen()


func _process(delta: float) -> void:
	if GameState.is_dead or GameState.is_modal_open:
		return

	# Delta-driven playable intro subtitle & lightning cue (zero leaked SceneTreeTimers!)
	if _intro_active and not GameState.is_ending:
		_intro_timer -= delta
		if _intro_rumble_pending and _intro_timer <= 2.8:
			_intro_rumble_pending = false
			AudioManager.play_monster_sound(false, 22.0)
			world.trigger_lightning_flash()
			player.add_camera_shake(0.45)
		if _intro_timer <= 0.0:
			_intro_idx += 1
			_play_intro_line(_intro_idx)

	# Trigger Stage 6: First Creature Encounter behind fog & rain once Layan steps past the Floodgate!
	if GameState.floodgate_open and not GameState.first_sighting_done and player.global_position.z < -13.6:
		GameState.first_sighting_done = true
		world.trigger_lightning_flash()
		player.add_camera_shake(0.55)
		player.play_anim("Hit_Knockback", true)
		stalker.trigger_first_sighting()
		GameState.show_subtitle("ليان", "ما هذا الشيء في الضباب؟! عيناه حمراوان... إنه «الغارق»!!", 4.2)

	# Trigger Stage 7: Red-Alarm Rising-Water Chase Sequence in the Narrow Flooded Corridor!
	if GameState.first_sighting_done and not _chase_triggered and player.global_position.z < -20.8:
		_chase_triggered = true
		GameState.set_chase_active(true)
		stalker.start_corridor_chase()
		AudioManager.play_siren()
		GameState.show_toast("اهرب! لا تنظر خلفك!", ThemeHelper.COL_DANGER_RED)
		GameState.show_subtitle("ليان", "المياه ترتفع والإنذار يعمل! إنه خلفي... عليّ الركض أو الاختباء داخل سيارة الإسعاف أو النفق!", 4.8)

	# Reaching the Lighthouse Radio Room doorway transitions objective smoothly to inspecting Salem's Radio Console!
	if GameState.floodgate_open and not _ending_started and player.global_position.z < -48.5:
		if GameState.current_objective != StoryData.OBJECTIVES["reach_lighthouse"]:
			GameState.set_objective(StoryData.OBJECTIVES["reach_lighthouse"])
		if GameState.chase_active:
			GameState.set_chase_active(false)
			stalker.state = "patrol"

	# Climax Ending Cinematic Camera Choreography
	if _ending_started:
		_climax_t += delta
		if _climax_t < 8.6:
			# Inside Radio Room: push smoothly behind Layan & the glowing cyan telemetry console toward the dark window
			var p := smoothstep(0.0, 1.0, clampf(_climax_t / 8.5, 0.0, 1.0))
			cutscene_cam.position = Vector3(-1.8, 2.0, -51.6).lerp(Vector3(0.0, 2.4, -56.4), p)
			cutscene_cam.look_at(Vector3(0.0, 1.4, -55.0).lerp(Vector3(0.0, 0.5, -62.2), p), Vector3.UP)
		else:
			# Dramatic reveal right outside Lighthouse balcony looking down at Al-Ghariq rising from the flooded depths!
			var p2 := smoothstep(0.0, 1.0, clampf((_climax_t - 8.6) / 6.0, 0.0, 1.0))
			cutscene_cam.position = Vector3(0.0, 3.2, -56.8).lerp(Vector3(1.8, 2.3, -58.2), p2)
			cutscene_cam.look_at(Vector3(0.0, 1.35, -62.2), Vector3.UP)
