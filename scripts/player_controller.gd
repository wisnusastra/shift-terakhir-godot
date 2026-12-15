class_name PlayerController
extends CharacterBody3D

signal footstep_played(running: bool)

var head_pivot: Node3D
var camera: Camera3D
var viewmodel_root: Node3D
var phone_viewmodel: Node3D
var phone_light: OmniLight3D
var box_viewmodel: MeshInstance3D
var camera_viewmodel: Node3D
var walkie_viewmodel: Node3D
var binocs_viewmodel: Node3D
var cockpit_viewmodel: Node3D
var coffee_rig: Node3D
var coffee_mug_vm: Node3D
var coffee_kettle_vm: Node3D
var coffee_stream_vm: Node3D
var coffee_liquid_vm: MeshInstance3D
var coffee_foam_vm: MeshInstance3D
var coffee_steam_puffs: Array[MeshInstance3D] = []
var key_vm: Node3D
var scan_item_vm: Node3D
var eat_snack_vm: Node3D
var trash_bag_vm: Node3D
var _chore_type := ""
var _chore_t := -1.0
var _chore_dur := 1.0
var _chore_click_played := false
var _coffee_anim_t := -1.0
var _coffee_anim_dur := 3.35
var _coffee_pour_started := false
var _coffee_done_cb: Callable
var _coffee_audio: AudioStreamPlayer
var _chore_audio: AudioStreamPlayer
var _binocs_zoom := false
var flashlight_spot: SpotLight3D
var flash_strobe: OmniLight3D
var _flash_timer := 0.0
var driving_mode := false
var drive_speed := 0.0
var _drive_steer := 0.0

var controls_enabled := false
var sensitivity := 1.0
var is_crouching := false
var is_running := false
var noise_level := 0.0

var active_hiding_spot: Dictionary = {}
var _hiding_blend := 0.0
var _hiding_origin_pos := Vector3.ZERO
var _hiding_target_pos := Vector3.ZERO
var _camera_override_active := false
var _camera_override_pos := Vector3.ZERO
var _camera_override_look := Vector3.ZERO

var yaw := 0.0
var pitch := -0.04
var _smooth_yaw := 0.0
var _smooth_pitch := -0.04

var _eye_height := 1.62
var _bob_phase := 0.0
var _idle_phase := 0.0
var _strafe_roll := 0.0
var _step_accum := 0.0
var _shake_trauma := 0.0
var _target_fov := 64.0

# Mobile touch virtual inputs
var virtual_move := Vector2.ZERO
var virtual_sprint := false
var virtual_breath := false

