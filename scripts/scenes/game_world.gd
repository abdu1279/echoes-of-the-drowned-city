extends Node3D

var world: FloodedCityWorld
var player: PlayerController
var stalker: StalkerAI
var hud: GameHUD
var cutscene_cam: Camera3D

var _intro_skipped: bool = false
var _ending_started: bool = false
var _cutscene_t: float = 0.0
var _active_cutscene: String = ""


func _ready() -> void:
	get_tree().paused = false
	GameState.reset_run(true)

	# 1. Build Flooded Coastal City
	world = FloodedCityWorld.new()
	add_child(world)
	world.build_world(false)

	# 2. Spawn Protagonist Tariq on Arrival Pier facing the Flooded Avenue & Lighthouse
	player = PlayerController.new()
	player.position = Vector3(0.0, 0.55, 31.8)
	player.yaw = 0.0
	add_child(player)

	# 3. Spawn The Drowned Stalker lurking in the fog
	stalker = StalkerAI.new()
	add_child(stalker)
	stalker.setup(world, player)

	# 4. Build Arabic RTL HUD & Touch Controls
	hud = GameHUD.new()
	add_child(hud)
	player.connect_touch_controls(hud.touch_controls)

	# 5. Dedicated Cutscene Camera for Intro & Climax Ending
	cutscene_cam = Camera3D.new()
	cutscene_cam.fov = 60.0
	cutscene_cam.near = 0.08
	cutscene_cam.far = 180.0
	add_child(cutscene_cam)

	_connect_events()
	AudioManager.start_ambience("gameplay")
	_start_intro_cutscene()


func _connect_events() -> void:
	player.clue_interacted.connect(_on_clue_interacted)
	player.breaker_completed.connect(_on_breaker_completed)
	player.gate_terminal_interacted.connect(_on_gate_terminal_interacted)
	player.escape_boat_interacted.connect(_on_escape_boat_interacted)
	hud.keypad_unlocked.connect(_on_gate_unlocked)
	hud.skip_intro_requested.connect(_skip_intro)
	hud.restart_requested.connect(func(): get_tree().change_scene_to_file("res://scenes/game_world.tscn"))
	hud.main_menu_requested.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	GameState.settings_changed.connect(func(): world.apply_graphics_quality(GameState.graphics_quality))


func _start_intro_cutscene() -> void:
	GameState.is_cutscene = true
	_active_cutscene = "intro"
	_cutscene_t = 0.0
	_intro_skipped = false
	cutscene_cam.make_current()
	hud.set_cutscene_mode(true, true)
	hud.fade_from_black(1.3)
	player.play_anim("LayToIdle", true)
	AudioManager.play_thunder()

	# Sequence Layla's urgent Arabic radio transmission
	for line in StoryData.INTRO_SUBTITLES:
		if _intro_skipped:
			break
		GameState.show_subtitle(line["speaker"], line["text"], line["duration"])
		await get_tree().create_timer(line["duration"] - 0.15).timeout
		if _intro_skipped:
			break

	if not _intro_skipped:
		_finish_intro()


func _skip_intro() -> void:
	if _active_cutscene != "intro":
		return
	_intro_skipped = true
	_finish_intro()


func _finish_intro() -> void:
	if _active_cutscene != "intro":
		return
	_active_cutscene = ""
	GameState.is_cutscene = false
	hud.set_cutscene_mode(false, false)
	player.camera.make_current()
	player.play_anim("Idle_Torch")
	GameState.set_objective(StoryData.OBJECTIVES["explore_radio"])
	GameState.show_toast("استخدم العصا اليسرى للحركة والجانب الأيمن لتحريك الكاميرا")


func _on_clue_interacted(clue_id: String) -> void:
	var is_new := GameState.discover_clue(clue_id)
	hud.open_journal(clue_id)
	if is_new:
		var info: Dictionary = StoryData.CLUES[clue_id]
		GameState.show_toast("★ دليل جديد في المذكّرات: " + info["title"])
		if clue_id == "radio_distress":
			GameState.set_objective(StoryData.OBJECTIVES["repair_breakers"] % [GameState.breakers_repaired.size(), GameState.TOTAL_BREAKERS])
		elif clue_id == "watchman_log":
			GameState.show_subtitle("طارق", "الرقم الأول هو 4... ويجب أن أطفئ مصباحي إذا اقترب ذلك المخلوق.", 4.2)
		elif clue_id == "pumping_report":
			GameState.show_subtitle("طارق", "الرقم الثاني هو 7... وضوء المنارة هو الشيء الوحيد الذي يوقفه.", 4.2)
		elif clue_id == "layla_note":
			GameState.show_subtitle("طارق", "الرقم الثالث هو 2! ليلى في قمة المنارة... سأفتح البوابة وأصل إلى القارب!", 4.5)


