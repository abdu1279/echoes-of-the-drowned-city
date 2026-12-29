extends Node

signal objective_changed(text: String)
signal subtitle_requested(speaker: String, text: String, duration: float)
signal clue_discovered(clue_id: String)
signal battery_changed(value: float)
signal generator_updated(pressed: Array, solved: bool)
signal floodgate_opened_signal()
signal player_damaged(new_health: int)
signal player_died()
signal hiding_changed(hiding: bool, shelter_name: String)
signal settings_changed()
signal interaction_prompt_changed(is_visible: bool, label: String, action_type: String)
signal hide_prompt_changed(is_visible: bool, label: String)
signal toast_requested(text: String, accent_col: Color)
signal chase_state_changed(active: bool)
signal save_completed()

const SETTINGS_PATH := "user://settings.cfg"
const SAVE_PATH := "user://savegame.cfg"
const TOTAL_CLUES := 3
const GENERATOR_SEQUENCE := ["cyan", "orange", "red"]

# Persistent Settings
var master_volume: float = 0.88
var music_volume: float = 0.78
var ambience_volume: float = 0.86
var sfx_volume: float = 0.92
var screen_brightness: float = 0.0   # -0.25 .. +0.30
var touch_sensitivity: float = 1.0
var graphics_quality: int = 1        # 0=منخفض, 1=متوسط, 2=عالٍ
var subtitle_scale: float = 1.0
var camera_shake: bool = true
var vibration: bool = true
var invert_y: bool = false
var show_subtitles: bool = true

# Runtime Gameplay State
var health: int = 2
var max_health: int = 2
var stamina: float = 100.0
var battery: float = 100.0
var flashlight_on: bool = true
var is_crouching: bool = false
var is_hiding: bool = false
var current_shelter_name: String = ""
var hiding_visibility: float = 0.0   # 0.0 (safe/hidden) .. 1.0 (spotted!)
var is_cutscene: bool = false
var is_modal_open: bool = false
var is_dead: bool = false
var is_ending: bool = false

var discovered_clues: Array[String] = []
var collected_batteries: Array[String] = []
var generator_pressed: Array[String] = []
var generator_solved: bool = false
var floodgate_open: bool = false
var first_sighting_done: bool = false
var chase_active: bool = false
var water_rise_level: float = 0.14   # Rises during chase!

var creature_active: bool = false
var creature_state: String = "dormant"
var danger_level: float = 0.0
var damage_flash: float = 0.0
var blackout_amount: float = 0.0
var current_objective: String = ""
var current_checkpoint: String = "intro"
var pending_continue_load: bool = false

# Run Statistics
var play_time_sec: float = 0.0
var times_hidden: int = 0
var chases_survived: int = 0
var batteries_found: int = 0
var deaths_count: int = 0

var _heal_timer: float = 0.0
var _low_bat_warned: bool = false
var _crit_bat_warned: bool = false


func _ready() -> void:
	load_settings()


func _exit_tree() -> void:
	CharacterRigHelper.clear_cache()


func _process(delta: float) -> void:
	if damage_flash > 0.0:
		damage_flash = maxf(0.0, damage_flash - delta * 1.45)
	if blackout_amount > 0.0:
		blackout_amount = maxf(0.0, blackout_amount - delta * 0.55)

	if not is_cutscene and not is_modal_open and not is_dead and not is_ending and not get_tree().paused:
		play_time_sec += delta

		# Battery drains gradually while flashlight is ON (never drains while hiding/cutscene/modal)
		if flashlight_on and not is_hiding and battery > 0.0:
			battery = maxf(0.0, battery - delta * 1.35)
			battery_changed.emit(battery)
			if battery <= 28.0 and not _low_bat_warned:
				_low_bat_warned = true
				show_toast("البطارية منخفضة", ThemeHelper.COL_WARN_ORANGE)
			if battery <= 12.0 and not _crit_bat_warned:
				_crit_bat_warned = true
				show_toast("البطارية على وشك النفاد!", ThemeHelper.COL_DANGER_RED)
			if battery <= 0.01:
				flashlight_on = false
				AudioManager.play_sfx("flashlight_click", -2.0, 0.85, 0.92)
				show_subtitle("ليان", "نفدت بطارية المصباح... عليّ العثور على بطارية بديلة فوراً!", 3.8)

		# Gradual adrenaline recovery after taking 1 hit if player survives out of danger
		if health == 1 and danger_level < 0.25:
			_heal_timer += delta
			if _heal_timer >= 24.0:
				health = max_health
				_heal_timer = 0.0
				player_damaged.emit(health)
		else:
			_heal_timer = 0.0