var _dragging_mouse := false
var _last_mouse := Vector2.ZERO


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(56.0)
	floor_snap_length = 0.35
	floor_stop_on_slope = true
	wall_min_slide_angle = deg_to_rad(12.0)
	max_slides = 6

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.66
	col.shape = cap
	col.position.y = 0.85
	add_child(col)

	head_pivot = Node3D.new()
	head_pivot.position.y = _eye_height
	add_child(head_pivot)

	camera = Camera3D.new()
	camera.fov = 64.0
	camera.near = 0.06
	camera.far = 180.0
	camera.current = true
	head_pivot.add_child(camera)

	# First-person viewmodels attached to camera with organic sway
	viewmodel_root = Node3D.new()
	camera.add_child(viewmodel_root)

	phone_viewmodel = AssetFactory.spawn_glb("fp_phone_hand.glb")
	phone_viewmodel.position = Vector3(-0.22, -0.20, -0.34)
	phone_viewmodel.rotation_degrees = Vector3(-12.0, 22.0, -5.0)
	phone_viewmodel.visible = false
	viewmodel_root.add_child(phone_viewmodel)

	phone_light = OmniLight3D.new()
	phone_light.light_color = Color(0.55, 0.78, 0.96)
	phone_light.light_energy = 0.0
	phone_light.omni_range = 4.6
	phone_light.position = Vector3(-0.18, -0.10, -0.42)
	camera.add_child(phone_light)

	box_viewmodel = MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.32, 0.24, 0.26)
	box_viewmodel.mesh = bmesh
	box_viewmodel.material_override = AssetFactory.make_pbr_material("cardboard_box", Vector3.ONE, 0.9)
	box_viewmodel.position = Vector3(0.24, -0.25, -0.46)
	box_viewmodel.rotation_degrees = Vector3(6.0, -18.0, 3.0)
	box_viewmodel.visible = false
	viewmodel_root.add_child(box_viewmodel)

	camera_viewmodel = AssetFactory.spawn_ep3("custom/ep3_camera_flash.glb", 1.0)
	camera_viewmodel.position = Vector3(0.18, -0.17, -0.34)
	camera_viewmodel.rotation_degrees = Vector3(-4.0, 174.0, 0.0)
	camera_viewmodel.visible = false
	viewmodel_root.add_child(camera_viewmodel)

	walkie_viewmodel = AssetFactory.spawn_ep3("custom/ep3_walkie_talkie.glb", 1.0)
	walkie_viewmodel.position = Vector3(-0.20, -0.16, -0.30)
	walkie_viewmodel.rotation_degrees = Vector3(12.0, 22.0, -6.0)
	walkie_viewmodel.visible = false
	viewmodel_root.add_child(walkie_viewmodel)

	binocs_viewmodel = AssetFactory.spawn_f2f("props/ph_binoculars.glb", 0.9)
	binocs_viewmodel.position = Vector3(0.0, -0.14, -0.26)
	binocs_viewmodel.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	binocs_viewmodel.visible = false
	viewmodel_root.add_child(binocs_viewmodel)

	# First-Person Coffee/Tea Pour & Drink Rig (Glazed Stoneware Mug + Kettle + Translucent Amber Coffee Stream + Crema + Steam!)
	coffee_rig = Node3D.new()
	coffee_rig.visible = false
	viewmodel_root.add_child(coffee_rig)

	coffee_mug_vm = AssetFactory.spawn_f2f("props/f2f_coffee_mug.glb", 1.05)
	coffee_mug_vm.position = Vector3(-0.15, -0.22, -0.36)
	coffee_rig.add_child(coffee_mug_vm)

	# Rising glossy espresso-amber coffee surface inside mug
	coffee_liquid_vm = MeshInstance3D.new()
	var lq_cyl := CylinderMesh.new()
	lq_cyl.top_radius = 0.0355
	lq_cyl.bottom_radius = 0.0325
	lq_cyl.height = 0.012
	coffee_liquid_vm.mesh = lq_cyl
	var lq_mat := StandardMaterial3D.new()
	lq_mat.albedo_color = Color(0.24, 0.11, 0.04)
	lq_mat.roughness = 0.08
	lq_mat.metallic = 0.05
	lq_mat.emission_enabled = true
	lq_mat.emission = Color(0.22, 0.10, 0.035)
	lq_mat.emission_energy_multiplier = 0.18
	coffee_liquid_vm.material_override = lq_mat
	coffee_liquid_vm.position = Vector3(0.0, 0.022, 0.0)
	coffee_mug_vm.add_child(coffee_liquid_vm)

	# Warm golden-brown bubbling crema foam ring on top of coffee surface
	coffee_foam_vm = MeshInstance3D.new()
	var fm_torus := TorusMesh.new()
	fm_torus.inner_radius = 0.014
	fm_torus.outer_radius = 0.034
	coffee_foam_vm.mesh = fm_torus
	coffee_foam_vm.scale = Vector3(1.0, 0.25, 1.0)
	var fm_mat := StandardMaterial3D.new()
	fm_mat.albedo_color = Color(0.62, 0.42, 0.22, 0.85)
	fm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm_mat.roughness = 0.55
	fm_mat.emission_enabled = true
	fm_mat.emission = Color(0.55, 0.36, 0.18)
	fm_mat.emission_energy_multiplier = 0.22
	coffee_foam_vm.material_override = fm_mat
	coffee_foam_vm.position = Vector3(0.0, 0.006, 0.0)
	coffee_liquid_vm.add_child(coffee_foam_vm)

	# 3 ultra-subtle faint vertical steam wisps drifting above hot coffee (never opaque cartoon bubbles!)
	coffee_steam_puffs.clear()
	for si in range(3):
		var puff := MeshInstance3D.new()
		var sp := CylinderMesh.new()
		sp.top_radius = 0.011
		sp.bottom_radius = 0.004
		sp.height = 0.042
		puff.mesh = sp
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.95, 0.93, 0.90, 0.065)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material_override = smat
		puff.position = Vector3(0.0, 0.115 + si * 0.028, 0.0)
		puff.visible = false
		coffee_mug_vm.add_child(puff)
		coffee_steam_puffs.append(puff)

	coffee_kettle_vm = AssetFactory.spawn_f2f("props/ph_vintage_electric_kettle.glb", 0.78)
	coffee_kettle_vm.position = Vector3(0.18, -0.04, -0.38)
	coffee_kettle_vm.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	coffee_rig.add_child(coffee_kettle_vm)

	# Translucent Glossy Dark-Espresso Pouring Stream (rich espresso-brown liquid + subtle golden specular streak + impact crema!)
	coffee_stream_vm = Node3D.new()
	coffee_stream_vm.position = Vector3(-0.08, -0.10, -0.36)
	coffee_stream_vm.visible = false
	coffee_rig.add_child(coffee_stream_vm)

	var st_outer := MeshInstance3D.new()
	var st_cyl := CylinderMesh.new()
	st_cyl.top_radius = 0.0048
	st_cyl.bottom_radius = 0.0026
	st_cyl.height = 0.168
	st_outer.mesh = st_cyl
	var st_mat := StandardMaterial3D.new()
	st_mat.albedo_color = Color(0.20, 0.085, 0.028, 0.90)
	st_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st_mat.roughness = 0.04
	st_mat.metallic = 0.04
	st_mat.emission_enabled = true
	st_mat.emission = Color(0.28, 0.12, 0.038)
	st_mat.emission_energy_multiplier = 0.24
	st_outer.material_override = st_mat
	coffee_stream_vm.add_child(st_outer)

	var st_core := MeshInstance3D.new()
	var st_c2 := CylinderMesh.new()
	st_c2.top_radius = 0.0018
	st_c2.bottom_radius = 0.0010
	st_c2.height = 0.164
	st_core.mesh = st_c2
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.55, 0.30, 0.11, 0.45)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st_core.material_override = core_mat
	st_core.position = Vector3(0.0012, 0.0, 0.0016)
	coffee_stream_vm.add_child(st_core)

	var splash_ring := MeshInstance3D.new()
	var spr := TorusMesh.new()
	spr.inner_radius = 0.005
	spr.outer_radius = 0.016
	splash_ring.mesh = spr
	splash_ring.position = Vector3(0.0, -0.078, 0.0)
	splash_ring.scale = Vector3(1.0, 0.45, 1.0)
	splash_ring.material_override = fm_mat
	coffee_stream_vm.add_child(splash_ring)

	# First-Person Tactile Daily-Routine Chore Viewmodels (Key Unlock, Cashier Swipe, Cup Noodle Meal, Trash Bag Carry!)
	key_vm = AssetFactory.spawn_psx_detail("prop_key.glb", 2.0)
	key_vm.visible = false
	viewmodel_root.add_child(key_vm)

	scan_item_vm = AssetFactory.spawn_f2f("props/sig_chips.glb", 0.36)
	scan_item_vm.visible = false
	viewmodel_root.add_child(scan_item_vm)

	eat_snack_vm = AssetFactory.spawn_f2f("props/sig_noodle.glb", 0.62)
	eat_snack_vm.visible = false
	viewmodel_root.add_child(eat_snack_vm)

	trash_bag_vm = AssetFactory.spawn_f2f("city/city_trashbag.glb", 0.48)
	trash_bag_vm.position = Vector3(0.24, -0.25, -0.44)
	trash_bag_vm.rotation_degrees = Vector3(8.0, -28.0, 10.0)
	trash_bag_vm.visible = false
	viewmodel_root.add_child(trash_bag_vm)

	cockpit_viewmodel = AssetFactory.spawn_ep3("custom/ep3_steering_cockpit.glb", 1.0)
	cockpit_viewmodel.position = Vector3(0.0, -0.09, -0.36)
	var af := cockpit_viewmodel.find_child("AirFreshener", true, false)
	if af != null:
		af.visible = false
	# Subtle warm 90s cab dome fill so textured dashboard, 3-spoke wheel & analog gauges stay readable!
	var cab_fill := OmniLight3D.new()
	cab_fill.position = Vector3(0.0, 0.34, 0.12)
	cab_fill.light_color = Color(0.95, 0.88, 0.72)
	cab_fill.light_energy = 0.52
	cab_fill.omni_range = 1.9
	cockpit_viewmodel.add_child(cab_fill)
	cockpit_viewmodel.visible = false
	head_pivot.add_child(cockpit_viewmodel)

	flashlight_spot = SpotLight3D.new()
	flashlight_spot.light_color = Color(1.0, 0.94, 0.80)
	flashlight_spot.light_energy = 0.0
	flashlight_spot.spot_range = 28.0
	flashlight_spot.spot_angle = 36.0
	flashlight_spot.spot_attenuation = 1.35
	flashlight_spot.position = Vector3(0.08, -0.06, -0.12)
	camera.add_child(flashlight_spot)

	flash_strobe = OmniLight3D.new()
	flash_strobe.light_color = Color(0.95, 0.98, 1.0)
	flash_strobe.light_energy = 0.0
	flash_strobe.omni_range = 32.0
	flash_strobe.position = Vector3(0.0, 0.0, -0.45)
	camera.add_child(flash_strobe)

	# Dedicated local audio players for frame-accurate coffee pouring & lock click sync (ZERO trailing audio!)
	_coffee_audio = AudioStreamPlayer.new()
	_coffee_audio.bus = "RoomSFX"
	if ResourceLoader.exists("res://assets/audio_cc0/sfx_coffee_pour.mp3"):
		_coffee_audio.stream = load("res://assets/audio_cc0/sfx_coffee_pour.mp3")
	elif ResourceLoader.exists("res://assets/audio/sfx_coffee_pour.wav"):
		_coffee_audio.stream = load("res://assets/audio/sfx_coffee_pour.wav")
	add_child(_coffee_audio)

	_chore_audio = AudioStreamPlayer.new()
	_chore_audio.bus = "RoomSFX"
	if ResourceLoader.exists("res://assets/audio_cc0/sfx_interact_click.mp3"):
		_chore_audio.stream = load("res://assets/audio_cc0/sfx_interact_click.mp3")
	elif ResourceLoader.exists("res://assets/audio/sfx_interact_click.wav"):
		_chore_audio.stream = load("res://assets/audio/sfx_interact_click.wav")
	add_child(_chore_audio)


