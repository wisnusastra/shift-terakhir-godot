class_name SoundManager
extends Node

const AUDIO_DIR := "res://assets/audio/"

var _streams: Dictionary = {}
var _amb_rain: AudioStreamPlayer
var _amb_crickets: AudioStreamPlayer
var _amb_wind: AudioStreamPlayer
var _amb_fridge: AudioStreamPlayer
var _amb_radio: AudioStreamPlayer
var _amb_drone: AudioStreamPlayer
var _amb_siren: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx := 0

var _heartbeat_player: AudioStreamPlayer
var _heartbeat_timer := 0.0
var _heartbeat_intensity := 0.0
var _weather_targets := {"rain": -80.0, "crickets": -80.0, "wind": -80.0}
var _ambient_event_timer := 18.0
var _store_mode := true


func _ready() -> void:
	_amb_rain = _make_loop_player("amb_rain_canopy", "Ambience", -80.0)
	_amb_crickets = _make_loop_player("amb_night_crickets", "Ambience", -80.0)
	_amb_wind = _make_loop_player("amb_wind_gust", "Ambience", -80.0)
	_amb_fridge = _make_loop_player("amb_fridge_hum", "Ambience", -80.0)
	_amb_radio = _make_loop_player("amb_radio_low", "Ambience", -80.0)
	_amb_drone = _make_loop_player("amb_tension_drone", "Horror", -80.0)
	_amb_siren = _make_loop_player("sfx_police_siren", "Ambience", -80.0)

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
	var s: AudioStream = load(AUDIO_DIR + name + ".wav")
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


func start_ambience(store_mode: bool, weather := "clear_night") -> void:
	_store_mode = store_mode
	for loop_p in [_amb_rain, _amb_crickets, _amb_wind, _amb_drone]:
		if not loop_p.playing:
			loop_p.play()
	set_weather_audio(weather)
	if store_mode:
		if not _amb_fridge.playing:
			_amb_fridge.play()
		if not _amb_radio.playing:
			_amb_radio.play()
		_amb_fridge.volume_db = -15.5
		_amb_radio.volume_db = -22.5
	else:
		_amb_fridge.stop()
		_amb_radio.stop()
	_amb_drone.volume_db = -80.0
	_amb_siren.stop()
	_heartbeat_intensity = 0.0
	_ambient_event_timer = randf_range(16.0, 26.0)


func set_weather_audio(weather: String) -> void:
	match weather:
		"clear_night":
			_weather_targets = {"rain": -80.0, "crickets": -11.5, "wind": -26.0}
		"foggy_wind":
			_weather_targets = {"rain": -80.0, "crickets": -19.0, "wind": -13.0}
		"drizzle":
			_weather_targets = {"rain": -18.0, "crickets": -80.0, "wind": -17.0}
		"storm":
			_weather_targets = {"rain": -8.5, "crickets": -80.0, "wind": -12.0}
		_:
			_weather_targets = {"rain": -80.0, "crickets": -12.0, "wind": -24.0}


func set_power_state(power_on: bool, store_mode: bool) -> void:
	if store_mode:
		_amb_fridge.volume_db = -15.5 if power_on else -80.0
		_amb_radio.volume_db = -22.5 if power_on else -80.0
	_amb_drone.volume_db = -80.0 if power_on else -10.0


func set_police_siren(active: bool) -> void:
	if active:
		if not _amb_siren.playing:
			_amb_siren.play()
		_amb_siren.volume_db = -12.0
	else:
		_amb_siren.stop()


func set_heartbeat(intensity: float) -> void:
	_heartbeat_intensity = clampf(intensity, 0.0, 1.0)


func set_master_volume(linear_vol: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	if linear_vol <= 0.01:
		AudioServer.set_bus_mute(bus, true)
	else:
		AudioServer.set_bus_mute(bus, false)
		AudioServer.set_bus_volume_db(bus, linear_to_db(linear_vol))


func _process(delta: float) -> void:
	# Smoothly crossfade weather layers so transitions feel natural & cinematic
	_amb_rain.volume_db = lerpf(_amb_rain.volume_db, _weather_targets["rain"], minf(1.0, delta * 1.4))
	_amb_crickets.volume_db = lerpf(_amb_crickets.volume_db, _weather_targets["crickets"], minf(1.0, delta * 1.4))
	_amb_wind.volume_db = lerpf(_amb_wind.volume_db, _weather_targets["wind"], minf(1.0, delta * 1.4))

	if _heartbeat_intensity > 0.05:
		_heartbeat_timer -= delta
		if _heartbeat_timer <= 0.0:
			_heartbeat_player.volume_db = lerpf(-22.0, -2.5, _heartbeat_intensity)
			_heartbeat_player.pitch_scale = lerpf(0.94, 1.18, _heartbeat_intensity)
			_heartbeat_player.play()
			_heartbeat_timer = lerpf(1.08, 0.42, _heartbeat_intensity)

	# Occasional grounded midnight ambience (distant passing car or howling dog)
	_ambient_event_timer -= delta
	if _ambient_event_timer <= 0.0:
		_ambient_event_timer = randf_range(22.0, 40.0)
		if _heartbeat_intensity < 0.2:
			if _store_mode and randf() < 0.58:
				play_2d("sfx_car_passby", -14.0, 0.08, "Ambience")
			else:
				play_2d("sfx_distant_dog", -15.0, 0.06, "Ambience")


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