func reset_run(keep_deaths: bool = false) -> void:
	health = max_health
	stamina = 100.0
	battery = 100.0
	flashlight_on = true
	is_crouching = false
	is_hiding = false
	current_shelter_name = ""
	hiding_visibility = 0.0
	is_cutscene = false
	is_modal_open = false
	is_dead = false
	is_ending = false
	discovered_clues.clear()
	collected_batteries.clear()
	generator_pressed.clear()
	generator_solved = false
	floodgate_open = false
	first_sighting_done = false
	chase_active = false
	water_rise_level = 0.14
	creature_active = false
	creature_state = "dormant"
	danger_level = 0.0
	damage_flash = 0.0
	blackout_amount = 0.0
	current_checkpoint = "intro"
	_heal_timer = 0.0
	_low_bat_warned = false
	_crit_bat_warned = false
	play_time_sec = 0.0
	times_hidden = 0
	chases_survived = 0
	batteries_found = 0
	if not keep_deaths:
		deaths_count = 0
	battery_changed.emit(battery)
	set_objective(StoryData.OBJECTIVES["intro_walk"])


func add_battery(amount: float, pickup_id: String = "") -> void:
	if pickup_id != "" and not (pickup_id in collected_batteries):
		collected_batteries.append(pickup_id)
		batteries_found += 1
	battery = minf(100.0, battery + amount)
	if battery > 30.0:
		_low_bat_warned = false
	if battery > 15.0:
		_crit_bat_warned = false
	battery_changed.emit(battery)
	show_toast("البطارية +%d%%" % int(amount), ThemeHelper.COL_PUZZLE_CYAN)


func set_objective(text: String) -> void:
	current_objective = text
	objective_changed.emit(text)


func show_subtitle(speaker: String, text: String, duration: float = 4.5) -> void:
	if show_subtitles:
		subtitle_requested.emit(speaker, text, duration)


func show_toast(text: String, accent_col: Color = Color(0.212, 0.843, 0.831)) -> void:
	toast_requested.emit(text, accent_col)


func discover_clue(clue_id: String) -> bool:
	if clue_id in discovered_clues:
		return false
	discovered_clues.append(clue_id)
	clue_discovered.emit(clue_id)
	show_toast("تم العثور على دليل (%d / %d)" % [discovered_clues.size(), TOTAL_CLUES], ThemeHelper.COL_PUZZLE_CYAN)
	return true


func has_clue(clue_id: String) -> bool:
	return clue_id in discovered_clues


func press_generator_switch(color_key: String) -> String:
	# Returns "step", "solved", "wrong", or "already"
	if generator_solved:
		return "already"
	if color_key in generator_pressed:
		return "already"
	var expected_idx := generator_pressed.size()
	if expected_idx < GENERATOR_SEQUENCE.size() and GENERATOR_SEQUENCE[expected_idx] == color_key:
		generator_pressed.append(color_key)
		if generator_pressed.size() >= GENERATOR_SEQUENCE.size():
			generator_solved = true
			floodgate_open = true
			generator_updated.emit(generator_pressed, true)
			floodgate_opened_signal.emit()
			set_objective(StoryData.OBJECTIVES["enter_floodgate"])
			return "solved"
		generator_updated.emit(generator_pressed, false)
		return "step"
	else:
		# Wrong order! Short blackout + creature sound + reset switches
		generator_pressed.clear()
		blackout_amount = 1.0
		generator_updated.emit(generator_pressed, false)
		return "wrong"


func set_chase_active(active: bool) -> void:
	if chase_active == active:
		return
	chase_active = active
	chase_state_changed.emit(active)
	if active:
		set_objective(StoryData.OBJECTIVES["escape_chase"])


func apply_damage(amount: int = 1) -> void:
	if is_dead or is_ending or is_cutscene:
		return
	health = maxi(0, health - amount)
	damage_flash = 1.0
	_heal_timer = 0.0
	vibrate_ms(240)
	player_damaged.emit(health)
	if health <= 0:
		is_dead = true
		deaths_count += 1
		player_died.emit()


func set_hiding(hiding: bool, shelter_name: String = "") -> void:
	if is_hiding == hiding:
		return
	is_hiding = hiding
	current_shelter_name = shelter_name if hiding else ""
	hiding_visibility = 0.12 if hiding else 0.0
	if hiding:
		times_hidden += 1
	hiding_changed.emit(hiding, current_shelter_name)


func vibrate_ms(ms: int) -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