func set_spawn(pos: Vector3, start_yaw: float, start_pitch := -0.04) -> void:
	active_hiding_spot = {}
	_camera_override_active = false
	is_crouching = false
	is_running = false
	velocity = Vector3.ZERO
	global_position = pos
	yaw = start_yaw
	pitch = start_pitch
	_smooth_yaw = start_yaw
	_smooth_pitch = start_pitch
	_eye_height = 1.62
	_binocs_zoom = false
	if _coffee_audio != null and _coffee_audio.playing:
		_coffee_audio.stop()
	if walkie_viewmodel != null:
		walkie_viewmodel.visible = false
	if binocs_viewmodel != null:
		binocs_viewmodel.visible = false
	_target_fov = 64.0
	_sync_camera(0.0)


func set_phone_visible(on: bool, glow_in_dark: bool) -> void:
	phone_viewmodel.visible = on
	phone_light.light_energy = (1.15 if glow_in_dark else 0.22) if on else 0.0


func set_box_visible(on: bool) -> void:
	box_viewmodel.visible = on


func set_trash_bag_visible(on: bool) -> void:
	if on:
		_chore_type = ""
		if key_vm != null:
			key_vm.visible = false
		if scan_item_vm != null:
			scan_item_vm.visible = false
		if eat_snack_vm != null:
			eat_snack_vm.visible = false
	if trash_bag_vm != null:
		trash_bag_vm.visible = on


