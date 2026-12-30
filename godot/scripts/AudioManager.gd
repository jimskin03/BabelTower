class_name AudioManager
extends Node

signal music_toggled(enabled: bool)

var music_enabled: bool = true
var music_player: AudioStreamPlayer
var wind_player: AudioStreamPlayer

var sfx_streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _last_impact_ms: int = 0
var _started: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "AudioManager"
	_rng.randomize()

	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicPlayer"
	var m_stream := load("res://assets/audio/babel_music.ogg") as AudioStream
	if m_stream is AudioStreamOggVorbis:
		(m_stream as AudioStreamOggVorbis).loop = true
	music_player.stream = m_stream
	music_player.volume_db = -9.5
	add_child(music_player)

	wind_player = AudioStreamPlayer.new()
	wind_player.name = "WindPlayer"
	var w_stream := load("res://assets/audio/ambient_wind.ogg") as AudioStream
	if w_stream is AudioStreamOggVorbis:
		(w_stream as AudioStreamOggVorbis).loop = true
	wind_player.stream = w_stream
	wind_player.volume_db = -14.0
	add_child(wind_player)

	for sname in [
		"footstep_stone", "footstep_sand", "jump", "land",
		"stone_throw", "stone_impact", "waypoint", "ui_click",
		"thunder", "heaven_chime",
	]:
		var st := load("res://assets/audio/sfx_%s.wav" % sname) as AudioStream
		sfx_streams[sname] = st

	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.name = "SFX_%d" % i
		add_child(p)
		_sfx_pool.append(p)


func all_loaded() -> bool:
	if music_player.stream == null or wind_player.stream == null:
		return false
	return sfx_streams.size() >= 10 and not sfx_streams.values().has(null)


func start_audio() -> void:
	_started = true
	if music_enabled and music_player.stream != null and not music_player.playing:
		music_player.play()
	if wind_player.stream != null and not wind_player.playing:
		wind_player.play()


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	if music_player != null and music_player.stream != null:
		if music_enabled:
			if _started and not music_player.playing:
				music_player.play()
			music_player.stream_paused = false
		else:
			music_player.stream_paused = true
	music_toggled.emit(music_enabled)


func toggle_music() -> void:
	set_music_enabled(not music_enabled)
	play_ui_click()


func update_ambience(altitude: float, inside_tower: bool) -> void:
	if wind_player == null or not wind_player.playing:
		return
	var alt_t := clampf(altitude / 90.0, 0.0, 1.0)
	var target_db := lerpf(-16.0, -7.5, alt_t)
	if inside_tower:
		target_db -= 8.0
	wind_player.volume_db = lerpf(wind_player.volume_db, target_db, 0.08)


func _play_sfx(key: String, volume_db: float = -6.0, pitch_var: float = 0.06) -> void:
	var st: AudioStream = sfx_streams.get(key)
	if st == null or _sfx_pool.is_empty():
		return
	var p := _sfx_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _sfx_pool.size()
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + _rng.randf_range(-pitch_var, pitch_var)
	p.play()


func play_footstep(on_stone: bool, sprinting: bool) -> void:
	var vol := -9.5 if sprinting else -13.5
	_play_sfx("footstep_stone" if on_stone else "footstep_sand", vol, 0.09)


func play_jump() -> void:
	_play_sfx("jump", -10.5, 0.06)


func play_land(impact_speed: float) -> void:
	var vol := clampf(lerpf(-16.0, -6.5, (absf(impact_speed) - 4.0) / 14.0), -18.0, -6.0)
	_play_sfx("land", vol, 0.07)


func play_stone_throw() -> void:
	_play_sfx("stone_throw", -8.0, 0.07)


func play_stone_impact(intensity: float = 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_impact_ms < 80:
		return
	_last_impact_ms = now
	var vol := clampf(lerpf(-18.0, -5.5, clampf(intensity, 0.0, 1.0)), -18.0, -5.5)
	_play_sfx("stone_impact", vol, 0.10)


func play_waypoint() -> void:
	_play_sfx("waypoint", -10.0, 0.02)


func play_ui_click() -> void:
	_play_sfx("ui_click", -11.5, 0.05)


func play_thunder() -> void:
	_play_sfx("thunder", -2.0, 0.05)


func play_heaven_chime() -> void:
	_play_sfx("heaven_chime", -4.5, 0.02)
