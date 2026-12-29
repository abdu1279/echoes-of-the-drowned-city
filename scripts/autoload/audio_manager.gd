extends Node

var _streams: Dictionary = {}
var _rain_player: AudioStreamPlayer
var _ocean_player: AudioStreamPlayer
var _ambient_player: AudioStreamPlayer
var _chase_player: AudioStreamPlayer
var _heartbeat_player: AudioStreamPlayer
var _breathing_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _current_mode: String = "menu"
var _last_step_time: float = 0.0

const STREAM_PATHS := {
	"rain_loop": "res://assets/audio/rain_loop.ogg",
	"ocean_waves": "res://assets/audio/ocean_waves.ogg",
	"horror_ambience": "res://assets/audio/horror_ambience.ogg",
	"chase_ambience": "res://assets/audio/chase_ambience.ogg",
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
	"door_creak_2": "res://assets/audio/door_creak_2.ogg",
	"door_lock": "res://assets/audio/door_lock.ogg",
	"flashlight_click": "res://assets/audio/flashlight_click.ogg",
	"circuit_breaker": "res://assets/audio/circuit_breaker.ogg",
	"electric_buzz": "res://assets/audio/electric_buzz.ogg",
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_streams()
	_setup_players()
	GameState.settings_changed.connect(_apply_volumes)
	_apply_volumes()


func _load_streams() -> void:
	for key in STREAM_PATHS:
		var path: String = STREAM_PATHS[key]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream:
				if stream is AudioStreamOggVorbis:
					stream.loop = key in ["rain_loop", "ocean_waves", "horror_ambience", "chase_ambience", "heartbeat", "horror_breathing"]
				_streams[key] = stream


func _make_loop_player(bus_name: String, stream_key: String, initial_db: float = -40.0) -> AudioStreamPlayer:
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
	_ambient_player = _make_loop_player("Music", "horror_ambience", -10.0)
	_chase_player = _make_loop_player("Music", "chase_ambience", -45.0)
	_heartbeat_player = _make_loop_player("SFX", "heartbeat", -45.0)
	_breathing_player = _make_loop_player("SFX", "horror_breathing", -45.0)

	for i in range(10):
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
	for p in [_rain_player, _ocean_player, _ambient_player, _chase_player, _heartbeat_player, _breathing_player]:
		if p and p.stream and not p.playing:
			p.play()


func _process(delta: float) -> void:
	if not _rain_player:
		return
	var in_menu := (_current_mode == "menu")
	var danger := 0.0 if in_menu else GameState.danger_level
	var hiding := false if in_menu else GameState.is_hiding

	# Smoothly blend rain, ocean, horror drone, chase music, heartbeat, and hiding breath
	var rain_target := -11.0 if not hiding else -18.5
	var ocean_target := -14.0 if not hiding else -21.0
	var ambient_target := lerpf(-11.0, -24.0, danger)
	var chase_target := lerpf(-46.0, -4.5, smoothstep(0.32, 0.88, danger))
	var heart_target := lerpf(-46.0, -3.5, smoothstep(0.22, 0.85, danger))
	if hiding and danger > 0.15:
		heart_target = maxf(heart_target, lerpf(-22.0, -2.5, danger))
	var breath_target := -13.0 if (hiding and danger > 0.2) else (-20.0 if GameState.stamina < 25.0 and not in_menu else -46.0)

	_rain_player.volume_db = move_toward(_rain_player.volume_db, rain_target, delta * 18.0)
	_ocean_player.volume_db = move_toward(_ocean_player.volume_db, ocean_target, delta * 18.0)
	_ambient_player.volume_db = move_toward(_ambient_player.volume_db, ambient_target, delta * 16.0)
	_chase_player.volume_db = move_toward(_chase_player.volume_db, chase_target, delta * 24.0)
	_heartbeat_player.volume_db = move_toward(_heartbeat_player.volume_db, heart_target, delta * 26.0)
	_heartbeat_player.pitch_scale = lerpf(0.92, 1.48, danger)
	_breathing_player.volume_db = move_toward(_breathing_player.volume_db, breath_target, delta * 18.0)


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
	var min_gap := 0.30 if is_sprinting else (0.62 if is_crouching else 0.44)
	if now - _last_step_time < min_gap:
		return
	_last_step_time = now
	var key := "water_footsteps"
	if _streams.has("water_footsteps_2") and randf() > 0.5:
		key = "water_footsteps_2"
	var vol := -6.0 if is_sprinting else (-18.0 if is_crouching else -11.5)
	play_sfx(key, vol, 0.85, 1.18)


func play_monster_sound(aggressive: bool = false, distance: float = 10.0) -> void:
	var atten := clampf(-distance * 0.65, -26.0, 2.0)
	if aggressive:
		play_sfx("horror_scream", atten + 2.0, 0.82, 0.96)
	else:
		var key := "zombie_moan"
		if _streams.has("zombie_moan_2") and randf() > 0.5:
			key = "zombie_moan_2"
		play_sfx(key, atten - 2.0, 0.78, 1.05)


func play_thunder() -> void:
	play_sfx("thunder", -4.5, 0.85, 1.05)


func play_siren() -> void:
	play_sfx("storm_siren", -5.5, 0.94, 1.02)


func play_hit_stinger() -> void:
	var key := "horror_hit"
	if _streams.has("horror_hit_2") and randf() > 0.5:
		key = "horror_hit_2"
	play_sfx(key, 1.5, 0.92, 1.05)


func play_door() -> void:
	var key := "door_creak"
	if _streams.has("door_creak_2") and randf() > 0.5:
		key = "door_creak_2"
	play_sfx(key, -4.0, 0.9, 1.08)


func play_ui_click() -> void:
	play_sfx("flashlight_click", -8.0, 1.08, 1.18)
