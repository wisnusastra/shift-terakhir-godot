class_name SoundManager
extends Node

const AUDIO_DIR := "res://assets/audio/"
const AUDIO_CC0_DIR := "res://assets/audio_cc0/"

var _streams: Dictionary = {}
var _amb_rain: AudioStreamPlayer
var _amb_crickets: AudioStreamPlayer
var _amb_wind: AudioStreamPlayer
var _amb_fridge: AudioStreamPlayer
var _amb_radio: AudioStreamPlayer
var _amb_drone: AudioStreamPlayer
var _amb_siren: AudioStreamPlayer
var _amb_forest_dread: AudioStreamPlayer
var _amb_ritual_drone: AudioStreamPlayer
var _amb_campfire: AudioStreamPlayer
var _amb_generator: AudioStreamPlayer
var _amb_menu_music: AudioStreamPlayer
var _amb_ep1_music: AudioStreamPlayer
var _amb_ep2_music: AudioStreamPlayer
var _amb_truck_engine: AudioStreamPlayer
var _vo_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx := 0

var _heartbeat_player: AudioStreamPlayer
var _heartbeat_timer := 0.0
var _heartbeat_intensity := 0.0

# Outdoor base levels (dB) per weather; real-time indoor/backroom occlusion attenuates & low-passes them!
var _weather_targets := {"rain": -80.0, "crickets": -80.0, "wind": -80.0}
var _current_weather := "clear_night"
var _acoustic_zone := "indoor"   # "outdoor", "indoor", "backroom"
var _target_cutoff_hz := 620.0
var _current_cutoff_hz := 620.0
var _target_zone_atten_db := -9.5
var _current_zone_atten_db := -9.5
var _weather_lpf: AudioEffectLowPassFilter

var _ambient_event_timer := 18.0
var _store_mode := true

# Optional Fears-to-Fathom Real-Time Microphone Detection (F2F_Microphone style!)
# Disabled by default until enabled in Pause Menu; gracefully ignores headless/no-mic setups.
var _mic_enabled := false
var _mic_player: AudioStreamPlayer
var _mic_capture: AudioEffectCapture
var _mic_bus_idx := -1
var _mic_noise_rms := 0.0


func _ready() -> void:
	var weather_bus_idx := AudioServer.get_bus_index("Weather")
	if weather_bus_idx != -1 and AudioServer.get_bus_effect_count(weather_bus_idx) > 0:
		var fx := AudioServer.get_bus_effect(weather_bus_idx, 0)
		if fx is AudioEffectLowPassFilter:
			_weather_lpf = fx as AudioEffectLowPassFilter

	var weather_bus := "Weather" if weather_bus_idx != -1 else "Ambience"
	_amb_rain = _make_loop_player("amb_rain_canopy", weather_bus, -80.0)
	_amb_crickets = _make_loop_player("amb_night_crickets", weather_bus, -80.0)
	_amb_wind = _make_loop_player("amb_wind_gust", weather_bus, -80.0)
	_amb_fridge = _make_loop_player("amb_fridge_hum", "Ambience", -80.0)
	_amb_radio = _make_loop_player("amb_radio_low", "Ambience", -80.0)
	_amb_drone = _make_loop_player("amb_tension_drone", "Horror", -80.0)
	_amb_siren = _make_loop_player("sfx_police_siren", weather_bus, -80.0)
	_amb_forest_dread = _make_loop_player("amb_forest_dread", "Horror", -80.0)
	_amb_ritual_drone = _make_loop_player("amb_ritual_drone", "Horror", -80.0)
	_amb_campfire = _make_loop_player("amb_campfire", "Ambience", -80.0)
	_amb_generator = _make_loop_player("amb_generator", "Ambience", -80.0)
	_amb_menu_music = _make_loop_player("amb_menu_still", "Ambience", -80.0)
	_amb_ep1_music = _make_loop_player("amb_ep1_distant", "Ambience", -80.0)
	_amb_ep2_music = _make_loop_player("amb_ep2_drift", "Ambience", -80.0)
	_amb_truck_engine = _make_loop_player("amb_truck_engine", "Ambience", -80.0)

	_vo_player = AudioStreamPlayer.new()
	_vo_player.bus = "RoomSFX"
	add_child(_vo_player)

	_heartbeat_player = AudioStreamPlayer.new()
	_heartbeat_player.bus = "Horror"
	_heartbeat_player.stream = _load_stream("sfx_heartbeat", false)
	add_child(_heartbeat_player)

	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = "RoomSFX"
		add_child(p)
		_sfx_pool.append(p)


