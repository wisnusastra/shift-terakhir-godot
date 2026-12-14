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
	max_slides = 6

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.65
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

	# Smooth angular damping removes stiff robotic camera snaps
	_smooth_yaw = lerp_angle(_smooth_yaw, yaw, minf(1.0, delta * 24.0))
	_smooth_pitch = lerpf(_smooth_pitch, pitch, minf(1.0, delta * 24.0))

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
			cockpit_viewmodel.rotation.y = _smooth_yaw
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

	# Realistic human acceleration / friction inertia + real gravity for stairs & forest terrain!
	var target_vel := wish_dir * max_speed
	var accel := 9.5 if wish_dir.length() > 0.05 else 11.0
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
