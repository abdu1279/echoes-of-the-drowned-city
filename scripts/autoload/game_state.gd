extends Node

signal objective_changed(text: String)
signal subtitle_requested(speaker: String, text: String, duration: float)
signal clue_discovered(clue_id: String)
signal breaker_repaired(breaker_id: String, count: int, total: int)
signal gate_unlocked_signal()
signal player_damaged(new_health: int)
signal player_died()
signal hiding_changed(hiding: bool)
signal settings_changed()
signal interaction_prompt_changed(is_visible: bool, label: String, action_type: String)
signal repair_progress_changed(active: bool, progress: float, label: String)
signal ending_triggered()
signal toast_requested(text: String)

const SETTINGS_PATH := "user://settings.cfg"
const TOTAL_BREAKERS := 3
const TOTAL_CLUES := 4
const GATE_CODE := "472"

# Persistent Settings
var master_volume: float = 0.88
var music_volume: float = 0.78
var ambience_volume: float = 0.85
var sfx_volume: float = 0.92
var touch_sensitivity: float = 1.0
var graphics_quality: int = 1  # 0=Low, 1=Medium, 2=High
var subtitle_scale: float = 1.0
var camera_shake: bool = true
var vibration: bool = true
var invert_y: bool = false
var show_subtitles: bool = true

# Runtime Gameplay State
var health: int = 2
var max_health: int = 2
var stamina: float = 100.0
var flashlight_on: bool = true
var is_crouching: bool = false
var is_hiding: bool = false
var is_cutscene: bool = false
var is_modal_open: bool = false
var is_dead: bool = false
var is_ending: bool = false

var discovered_clues: Array[String] = []
var breakers_repaired: Array[String] = []
var gate_unlocked: bool = false
var stalker_active: bool = false
var stalker_state: String = "dormant"
var danger_level: float = 0.0
var damage_flash: float = 0.0
var current_objective: String = ""

# Session Statistics
var play_time_sec: float = 0.0
var times_hidden: int = 0
var chases_survived: int = 0
var deaths_count: int = 0

var _heal_timer: float = 0.0


func _ready() -> void:
	load_settings()


func _process(delta: float) -> void:
	if damage_flash > 0.0:
		damage_flash = maxf(0.0, damage_flash - delta * 1.4)

	if not is_cutscene and not is_modal_open and not is_dead and not is_ending and not get_tree().paused:
		play_time_sec += delta
		# Gradual recovery if player survives out of danger after taking 1 hit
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
	flashlight_on = true
	is_crouching = false
	is_hiding = false
	is_cutscene = false
	is_modal_open = false
	is_dead = false
	is_ending = false
	discovered_clues.clear()
	breakers_repaired.clear()
	gate_unlocked = false
	stalker_active = false
	stalker_state = "dormant"
	danger_level = 0.0
	damage_flash = 0.0
	_heal_timer = 0.0
	play_time_sec = 0.0
	times_hidden = 0
	chases_survived = 0
	if not keep_deaths:
		deaths_count = 0
	set_objective(StoryData.OBJECTIVES["explore_radio"])


func set_objective(text: String) -> void:
	current_objective = text
	objective_changed.emit(text)


func show_subtitle(speaker: String, text: String, duration: float = 4.5) -> void:
	if show_subtitles:
		subtitle_requested.emit(speaker, text, duration)


func show_toast(text: String) -> void:
	toast_requested.emit(text)


func discover_clue(clue_id: String) -> bool:
	if clue_id in discovered_clues:
		return false
	discovered_clues.append(clue_id)
	clue_discovered.emit(clue_id)
	return true


func has_clue(clue_id: String) -> bool:
	return clue_id in discovered_clues


func repair_breaker(breaker_id: String) -> bool:
	if breaker_id in breakers_repaired:
		return false
	breakers_repaired.append(breaker_id)
	var count := breakers_repaired.size()
	breaker_repaired.emit(breaker_id, count, TOTAL_BREAKERS)
	if count >= TOTAL_BREAKERS:
		set_objective(StoryData.OBJECTIVES["open_gate"])
	else:
		set_objective(StoryData.OBJECTIVES["repair_breakers"] % [count, TOTAL_BREAKERS])
	return true


func is_breaker_repaired(breaker_id: String) -> bool:
	return breaker_id in breakers_repaired


func unlock_gate() -> void:
	if gate_unlocked:
		return
	gate_unlocked = true
	gate_unlocked_signal.emit()
	set_objective(StoryData.OBJECTIVES["escape_boat"])


func apply_damage(amount: int = 1) -> void:
	if is_dead or is_ending or is_cutscene:
		return
	health = maxi(0, health - amount)
	damage_flash = 1.0
	_heal_timer = 0.0
	vibrate_ms(220)
	player_damaged.emit(health)
	if health <= 0:
		is_dead = true
		deaths_count += 1
		player_died.emit()


func set_hiding(hiding: bool) -> void:
	if is_hiding == hiding:
		return
	is_hiding = hiding
	if hiding:
		times_hidden += 1
	hiding_changed.emit(hiding)


func vibrate_ms(ms: int) -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "ambience", ambience_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("controls", "touch_sensitivity", touch_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "vibration", vibration)
	cfg.set_value("video", "graphics_quality", graphics_quality)
	cfg.set_value("video", "camera_shake", camera_shake)
	cfg.set_value("ui", "subtitle_scale", subtitle_scale)
	cfg.set_value("ui", "show_subtitles", show_subtitles)
	cfg.save(SETTINGS_PATH)
	settings_changed.emit()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		master_volume = clampf(float(cfg.get_value("audio", "master", 0.88)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music", 0.78)), 0.0, 1.0)
		ambience_volume = clampf(float(cfg.get_value("audio", "ambience", 0.85)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 0.92)), 0.0, 1.0)
		touch_sensitivity = clampf(float(cfg.get_value("controls", "touch_sensitivity", 1.0)), 0.4, 2.0)
		invert_y = bool(cfg.get_value("controls", "invert_y", false))
		vibration = bool(cfg.get_value("controls", "vibration", true))
		graphics_quality = clampi(int(cfg.get_value("video", "graphics_quality", 1)), 0, 2)
		camera_shake = bool(cfg.get_value("video", "camera_shake", true))
		subtitle_scale = clampf(float(cfg.get_value("ui", "subtitle_scale", 1.0)), 0.85, 1.4)
		show_subtitles = bool(cfg.get_value("ui", "show_subtitles", true))
	settings_changed.emit()


func format_arabic_time(seconds: float) -> String:
	var total := int(seconds)
	var mins := total / 60
	var secs := total % 60
	return "%02d:%02d" % [mins, secs]