func _load_stream(name: String, loop: bool) -> AudioStream:
	var key := name + ("_loop" if loop else "")
	if _streams.has(key):
		return _streams[key]
	# Prefer real CC0 Freesound .mp3 recordings first for authentic footsteps, rain, knocks, and UI pings!
	var mp3_path := AUDIO_CC0_DIR + name + ".mp3"
	if ResourceLoader.exists(mp3_path):
		var s_mp3: AudioStream = load(mp3_path)
		if s_mp3 is AudioStreamMP3 and loop:
			var dup_mp3 := (s_mp3 as AudioStreamMP3).duplicate() as AudioStreamMP3
			dup_mp3.loop = true
			_streams[key] = dup_mp3
			return dup_mp3
		_streams[key] = s_mp3
		return s_mp3

	var wav_path := AUDIO_DIR + name + ".wav"
	if not ResourceLoader.exists(wav_path):
		return null
	var s: AudioStream = load(wav_path)
	if s is AudioStreamWAV and loop:
		var dup := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		dup.loop_mode = AudioStreamWAV.LOOP_FORWARD
		dup.loop_begin = 0
		dup.loop_end = int(dup.get_length() * dup.mix_rate)
		_streams[key] = dup
		return dup
	_streams[key] = s
	return s


func _make_loop_player(name: String, bus_name: String, start_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.stream = _load_stream(name, true)
	p.volume_db = start_db
	add_child(p)
	return p


func start_ambience(store_mode: bool, weather := "clear_night", start_zone := "indoor") -> void:
	_store_mode = store_mode
	set_acoustic_zone(start_zone, true)
	for loop_p in [_amb_crickets, _amb_wind, _amb_drone]:
		if not loop_p.playing:
			loop_p.play()
	set_weather_audio(weather)
	if store_mode:
		if not _amb_fridge.playing:
			_amb_fridge.play()
		_amb_fridge.volume_db = -22.5
		# Keep synthesized radio static muted so audio stays crisp & noise-free!
		_amb_radio.stop()
	else:
		_amb_fridge.stop()
		_amb_radio.stop()
	_amb_drone.volume_db = -80.0
	_amb_siren.stop()
	set_forest_audio(-80.0, -80.0, -80.0, -80.0)
	set_truck_engine(false)
	_heartbeat_intensity = 0.0
	_ambient_event_timer = randf_range(18.0, 28.0)


func start_menu_music() -> void:
	# Clean Title Menu audio: stop ALL store/weather/radio/fridge/forest loops so ZERO static/hiss plays on Menu!
	_store_mode = false
	_heartbeat_intensity = 0.0
	_weather_targets = {"rain": -80.0, "crickets": -80.0, "wind": -80.0}
	for lp in [_amb_rain, _amb_crickets, _amb_wind, _amb_fridge, _amb_radio, _amb_drone, _amb_siren, _amb_forest_dread, _amb_ritual_drone, _amb_campfire, _amb_generator, _amb_truck_engine]:
		if lp != null:
			lp.stop()
			lp.volume_db = -80.0
	set_music_theme("menu")


func set_music_theme(theme: String) -> void:
	# Seamless PSX Ambient Pack soundtrack per screen/episode!
	var targets := {
		_amb_menu_music: -14.5 if theme == "menu" else -80.0,
		_amb_ep1_music: -22.0 if theme == "ep1" else -80.0,
		_amb_ep2_music: -21.0 if theme == "ep2" else -80.0,
	}
	for p in targets.keys():
		var player_node: AudioStreamPlayer = p
		var db: float = float(targets[p])
		if player_node == null or player_node.stream == null:
			continue
		if db <= -72.0:
			if player_node.playing:
				player_node.stop()
			player_node.volume_db = -80.0
		else:
			if not player_node.playing:
				player_node.play()
			player_node.volume_db = db


func set_truck_engine(on: bool, rev := 1.0) -> void:
	if _amb_truck_engine == null or _amb_truck_engine.stream == null:
		return
	if on:
		if not _amb_truck_engine.playing:
			_amb_truck_engine.play()
		_amb_truck_engine.volume_db = -13.5
		_amb_truck_engine.pitch_scale = clampf(rev, 0.85, 1.45)
	else:
		_amb_truck_engine.stop()


func play_vo(vo_name: String, volume_db := -1.0) -> void:
	if _vo_player == null:
		return
	var s := _load_stream(vo_name, false)
	if s == null:
		return
	_vo_player.stop()
	_vo_player.stream = s
	_vo_player.volume_db = volume_db
	_vo_player.pitch_scale = 1.0
	_vo_player.play()


func set_forest_audio(dread_db: float, ritual_db: float, campfire_db: float, generator_db: float) -> void:
	for pair in [
		[_amb_forest_dread, dread_db],
		[_amb_ritual_drone, ritual_db],
		[_amb_campfire, campfire_db],
		[_amb_generator, generator_db],
	]:
		var p: AudioStreamPlayer = pair[0]
		var target_db: float = float(pair[1])
		if p == null or p.stream == null:
			continue
		if target_db <= -72.0:
			if p.playing:
				p.stop()
			p.volume_db = -80.0
		else:
			if not p.playing:
				p.play()
			p.volume_db = target_db


func set_weather_audio(weather: String) -> void:
	_current_weather = weather
	match weather:
		"clear_night":
			_weather_targets = {"rain": -80.0, "crickets": -15.5, "wind": -30.0}
		"foggy_wind":
			_weather_targets = {"rain": -80.0, "crickets": -23.0, "wind": -17.5}
		"drizzle":
			_weather_targets = {"rain": -17.0, "crickets": -80.0, "wind": -21.0}
		"storm":
			_weather_targets = {"rain": -10.5, "crickets": -80.0, "wind": -15.0}
		_:
			_weather_targets = {"rain": -80.0, "crickets": -16.0, "wind": -28.0}

	# Never keep rain player active during dry weather!
	if float(_weather_targets["rain"]) > -70.0:
		if not _amb_rain.playing:
			_amb_rain.volume_db = -80.0
			_amb_rain.play()


func set_acoustic_zone(zone: String, instant := false) -> void:
	_acoustic_zone = zone
	match zone:
		"outdoor":
			_target_cutoff_hz = 4800.0
			_target_zone_atten_db = 0.0
		"indoor":
			# Warm muffled exterior ambience behind glass walls & roof!
			_target_cutoff_hz = 560.0
			_target_zone_atten_db = -9.5
		"backroom":
			# Deeply occluded concrete room (backroom / office / bathroom)
			_target_cutoff_hz = 290.0
			_target_zone_atten_db = -15.5
		_:
			_target_cutoff_hz = 620.0
			_target_zone_atten_db = -9.5
	if instant:
		_current_cutoff_hz = _target_cutoff_hz
		_current_zone_atten_db = _target_zone_atten_db
		if _weather_lpf != null:
			_weather_lpf.cutoff_hz = _current_cutoff_hz


func set_power_state(power_on: bool, store_mode: bool) -> void:
	if store_mode:
		_amb_fridge.volume_db = -17.0 if power_on else -80.0
		_amb_radio.volume_db = -24.0 if power_on else -80.0
	_amb_drone.volume_db = -80.0 if power_on else -12.0


func set_police_siren(active: bool) -> void:
	if active:
		if not _amb_siren.playing:
			_amb_siren.play()
		_amb_siren.volume_db = -13.0
	else:
		_amb_siren.stop()


func set_heartbeat(intensity: float) -> void:
	_heartbeat_intensity = clampf(intensity, 0.0, 1.0)


func set_master_volume(linear_vol: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, linear_vol <= 0.01)
	if linear_vol > 0.01:
		AudioServer.set_bus_volume_linear(bus, linear_vol)


func _process(delta: float) -> void:
	# Smooth real-time indoor/outdoor acoustic occlusion (LPF cutoff + attenuation)
	_current_cutoff_hz = lerpf(_current_cutoff_hz, _target_cutoff_hz, minf(1.0, delta * 3.8))
	_current_zone_atten_db = lerpf(_current_zone_atten_db, _target_zone_atten_db, minf(1.0, delta * 3.8))
	if _weather_lpf != null:
		_weather_lpf.cutoff_hz = _current_cutoff_hz

	var rain_base: float = float(_weather_targets["rain"])
	var rain_goal: float = -80.0 if rain_base <= -70.0 else clampf(rain_base + _current_zone_atten_db, -80.0, -4.0)
	var crick_base: float = float(_weather_targets["crickets"])
	var crick_goal: float = -80.0 if crick_base <= -70.0 else clampf(crick_base + _current_zone_atten_db * 0.75, -80.0, -6.0)
	var wind_base: float = float(_weather_targets["wind"])
	var wind_goal: float = -80.0 if wind_base <= -70.0 else clampf(wind_base + _current_zone_atten_db * 0.85, -80.0, -6.0)

	_amb_rain.volume_db = lerpf(_amb_rain.volume_db, rain_goal, minf(1.0, delta * 2.0))
	if rain_goal <= -75.0 and _amb_rain.volume_db <= -68.0 and _amb_rain.playing:
		_amb_rain.stop()
	_amb_crickets.volume_db = lerpf(_amb_crickets.volume_db, crick_goal, minf(1.0, delta * 1.8))
	_amb_wind.volume_db = lerpf(_amb_wind.volume_db, wind_goal, minf(1.0, delta * 1.8))

	if _heartbeat_intensity > 0.05:
		_heartbeat_timer -= delta
		if _heartbeat_timer <= 0.0:
			_heartbeat_player.volume_db = lerpf(-22.0, -2.5, _heartbeat_intensity)
			_heartbeat_player.pitch_scale = lerpf(0.94, 1.18, _heartbeat_intensity)
			_heartbeat_player.play()
			_heartbeat_timer = lerpf(1.08, 0.42, _heartbeat_intensity)

	# Grounded distant midnight ambience (filtered through Weather bus so it respects indoor walls!)
	_ambient_event_timer -= delta
	if _ambient_event_timer <= 0.0:
		_ambient_event_timer = randf_range(24.0, 42.0)
		if _heartbeat_intensity < 0.2:
			var bus := "Weather" if AudioServer.get_bus_index("Weather") != -1 else "Ambience"
			if _store_mode and randf() < 0.58:
				play_2d("sfx_car_passby", -14.0 + _current_zone_atten_db * 0.45, 0.08, bus)
			else:
				play_2d("sfx_distant_dog", -16.0 + _current_zone_atten_db * 0.45, 0.06, bus)


func play_2d(name: String, volume_db := -4.0, pitch_jitter := 0.04, bus_name := "RoomSFX") -> void:
	var s := _load_stream(name, false)
	if s == null:
		return
	var p := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.bus = bus_name
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func play_3d(parent: Node3D, world_pos: Vector3, name: String, volume_db := -1.5, max_dist := 18.0, pitch_jitter := 0.06) -> void:
	var s := _load_stream(name, false)
	if s == null or parent == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.bus = "RoomSFX"
	p.stream = s
	p.volume_db = volume_db
	p.max_distance = max_dist
	p.unit_size = 3.2
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	parent.add_child(p)
	p.global_position = world_pos
	p.play()
	p.finished.connect(p.queue_free)


func _exit_tree() -> void:
	if _mic_player != null and _mic_player.playing:
		_mic_player.stop()


func set_mic_detection_enabled(enabled: bool) -> void:
	_mic_enabled = enabled
	_mic_noise_rms = 0.0
	if not enabled:
		if _mic_player != null and _mic_player.playing:
			_mic_player.stop()
		return
	if DisplayServer.get_name() == "headless" or OS.get_name() == "iOS":
		_mic_enabled = false
		return
	if _mic_bus_idx == -1:
		_mic_bus_idx = AudioServer.get_bus_index("MicMonitor")
		if _mic_bus_idx == -1:
			_mic_bus_idx = AudioServer.bus_count
			AudioServer.add_bus(_mic_bus_idx)
			AudioServer.set_bus_name(_mic_bus_idx, "MicMonitor")
			AudioServer.set_bus_mute(_mic_bus_idx, true)
			_mic_capture = AudioEffectCapture.new()
			_mic_capture.buffer_length = 0.2
			AudioServer.add_bus_effect(_mic_bus_idx, _mic_capture)
		elif AudioServer.get_bus_effect_count(_mic_bus_idx) > 0:
			_mic_capture = AudioServer.get_bus_effect(_mic_bus_idx, 0) as AudioEffectCapture
	if _mic_player == null:
		_mic_player = AudioStreamPlayer.new()
		_mic_player.bus = "MicMonitor"
		_mic_player.stream = AudioStreamMicrophone.new()
		add_child(_mic_player)
	if not _mic_player.playing:
		_mic_player.play()


func is_mic_detection_enabled() -> bool:
	return _mic_enabled and _mic_capture != null


func get_mic_noise_level() -> float:
	if not _mic_enabled or _mic_capture == null:
		return 0.0
	var frames := _mic_capture.get_frames_available()
	if frames > 32:
		var buf := _mic_capture.get_buffer(mini(frames, 1024))
		var sum_sq := 0.0
		for v in buf:
			var mono := (v.x + v.y) * 0.5
			sum_sq += mono * mono
		var rms := sqrt(sum_sq / float(buf.size()))
		# Normalize typical speaking/loud breathing (0.04..0.28) into 0.0..1.0
		_mic_noise_rms = lerpf(_mic_noise_rms, clampf(rms * 5.2, 0.0, 1.0), 0.45)
	else:
		_mic_noise_rms = maxf(0.0, _mic_noise_rms - 0.03)
	return _mic_noise_rms