func play_key_unlock_sequence() -> void:
	_chore_type = "key"
	_chore_t = 0.0
	_chore_dur = 1.18
	_chore_click_played = false
	if key_vm != null:
		key_vm.visible = true
	if scan_item_vm != null:
		scan_item_vm.visible = false
	if eat_snack_vm != null:
		eat_snack_vm.visible = false


func play_scan_item_sequence() -> void:
	_chore_type = "scan"
	_chore_t = 0.0
	_chore_dur = 0.95
	if scan_item_vm != null:
		scan_item_vm.visible = true
	if key_vm != null:
		key_vm.visible = false
	if eat_snack_vm != null:
		eat_snack_vm.visible = false


func play_eat_snack_sequence() -> void:
	_chore_type = "eat"
	_chore_t = 0.0
	_chore_dur = 2.15
	if eat_snack_vm != null:
		eat_snack_vm.visible = true
	if key_vm != null:
		key_vm.visible = false
	if scan_item_vm != null:
		scan_item_vm.visible = false


func _update_chore_anim(delta: float) -> void:
	if _chore_t < 0.0:
		return
	_chore_t += delta
	var u := clampf(_chore_t / maxf(0.1, _chore_dur), 0.0, 1.0)
	if _chore_t >= _chore_dur:
		_chore_t = -1.0
		_chore_type = ""
		if key_vm != null:
			key_vm.visible = false
		if scan_item_vm != null:
			scan_item_vm.visible = false
		if eat_snack_vm != null:
			eat_snack_vm.visible = false
		return

	if _chore_type == "key" and key_vm != null:
		# Smooth 4-stage tactile wrist motion: raise -> push into cylinder -> crisp 90 deg twist + mechanical bolt click -> withdraw!
		var t := _chore_t
		var px := 0.06
		var py := -0.34
		var pz := -0.25
		var twist := 0.0
		if t < 0.28:
			var a := smoothstep(0.0, 1.0, t / 0.28)
			px = lerpf(0.14, 0.05, a)
			py = lerpf(-0.36, -0.10, a)
			pz = lerpf(-0.24, -0.34, a)
		elif t < 0.46:
			var a := smoothstep(0.0, 1.0, (t - 0.28) / 0.18)
			px = 0.05
			py = -0.10
			pz = lerpf(-0.34, -0.45, a)
		elif t < 0.80:
			var a := smoothstep(0.0, 1.0, (t - 0.46) / 0.34)
			px = 0.05
			py = -0.10 + sin(a * PI) * 0.006
			pz = -0.45
			twist = lerpf(0.0, 92.0, a)
			if not _chore_click_played and t >= 0.56:
				_chore_click_played = true
				if _chore_audio != null and _chore_audio.stream != null:
					_chore_audio.volume_db = -3.0
					_chore_audio.pitch_scale = 0.82
					_chore_audio.play()
		else:
			var a := smoothstep(0.0, 1.0, (t - 0.80) / 0.38)
			px = lerpf(0.05, 0.16, a)
			py = lerpf(-0.10, -0.38, a)
			pz = lerpf(-0.45, -0.24, a)
			twist = lerpf(92.0, 45.0, a)
		key_vm.position = Vector3(px, py, pz)
		key_vm.rotation_degrees = Vector3(8.0, -90.0, twist)
	elif _chore_type == "scan" and scan_item_vm != null:
		# Cashier right-to-left barcode swipe past scanner!
		var arc := sin(u * PI)
		scan_item_vm.position = Vector3(lerpf(0.28, -0.26, u), -0.26 + arc * 0.14, -0.38 - arc * 0.06)
		scan_item_vm.rotation_degrees = Vector3(12.0 * arc, lerpf(-35.0, 35.0, u), -16.0 * sin(u * TAU))
	elif _chore_type == "eat" and eat_snack_vm != null:
		# Lift warm cup noodle toward mouth with two subtle eating nods!
		var lift := sin(u * PI)
		var bob := sin(u * PI * 4.0) * 0.015 * lift
		eat_snack_vm.position = Vector3(lerpf(0.22, -0.02, lift), lerpf(-0.38, -0.14, lift) + bob, lerpf(-0.40, -0.26, lift))
		eat_snack_vm.rotation_degrees = Vector3(lerpf(4.0, 22.0, lift), -18.0, 6.0 * lift)


