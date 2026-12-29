extends Node

var _streams: Dictionary = {}
var _rain_player: AudioStreamPlayer
var _ocean_player: AudioStreamPlayer
var _explore_music_player: AudioStreamPlayer
var _horror_drone_player: AudioStreamPlayer
var _chase_music_player: AudioStreamPlayer
var _underwater_player: AudioStreamPlayer
var _heartbeat_player: AudioStreamPlayer
var _breathing_player: AudioStreamPlayer
var _alarm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _current_mode: String = "menu"
var _last_step_time: float = 0.0

const STREAM_PATHS := {
	"rain_loop": "res://assets/audio/rain_loop.ogg",
	"ocean_waves": "res://assets/audio/ocean_waves.ogg",
	"explore_music": "res://assets/audio/explore_music.ogg",
	"horror_ambience": "res://assets/audio/horror_ambience.ogg",
	"chase_ambience": "res://assets/audio/chase_ambience.ogg",
	"underwater_rumble": "res://assets/audio/underwater_rumble.ogg",
	"water_bubbles": "res://assets/audio/water_bubbles.ogg",
	"radio_static": "res://assets/audio/radio_static.ogg",
	"alarm_klaxon": "res://assets/audio/alarm_klaxon.ogg",
	"metal_door": "res://assets/audio/metal_door.ogg",
	"switch_toggle": "res://assets/audio/switch_toggle.ogg",
	"thunder": "res://assets/audio/thunder.ogg",
	"storm_siren": "res://assets/audio/storm_siren.ogg",
	"heartbeat": "res://assets/audio/heartbeat.ogg",
	"water_footsteps": "res://assets/audio/water_footsteps.ogg",
	"water_footsteps_2": "res://assets/audio/water_footsteps_2.ogg",
	"zombie_moan": "res://assets/audio/zombie_moan.ogg",
	"zombie_moan_2": "res://assets/audio/zombie_moan_2.ogg",
	"horror_scream": "res://assets/audio/horror_scream.ogg",
	"horror_breathing": "res://assets/audio/horror_breathing.ogg",
	"horror_hit": "res://assets/audio/horror_hit.ogg",
	"horror_hit_2": "res://assets/audio/horror_hit_2.ogg",
	"door_creak": "res://assets/audio/door_creak.ogg",
	"door_lock": "res://assets/audio/door_lock.ogg",
	"flashlight_click": "res://assets/audio/flashlight_click.ogg",
	"circuit_breaker": "res://assets/audio/circuit_breaker.ogg",
	"electric_buzz": "res://assets/audio/electric_buzz.ogg",
}