func _on_breaker_completed(breaker_id: String) -> void:
	if not GameState.repair_breaker(breaker_id):
		return
	var count := GameState.breakers_repaired.size()
	world.power_on_district(count)
	stalker.escalate_difficulty(count)
	GameState.show_toast("⚡ عاد التيار الكهربائي (%d / %d)" % [count, GameState.TOTAL_BREAKERS])

	if StoryData.BREAKER_EVENTS.has(count):
		var ev: Dictionary = StoryData.BREAKER_EVENTS[count]
		GameState.show_subtitle(ev["speaker"], ev["text"], 4.8)

	# Escalating Survival Horror Director!
	if count == 1:
		AudioManager.play_thunder()
		stalker.awaken(player.global_position)
	elif count == 2:
		stalker.alert_to_position(player.global_position)
	elif count >= GameState.TOTAL_BREAKERS:
		AudioManager.play_thunder()
		stalker.alert_to_position(Vector3(0.0, 0.2, -9.0))


func _on_gate_terminal_interacted() -> void:
	if GameState.gate_unlocked:
		return
	if GameState.breakers_repaired.size() < GameState.TOTAL_BREAKERS:
		AudioManager.play_sfx("door_lock", 0.0)
		var rem := GameState.TOTAL_BREAKERS - GameState.breakers_repaired.size()
		GameState.show_subtitle("طارق", "لوحة التحكم مطفأة! لا يزال هناك %d قواطع كهربائية تحتاج إلى إعادة تشغيل." % rem, 4.0)
		return
	hud.open_keypad()


func _on_gate_unlocked() -> void:
	GameState.unlock_gate()
	world.open_seawall_gate()
	AudioManager.play_door()
	AudioManager.play_siren()
	AudioManager.play_thunder()
	player.add_camera_shake(0.55)
	GameState.show_toast("⚠ بوابة المنارة مفتوحة — اركض إلى قارب النجاة!")
	GameState.show_subtitle("ليلى (عبر اللاسلكي)", "البوابة فُتحت يا طارق! إنه يلاحقك! اركض نحو قارب النجاة الآن!", 4.8)
	# Launch thrilling climax final chase down the Lighthouse Pier!
	stalker.start_final_chase()


func _on_escape_boat_interacted() -> void:
	if _ending_started or not GameState.gate_unlocked:
		return
	_ending_started = true
	GameState.is_ending = true
	GameState.is_cutscene = true
	_active_cutscene = "ending"
	_cutscene_t = 0.0

	hud.set_cutscene_mode(true, false)
	cutscene_cam.make_current()
	AudioManager.play_sfx("circuit_breaker", 0.5)
	AudioManager.play_siren()

	# Place Tariq aboard the escaping boat & freeze the Drowned Stalker at the pier edge under the Lighthouse Beacon!
	player.visible = false
	stalker.freeze_at_pier_edge_for_ending()
	world.start_boat_departure()
	GameState.danger_level = 0.15

	# Play all 4 cinematic Arabic ending subtitles while camera tracks back toward pier & lighthouse!
	for line in StoryData.ENDING_SUBTITLES:
		GameState.show_subtitle(line["speaker"], line["text"], line["duration"])
		await get_tree().create_timer(line["duration"] + 0.15).timeout

	hud.fade_to_black(1.1)
	await get_tree().create_timer(1.2).timeout
	hud.show_ending_summary()


func _process(delta: float) -> void:
	if _active_cutscene == "intro":
		_cutscene_t += delta
		var p := clampf(_cutscene_t / 14.0, 0.0, 1.0)
		var ease_p := smoothstep(0.0, 1.0, p)
		# Sweep dramatically from storm-swept harbor water up behind Tariq facing the towering city & lighthouse
		var start_pos := Vector3(-7.5, 4.6, 37.5)
		var end_pos := Vector3(0.7, 2.0, 34.8)
		cutscene_cam.position = start_pos.lerp(end_pos, ease_p)
		var look_start := Vector3(0.0, 3.8, -14.0)
		var look_end := Vector3(0.0, 1.5, 18.0)
		cutscene_cam.look_at(look_start.lerp(look_end, ease_p), Vector3.UP)

	elif _active_cutscene == "ending":
		_cutscene_t += delta
		var boat_pos := world.escape_boat_root.global_position
		# Camera rides slightly behind the departing escape boat looking back at the Stalker stopped by the Lighthouse Beacon, then tilts up toward Layla's SOS lantern!
		cutscene_cam.position = boat_pos + Vector3(2.8, 2.2, -3.5)
		var focus_stalker := Vector3(0.0, 1.8, -42.0)
		var focus_lighthouse_top := Vector3(-9.0, 24.0, -34.0)
		var tilt := smoothstep(6.5, 13.5, _cutscene_t)
		cutscene_cam.look_at(focus_stalker.lerp(focus_lighthouse_top, tilt), Vector3.UP)