func play_coffee_sequence(on_done := Callable()) -> void:
	_coffee_anim_t = 0.0
	_coffee_anim_dur = 3.35
	_coffee_pour_started = false
	_coffee_done_cb = on_done
	if _coffee_audio != null and _coffee_audio.playing:
		_coffee_audio.stop()
	if coffee_rig != null:
		coffee_rig.visible = true
	_update_coffee_anim(0.0)


func set_coffee_preview_frame(t: float) -> void:
	_coffee_anim_t = t
	_coffee_pour_started = true
	if _coffee_audio != null and _coffee_audio.playing:
		_coffee_audio.stop()
	if coffee_rig != null:
		coffee_rig.visible = (t >= 0.0)
	if t >= 0.0:
		_update_coffee_anim(0.0)


func _update_coffee_anim(delta: float) -> void:
	if _coffee_anim_t < 0.0 or coffee_rig == null:
		return
	_coffee_anim_t += delta
	var t := _coffee_anim_t
	if t >= _coffee_anim_dur:
		_coffee_anim_t = -1.0
		_coffee_pour_started = false
		if _coffee_audio != null and _coffee_audio.playing:
			_coffee_audio.stop()
		coffee_rig.visible = false
		if coffee_stream_vm != null:
			coffee_stream_vm.visible = false
		if _coffee_done_cb.is_valid():
			var cb := _coffee_done_cb
			_coffee_done_cb = Callable()
			cb.call()
		return

	# Phase 1 (0.00..0.52s): Smooth ease-out lift of mug & kettle into natural framing (silent before pour!)
	if t < 0.52:
		var u := smoothstep(0.0, 1.0, t / 0.52)
		coffee_mug_vm.position = Vector3(lerpf(-0.22, -0.14, u), lerpf(-0.46, -0.23, u), -0.38)
		coffee_mug_vm.rotation_degrees = Vector3(lerpf(12.0, 6.0, u), 24.0, 0.0)
		coffee_kettle_vm.position = Vector3(lerpf(0.38, 0.085, u), lerpf(-0.38, -0.055, u), -0.39)
		coffee_kettle_vm.rotation_degrees = Vector3(0.0, 0.0, lerpf(-8.0, 0.0, u))
		coffee_stream_vm.visible = false
		coffee_liquid_vm.position.y = 0.022
		if coffee_foam_vm != null:
			coffee_foam_vm.visible = false
	# Phase 2 (0.52..1.72s): Tilt kettle smoothly, pour espresso stream & sync audio 1:1 to pouring duration!
	elif t < 1.72:
		var u := (t - 0.52) / 1.20
		var tilt_in := smoothstep(0.0, 0.24, u)
		var tilt_out := 1.0 - smoothstep(0.76, 1.0, u)
		var pour_env := tilt_in * tilt_out
		coffee_mug_vm.position = Vector3(-0.14, -0.23, -0.38)
		coffee_mug_vm.rotation_degrees = Vector3(6.0, 24.0, 0.0)
		coffee_kettle_vm.position = Vector3(lerpf(0.085, 0.052, pour_env), -0.055 + pour_env * 0.016, -0.38)
		coffee_kettle_vm.rotation_degrees = Vector3(0.0, 0.0, lerpf(0.0, 42.0, pour_env))
		var pouring := u > 0.12 and u < 0.86
		coffee_stream_vm.visible = pouring
		if pouring:
			coffee_stream_vm.position = Vector3(-0.122, -0.092, -0.38)
			coffee_stream_vm.rotation_degrees = Vector3(0.0, 0.0, -10.0)
			var stream_thin := clampf(pour_env * 1.25, 0.25, 1.0)
			coffee_stream_vm.scale = Vector3((0.88 + sin(t * 42.0) * 0.12) * stream_thin, 1.08, (0.88 + cos(t * 36.0) * 0.12) * stream_thin)
			# Start pour audio on the EXACT frame the liquid stream begins!
			if not _coffee_pour_started and _coffee_audio != null and _coffee_audio.stream != null:
				_coffee_pour_started = true
				_coffee_audio.volume_db = -8.0
				_coffee_audio.pitch_scale = 1.02
				_coffee_audio.play(0.0)
			elif _coffee_audio != null and _coffee_audio.playing:
				# Smooth volume envelope matching liquid flow, fading out cleanly before stream ends!
				var vol_env := smoothstep(0.12, 0.22, u) * (1.0 - smoothstep(0.74, 0.86, u))
				_coffee_audio.volume_db = lerpf(-32.0, -2.5, vol_env)
		else:
			if _coffee_audio != null and _coffee_audio.playing and u >= 0.86:
				_coffee_audio.stop()
		var fill_u := smoothstep(0.12, 0.86, u)
		coffee_liquid_vm.position.y = lerpf(0.028, 0.088, fill_u)
		if coffee_foam_vm != null:
			coffee_foam_vm.visible = u > 0.16
			coffee_foam_vm.rotation.y = t * 1.4
		for si in range(coffee_steam_puffs.size()):
			var puff := coffee_steam_puffs[si]
			puff.visible = u > 0.24
			var ph := fmod(t * 0.9 + float(si) * 0.33, 1.0)
			puff.position = Vector3(sin(t * 3.0 + float(si) * 2.1) * 0.014, 0.095 + ph * 0.10, cos(t * 2.5 + float(si)) * 0.010)
			var sc := lerpf(0.7, 1.8, ph)
			puff.scale = Vector3(sc, sc * 0.85, sc)
	# Phase 3 (1.72..2.85s): Lower kettle smoothly away & raise steaming mug cleanly to mouth for a warm sip!
	elif t < 2.85:
		if _coffee_audio != null and _coffee_audio.playing:
			_coffee_audio.stop()
		var u := (t - 1.72) / 1.13
		var k_out := smoothstep(0.0, 1.0, clampf(u * 2.4, 0.0, 1.0))
		coffee_kettle_vm.position = Vector3(lerpf(0.085, 0.48, k_out), lerpf(-0.055, -0.45, k_out), -0.38)
		coffee_kettle_vm.rotation_degrees = Vector3(0.0, 0.0, 0.0)
		coffee_stream_vm.visible = false
		var sip_in := smoothstep(0.0, 0.38, u)
		var sip_out := 1.0 - smoothstep(0.68, 1.0, u)
		var sip := sip_in * sip_out
		coffee_mug_vm.position = Vector3(lerpf(-0.14, -0.02, sip), lerpf(-0.23, -0.085, sip), lerpf(-0.38, -0.24, sip))
		coffee_mug_vm.rotation_degrees = Vector3(lerpf(6.0, 26.0, sip), 24.0, lerpf(0.0, -7.0, sip))
		coffee_liquid_vm.position.y = lerpf(0.088, 0.072, smoothstep(0.38, 0.72, u))
		for si in range(coffee_steam_puffs.size()):
			var puff := coffee_steam_puffs[si]
			puff.visible = true
			var ph := fmod(t * 0.9 + float(si) * 0.33, 1.0)
			puff.position = Vector3(sin(t * 3.0 + float(si)) * 0.012, 0.095 + ph * 0.09, 0.0)
	# Phase 4 (2.85..3.35s): Lower mug smoothly away!
	else:
		if _coffee_audio != null and _coffee_audio.playing:
			_coffee_audio.stop()
		var u := smoothstep(0.0, 1.0, (t - 2.85) / 0.50)
		coffee_kettle_vm.position = Vector3(0.48, -0.45, -0.38)
		coffee_stream_vm.visible = false
		for puff in coffee_steam_puffs:
			puff.visible = false
		coffee_mug_vm.position = Vector3(lerpf(-0.14, -0.22, u), lerpf(-0.23, -0.52, u), -0.38)
		coffee_mug_vm.rotation_degrees = Vector3(6.0, 24.0, 0.0)