const LOOP_KEYS := [
	"rain_loop", "ocean_waves", "explore_music", "horror_ambience",
	"chase_ambience", "underwater_rumble", "heartbeat", "horror_breathing", "alarm_klaxon"
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_streams()
	_setup_players()
	GameState.settings_changed.connect(_apply_volumes)
	_apply_volumes()


func _exit_tree() -> void:
	for p in [
		_rain_player, _ocean_player, _underwater_player,
		_explore_music_player, _horror_drone_player, _chase_music_player,
		_heartbeat_player, _breathing_player, _alarm_player
	]:
		if p:
			p.stop()
			p.stream = null
	for sfx in _sfx_pool:
		if sfx:
			sfx.stop()
			sfx.stream = null
	_sfx_pool.clear()
	_streams.clear()


func _load_streams() -> void:
	for key in STREAM_PATHS:
		var path: String = STREAM_PATHS[key]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream:
				if stream is AudioStreamOggVorbis:
					stream.loop = key in LOOP_KEYS
				_streams[key] = stream


func _make_loop_player(bus_name: String, stream_key: String, initial_db: float = -45.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.volume_db = initial_db
	if _streams.has(stream_key):
		p.stream = _streams[stream_key]
	add_child(p)
	return p


func _setup_players() -> void:
	_rain_player = _make_loop_player("Ambience", "rain_loop", -10.0)
	_ocean_player = _make_loop_player("Ambience", "ocean_waves", -13.0)
	_underwater_player = _make_loop_player("Ambience", "underwater_rumble", -46.0)
	_explore_music_player = _make_loop_player("Music", "explore_music", -12.0)
	_horror_drone_player = _make_loop_player("Music", "horror_ambience", -22.0)
	_chase_music_player = _make_loop_player("Music", "chase_ambience", -48.0)
	_heartbeat_player = _make_loop_player("SFX", "heartbeat", -48.0)
	_breathing_player = _make_loop_player("SFX", "horror_breathing", -48.0)
	_alarm_player = _make_loop_player("SFX", "alarm_klaxon", -48.0)

	for i in range(12):
		var sfx := AudioStreamPlayer.new()
		sfx.bus = "SFX"
		add_child(sfx)
		_sfx_pool.append(sfx)


func _apply_volumes() -> void:
	_set_bus_linear("Master", GameState.master_volume)
	_set_bus_linear("Music", GameState.music_volume)
	_set_bus_linear("Ambience", GameState.ambience_volume)
	_set_bus_linear("SFX", GameState.sfx_volume)


func _set_bus_linear(bus_name: String, val: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	if val <= 0.01:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(val))


func start_ambience(mode: String = "gameplay") -> void:
	_current_mode = mode
	for p in [
		_rain_player, _ocean_player, _underwater_player,
		_explore_music_player, _horror_drone_player, _chase_music_player,
		_heartbeat_player, _breathing_player, _alarm_player
	]:
		if p and p.stream and not p.playing:
			p.play()


func _process(delta: float) -> void:
	if not _rain_player:
		return
	var in_menu := (_current_mode == "menu")
	var danger := 0.0 if in_menu else GameState.danger_level
	var hiding := false if in_menu else GameState.is_hiding
	var chasing := false if in_menu else (GameState.chase_active or GameState.creature_state in ["chase", "final_chase"])

	var rain_target := -10.5 if not hiding else -19.0
	var ocean_target := -14.0 if not hiding else -22.0
	var underwater_target := lerpf(-46.0, -10.5, clampf(danger * 1.15, 0.0, 1.0)) if not in_menu else -46.0
	var explore_target := -13.5 if (in_menu or danger < 0.25) else -36.0
	var drone_target := lerpf(-24.0, -10.0, smoothstep(0.15, 0.65, danger)) if not in_menu else -20.0
	var chase_target := -4.5 if chasing else lerpf(-48.0, -8.0, smoothstep(0.45, 0.90, danger))
	var alarm_target := -13.0 if (GameState.chase_active and not hiding and not GameState.is_ending) else -48.0
	var heart_target := lerpf(-48.0, -3.5, smoothstep(0.20, 0.85, danger))
	if hiding:
		heart_target = maxf(heart_target, lerpf(-18.0, -2.5, danger))
	var breath_target := -10.5 if hiding else (-18.5 if GameState.stamina < 28.0 and not in_menu else -48.0)

	_rain_player.volume_db = move_toward(_rain_player.volume_db, rain_target, delta * 18.0)
	_ocean_player.volume_db = move_toward(_ocean_player.volume_db, ocean_target, delta * 18.0)
	_underwater_player.volume_db = move_toward(_underwater_player.volume_db, underwater_target, delta * 20.0)
	_explore_music_player.volume_db = move_toward(_explore_music_player.volume_db, explore_target, delta * 16.0)
	_horror_drone_player.volume_db = move_toward(_horror_drone_player.volume_db, drone_target, delta * 18.0)
	_chase_music_player.volume_db = move_toward(_chase_music_player.volume_db, chase_target, delta * 26.0)
	_alarm_player.volume_db = move_toward(_alarm_player.volume_db, alarm_target, delta * 24.0)
	_heartbeat_player.volume_db = move_toward(_heartbeat_player.volume_db, heart_target, delta * 26.0)
	_heartbeat_player.pitch_scale = lerpf(0.92, 1.50, danger)
	_breathing_player.volume_db = move_toward(_breathing_player.volume_db, breath_target, delta * 20.0)


func play_sfx(key: String, volume_db: float = 0.0, pitch_min: float = 0.96, pitch_max: float = 1.04) -> void:
	if not _streams.has(key):
		return
	var p := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.stop()
	p.stream = _streams[key]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()


func play_footstep(is_sprinting: bool, is_crouching: bool) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var min_gap := 0.29 if is_sprinting else (0.60 if is_crouching else 0.43)
	if now - _last_step_time < min_gap:
		return
	_last_step_time = now
	var key := "water_footsteps"
	if _streams.has("water_footsteps_2") and randf() > 0.5:
		key = "water_footsteps_2"
	var vol := -5.5 if is_sprinting else (-18.5 if is_crouching else -11.0)
	play_sfx(key, vol, 0.85, 1.18)


func play_monster_sound(aggressive: bool = false, distance: float = 10.0) -> void:
	var atten := clampf(-distance * 0.60, -24.0, 2.5)
	if aggressive:
		play_sfx("horror_scream", atten + 1.5, 0.72, 0.88)
		play_sfx("water_bubbles", atten - 3.0, 0.70, 0.90)
	else:
		var key := "zombie_moan"
		if _streams.has("zombie_moan_2") and randf() > 0.5:
			key = "zombie_moan_2"
		play_sfx(key, atten - 1.5, 0.68, 0.90)
		play_sfx("water_bubbles", atten - 5.0, 0.75, 0.95)


func play_radio_static(vol_db: float = -7.0) -> void:
	play_sfx("radio_static", vol_db, 0.92, 1.08)


func play_metal_door() -> void:
	play_sfx("metal_door", -2.5, 0.88, 1.02)


func play_switch() -> void:
	play_sfx("switch_toggle", -1.5, 0.94, 1.08)


func play_thunder() -> void:
	play_sfx("thunder", -4.0, 0.84, 1.04)


func play_siren() -> void:
	play_sfx("storm_siren", -5.0, 0.94, 1.02)


func play_hit_stinger() -> void:
	var key := "horror_hit"
	if _streams.has("horror_hit_2") and randf() > 0.5:
		key = "horror_hit_2"
	play_sfx(key, 1.8, 0.90, 1.04)


func play_door() -> void:
	play_sfx("door_creak", -3.5, 0.90, 1.06)


func play_ui_click() -> void:
	play_sfx("flashlight_click", -8.0, 1.08, 1.18)