# === SAVE & CONTINUE SYSTEM (استكمال / احفظ تقدمك) ===
func has_save_game() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_progress(checkpoint_id: String, player_pos: Vector3, player_yaw: float) -> void:
	current_checkpoint = checkpoint_id
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "checkpoint", checkpoint_id)
	cfg.set_value("progress", "pos_x", player_pos.x)
	cfg.set_value("progress", "pos_y", player_pos.y)
	cfg.set_value("progress", "pos_z", player_pos.z)
	cfg.set_value("progress", "yaw", player_yaw)
	cfg.set_value("progress", "battery", battery)
	cfg.set_value("progress", "health", health)
	cfg.set_value("progress", "clues", discovered_clues)
	cfg.set_value("progress", "batteries", collected_batteries)
	cfg.set_value("progress", "generator_solved", generator_solved)
	cfg.set_value("progress", "floodgate_open", floodgate_open)
	cfg.set_value("progress", "first_sighting_done", first_sighting_done)
	cfg.set_value("progress", "play_time", play_time_sec)
	cfg.set_value("progress", "times_hidden", times_hidden)
	cfg.set_value("progress", "chases_survived", chases_survived)
	cfg.set_value("progress", "batteries_found", batteries_found)
	cfg.set_value("progress", "objective", current_objective)
	cfg.save(SAVE_PATH)
	save_completed.emit()
	show_toast("تم حفظ تقدمك بنجاح", ThemeHelper.COL_SAFE_ROOM)


func load_progress() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return {}
	reset_run(true)
	current_checkpoint = str(cfg.get_value("progress", "checkpoint", "rescue_station"))
	battery = clampf(float(cfg.get_value("progress", "battery", 85.0)), 15.0, 100.0)
	health = clampi(int(cfg.get_value("progress", "health", 2)), 1, 2)
	var raw_clues: Array = cfg.get_value("progress", "clues", [])
	for c in raw_clues:
		discovered_clues.append(str(c))
	var raw_bats: Array = cfg.get_value("progress", "batteries", [])
	for b in raw_bats:
		collected_batteries.append(str(b))
	generator_solved = bool(cfg.get_value("progress", "generator_solved", false))
	floodgate_open = bool(cfg.get_value("progress", "floodgate_open", false))
	first_sighting_done = bool(cfg.get_value("progress", "first_sighting_done", false))
	play_time_sec = float(cfg.get_value("progress", "play_time", 0.0))
	times_hidden = int(cfg.get_value("progress", "times_hidden", 0))
	chases_survived = int(cfg.get_value("progress", "chases_survived", 0))
	batteries_found = int(cfg.get_value("progress", "batteries_found", 0))
	current_objective = str(cfg.get_value("progress", "objective", StoryData.OBJECTIVES["explore_clues"]))
	battery_changed.emit(battery)
	return {
		"pos": Vector3(
			float(cfg.get_value("progress", "pos_x", -15.5)),
			float(cfg.get_value("progress", "pos_y", 0.45)),
			float(cfg.get_value("progress", "pos_z", 12.0))
		),
		"yaw": float(cfg.get_value("progress", "yaw", 0.0)),
		"checkpoint": current_checkpoint,
	}


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "ambience", ambience_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "brightness", screen_brightness)
	cfg.set_value("video", "graphics_quality", graphics_quality)
	cfg.set_value("video", "camera_shake", camera_shake)
	cfg.set_value("controls", "touch_sensitivity", touch_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "vibration", vibration)
	cfg.set_value("ui", "subtitle_scale", subtitle_scale)
	cfg.set_value("ui", "show_subtitles", show_subtitles)
	cfg.save(SETTINGS_PATH)
	settings_changed.emit()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		master_volume = clampf(float(cfg.get_value("audio", "master", 0.88)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music", 0.78)), 0.0, 1.0)
		ambience_volume = clampf(float(cfg.get_value("audio", "ambience", 0.86)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 0.92)), 0.0, 1.0)
		screen_brightness = clampf(float(cfg.get_value("video", "brightness", 0.0)), -0.25, 0.30)
		graphics_quality = clampi(int(cfg.get_value("video", "graphics_quality", 1)), 0, 2)
		camera_shake = bool(cfg.get_value("video", "camera_shake", true))
		touch_sensitivity = clampf(float(cfg.get_value("controls", "touch_sensitivity", 1.0)), 0.4, 2.0)
		invert_y = bool(cfg.get_value("controls", "invert_y", false))
		vibration = bool(cfg.get_value("controls", "vibration", true))
		subtitle_scale = clampf(float(cfg.get_value("ui", "subtitle_scale", 1.0)), 0.85, 1.4)
		show_subtitles = bool(cfg.get_value("ui", "show_subtitles", true))
	settings_changed.emit()


func format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]