func set_camera_item_visible(on: bool) -> void:
	if camera_viewmodel != null:
		camera_viewmodel.visible = on


func set_walkie_visible(on: bool) -> void:
	if walkie_viewmodel != null:
		walkie_viewmodel.visible = on
	phone_light.light_energy = 0.25 if on else 0.0


func set_binoculars_zoom(on: bool) -> void:
	_binocs_zoom = on
	if binocs_viewmodel != null:
		binocs_viewmodel.visible = on
	_target_fov = 28.0 if on else 64.0


func set_driving_mode(on: bool) -> void:
	driving_mode = on
	drive_speed = 0.0
	_drive_steer = 0.0
	if cockpit_viewmodel != null:
		cockpit_viewmodel.visible = on
	if on:
		is_crouching = false
		set_walkie_visible(false)
		set_binoculars_zoom(false)
		_eye_height = 1.48
		if cockpit_viewmodel != null:
			cockpit_viewmodel.position = Vector3(0.0, -0.09, -0.36)
		set_flashlight(true, 8.5)
		if flashlight_spot != null:
			flashlight_spot.position = Vector3(0.0, -0.35, -2.25)
			flashlight_spot.spot_range = 46.0
			flashlight_spot.spot_angle = 46.0
	else:
		_eye_height = 1.62
		set_flashlight(false)
		if flashlight_spot != null:
			flashlight_spot.position = Vector3(0.08, -0.06, -0.12)
			flashlight_spot.spot_range = 28.0
			flashlight_spot.spot_angle = 36.0


func set_flashlight(on: bool, energy := 4.4) -> void:
	if flashlight_spot != null:
		flashlight_spot.light_energy = energy if on else 0.0


func trigger_camera_strobe() -> void:
	_flash_timer = 0.24
	if flash_strobe != null:
		flash_strobe.light_energy = 16.0


func trigger_shake(amount := 0.35) -> void:
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 1.0)


func set_target_fov(fov: float) -> void:
	_target_fov = fov


func enter_hiding_spot(spot: Dictionary) -> void:
	active_hiding_spot = spot
	is_crouching = true
	is_running = false
	noise_level = 0.0
	velocity = Vector3.ZERO
	_hiding_origin_pos = global_position
	_hiding_target_pos = spot["enter_pos"]
	_hiding_blend = 0.0
	yaw = spot["look_yaw"]
	pitch = spot.get("look_pitch", -0.05)


func exit_hiding_spot() -> void:
	if active_hiding_spot.is_empty():
		return
	var exit_pos: Vector3 = active_hiding_spot["exit_pos"]
	active_hiding_spot = {}
	velocity = Vector3.ZERO
	global_position = exit_pos
	is_crouching = true


func set_camera_cutscene_look(target_world_pos: Vector3, delta: float, speed := 9.0) -> void:
	var dir := target_world_pos - camera.global_position
	var horiz := Vector2(dir.x, dir.z).length()
	var desired_yaw := atan2(-dir.x, -dir.z)
	var desired_pitch := atan2(dir.y, maxf(0.05, horiz))
	yaw = lerp_angle(yaw, desired_yaw, minf(1.0, delta * speed))
	pitch = lerpf(pitch, desired_pitch, minf(1.0, delta * speed))
	_smooth_yaw = yaw
	_smooth_pitch = pitch
	_sync_camera(delta)


func is_holding_breath() -> bool:
	return Input.is_action_pressed("hold_breath") or virtual_breath


func toggle_crouch() -> void:
	if controls_enabled and active_hiding_spot.is_empty():
		is_crouching = not is_crouching


func apply_look_delta(dx: float, dy: float) -> void:
	if not controls_enabled:
		return
	var sens := 0.0024 * sensitivity
	yaw -= dx * sens
	pitch -= dy * sens

	if not active_hiding_spot.is_empty():
		var base_yaw: float = active_hiding_spot["look_yaw"]
		var max_yaw: float = active_hiding_spot.get("max_yaw", 0.62)
		var delta_y := wrapf(yaw - base_yaw, -PI, PI)
		delta_y = clampf(delta_y, -max_yaw, max_yaw)
		yaw = base_yaw + delta_y
		pitch = clampf(pitch, -0.42, 0.36)
	else:
		pitch = clampf(pitch, -1.28, 1.24)


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	# Never process emulated touch-as-mouse events on iOS/Android (prevents double-spin & joystick camera jerk!)
	var is_touch_device := DisplayServer.is_touchscreen_available() or OS.get_name() in ["iOS", "Android"]
	if event is InputEventMouseMotion:
		if is_touch_device and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			apply_look_delta(event.relative.x, event.relative.y)
		elif _dragging_mouse:
			var d: Vector2 = event.position - _last_mouse
			_last_mouse = event.position
			apply_look_delta(d.x * 1.45, d.y * 1.45)
	elif event is InputEventMouseButton:
		if is_touch_device:
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				_dragging_mouse = true
				_last_mouse = mb.position
			else:
				_dragging_mouse = false
	elif event.is_action_pressed("crouch"):
		toggle_crouch()


func _physics_process(delta: float) -> void:
	_idle_phase += delta
	if _coffee_anim_t >= 0.0:
		_update_coffee_anim(delta)
	if _chore_t >= 0.0:
		_update_chore_anim(delta)

	# Smooth responsive look damping (instant feel on iPhone touch without robotic snaps)
	_smooth_yaw = lerp_angle(_smooth_yaw, yaw, minf(1.0, delta * 28.0))
	_smooth_pitch = lerpf(_smooth_pitch, pitch, minf(1.0, delta * 28.0))

	if not active_hiding_spot.is_empty():
		# Smooth tween slide into hiding spot instead of instant teleport!
		_hiding_blend = minf(1.0, _hiding_blend + delta * 5.2)
		var eased := 1.0 - pow(1.0 - _hiding_blend, 3.0)
		global_position = _hiding_origin_pos.lerp(_hiding_target_pos, eased)
		var target_h: float = active_hiding_spot.get("eye_height", 0.96)
		_eye_height = lerpf(_eye_height, target_h, minf(1.0, delta * 8.5))
		_strafe_roll = lerpf(_strafe_roll, 0.0, minf(1.0, delta * 8.0))
		noise_level = 0.0
		_sync_camera(delta)
		return

	if not controls_enabled:
		velocity = velocity.lerp(Vector3.ZERO, minf(1.0, delta * 10.0))
		_sync_camera(delta)
		return

	# Playable First-Person 4x4 Ranger Driving Mode (Episode 3 intro highway!)
	if driving_mode:
		var throttle := -(Input.get_axis("move_forward", "move_back") + virtual_move.y)
		var steer_in := Input.get_axis("move_left", "move_right") + virtual_move.x
		var target_spd := clampf(throttle, -0.35, 1.0) * 9.5
		drive_speed = lerpf(drive_speed, target_spd, minf(1.0, delta * 3.2))
		_drive_steer = lerpf(_drive_steer, clampf(steer_in, -1.0, 1.0), minf(1.0, delta * 6.0))
		if absf(drive_speed) > 0.2:
			yaw -= _drive_steer * delta * 0.75 * signf(drive_speed)
			yaw = clampf(yaw, -0.45, 0.45)
		var drv_fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		velocity.x = drv_fwd.x * drive_speed
		velocity.z = drv_fwd.z * drive_speed
		velocity.y = -0.35 if is_on_floor() else maxf(-18.0, velocity.y - 22.0 * delta)
		move_and_slide()
		# Keep truck cleanly within forest road shoulders
		global_position.x = clampf(global_position.x, -2.4, 2.4)
		# Subtle bumpy gravel suspension & steering cockpit visual response
		_eye_height = 1.48 + sin(_idle_phase * (7.0 + absf(drive_speed) * 1.6)) * 0.014 * minf(1.0, absf(drive_speed) / 4.0)
		if cockpit_viewmodel != null:
			# cockpit_viewmodel is already a child of head_pivot (which rotates by _smooth_yaw!) — apply subtle steering lean only!
			cockpit_viewmodel.rotation.y = -_drive_steer * 0.045
			cockpit_viewmodel.rotation.z = -_drive_steer * 0.045
		_sync_camera(delta)
		return

	# Keyboard + mobile joystick movement
	var input_x := Input.get_axis("move_left", "move_right") + virtual_move.x
	var input_z := Input.get_axis("move_forward", "move_back") + virtual_move.y
	var move_vec := Vector2(input_x, input_z)
	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	# Arrow key yaw turn fallback
	if Input.is_key_pressed(KEY_LEFT):
		yaw += delta * 2.1 * sensitivity
	if Input.is_key_pressed(KEY_RIGHT):
		yaw -= delta * 2.1 * sensitivity

	is_running = (Input.is_action_pressed("sprint") or virtual_sprint) and not is_crouching and move_vec.length() > 0.2
	var max_speed := 1.38 if is_crouching else (3.65 if is_running else 2.45)

	var forward := Vector3(-sin(_smooth_yaw), 0.0, -cos(_smooth_yaw))
	var right := Vector3(cos(_smooth_yaw), 0.0, -sin(_smooth_yaw))
	var wish_dir := (right * move_vec.x - forward * move_vec.y)
	if wish_dir.length() > 0.01:
		wish_dir = wish_dir.normalized()

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if flash_strobe != null:
			flash_strobe.light_energy = 16.0 * (_flash_timer / 0.24)

	# Realistic human acceleration / crisp stop inertia + real gravity for stairs & terrain!
	var target_vel := wish_dir * max_speed
	var accel := 10.5 if wish_dir.length() > 0.05 else 14.0
	velocity.x = lerpf(velocity.x, target_vel.x, minf(1.0, delta * accel))
	velocity.z = lerpf(velocity.z, target_vel.z, minf(1.0, delta * accel))
	if is_on_floor():
		velocity.y = -0.35
	else:
		velocity.y = maxf(-18.0, velocity.y - 22.0 * delta)
	move_and_slide()
	# Physically nudge RigidBody3D props (like paint buckets!) when bumping into them!
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var rb := col.get_collider() as RigidBody3D
		if rb != null:
			rb.apply_central_impulse(-col.get_normal() * 1.45)
	# Safety floor rescue if ever below world bounds
	if global_position.y < -10.0:
		global_position.y = 0.2
		velocity.y = 0.0

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var target_eye := 1.02 if is_crouching else 1.62
	_eye_height = lerpf(_eye_height, target_eye, minf(1.0, delta * 9.0))

	# Subtle Fears-to-Fathom strafe roll tilt
	var desired_roll := -move_vec.x * 0.028
	_strafe_roll = lerpf(_strafe_roll, desired_roll, minf(1.0, delta * 7.5))

	# Organic figure-8 head-bob + step audio sync
	if horiz_speed > 0.18:
		var bob_freq := 11.2 if is_running else (6.5 if is_crouching else 8.4)
		_bob_phase += delta * bob_freq
		_step_accum += delta * (bob_freq / PI)
		if _step_accum >= 1.0:
			_step_accum -= 1.0
			if not is_crouching:
				footstep_played.emit(is_running)
		noise_level = 1.0 if is_running else (0.14 if is_crouching else 0.45)
	else:
		noise_level = lerpf(noise_level, 0.0, minf(1.0, delta * 6.0))

	_sync_camera(delta)


func _sync_camera(delta: float) -> void:
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var move_ratio := clampf(horiz_speed / 2.5, 0.0, 1.25)

	# Idle breathing + walking head-bob
	var breath_y := sin(_idle_phase * 1.65) * 0.008
	var breath_x := cos(_idle_phase * 0.85) * 0.005
	var bob_y := sin(_bob_phase * 2.0) * 0.032 * move_ratio
	var bob_x := cos(_bob_phase) * 0.018 * move_ratio

	# Shake trauma decay
	var shake_off := Vector3.ZERO
	var shake_rot := 0.0
	if _shake_trauma > 0.001:
		var s2 := _shake_trauma * _shake_trauma
		shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * 0.032 * s2
		shake_rot = randf_range(-1.0, 1.0) * 0.045 * s2
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 1.8)

	head_pivot.position = Vector3(breath_x + bob_x, _eye_height + breath_y + bob_y, 0.0) + shake_off
	head_pivot.rotation = Vector3(_smooth_pitch, _smooth_yaw, _strafe_roll + shake_rot)

	camera.fov = lerpf(camera.fov, _target_fov, minf(1.0, delta * 6.5))

	# Organic first-person hand/phone sway
	viewmodel_root.position = Vector3(
		-bob_x * 0.65 + sin(_idle_phase * 1.2) * 0.003,
		-bob_y * 0.55 + cos(_idle_phase * 1.7) * 0.003,
		0.0
	)
