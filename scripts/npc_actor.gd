class_name NpcActor
extends Node3D

var model_root: Node3D
var anim_player: AnimationPlayer
var skeleton: Skeleton3D
var flashlight: SpotLight3D
var volumetric_beam: MeshInstance3D
var _flashlight_mount: Node3D
var _current_anim := ""
var _step_timer := 0.0
var _wet_steps := false
var _use_sneak := false
var _path_queue: Array[Vector3] = []
var _gesture_timer := 0.0
var _gesture_name := ""


func set_path(points: Array) -> void:
	_path_queue.clear()
	for p in points:
		_path_queue.append(p)


func follow_path(speed: float, delta: float, sound_mgr: SoundManager = null, step_parent: Node3D = null) -> bool:
	if _path_queue.is_empty():
		play_anim("Idle", 0.25)
		return true
	var next_pt: Vector3 = _path_queue[0]
	if move_towards(next_pt, speed, delta, sound_mgr, step_parent):
		_path_queue.pop_front()
		if _path_queue.is_empty():
			return true
	return false


func trigger_gesture(gname: String, duration := 1.1) -> void:
	_gesture_name = gname
	_gesture_timer = duration
	if anim_player != null and anim_player.has_animation(gname):
		play_anim(gname, 0.12)


func _process(delta: float) -> void:
	if _gesture_timer > 0.0 and model_root != null:
		_gesture_timer = maxf(0.0, _gesture_timer - delta)
		var pulse := sin(_gesture_timer * 18.0)
		if _gesture_name == "Knock":
			model_root.rotation.x = 0.08 + pulse * 0.07
		elif _gesture_name == "Startle":
			model_root.rotation.x = -0.10 * (_gesture_timer / 1.0)
		elif _gesture_name == "CaughtReach":
			model_root.rotation.x = 0.16
		if _gesture_timer <= 0.0:
			model_root.rotation.x = 0.0
			_gesture_name = ""


func setup(model_id: String, face_tex := "", jacket_tex := "", has_flashlight := false, wet_steps := false) -> void:
	_wet_steps = wet_steps
	if model_id.begins_with("mixamo:"):
		var mfname := model_id.substr(7)
		model_root = AssetFactory.spawn_f2f("mixamo/" + mfname, 1.0)
		add_child(model_root)
	elif model_id.begins_with("rigged:"):
		var fname := model_id.substr(7)
		model_root = AssetFactory.spawn_psx_rigged(fname)
		add_child(model_root)
	elif model_id.begins_with("psx:"):
		var char_name := model_id.substr(4)
		model_root = AssetFactory.spawn_psx_character(char_name, 1.74, false)
		add_child(model_root)
	else:
		model_root = AssetFactory.spawn_glb(model_id)
		add_child(model_root)
		if face_tex != "":
			AssetFactory.apply_character_textures(model_root, face_tex, jacket_tex)

	AssetFactory.add_contact_shadow(self, 0.78, 0.78)

	anim_player = _find_anim_player(model_root)
	skeleton = _find_skeleton(model_root)
	if anim_player != null:
		for anim_name in ["Idle", "Walk", "Sneak", "LookAround", "Talk", "Ritual"]:
			if anim_player.has_animation(anim_name):
				anim_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		play_anim("Idle", 0.0)

	if has_flashlight:
		# Attach flashlight cleanly to Chest / Mixamo Spine2 bone if rigged so the beam moves naturally with posture!
		var torch_holder := Node3D.new()
		var chest_bone := ""
		if skeleton != null:
			for cand in ["Chest", "mixamorig:Spine2", "Spine2"]:
				if skeleton.find_bone(cand) != -1:
					chest_bone = cand
					break
		if skeleton != null and chest_bone != "":
			var ba := BoneAttachment3D.new()
			ba.bone_name = chest_bone
			skeleton.add_child(ba)
			ba.add_child(torch_holder)
			torch_holder.position = Vector3(-0.22, -0.04, 0.28)
			torch_holder.rotation_degrees = Vector3(8.0, 0.0, 0.0)
			_flashlight_mount = ba
		else:
			_flashlight_mount = model_root
			torch_holder.position = Vector3(0.24, 1.18, 0.26)
			torch_holder.rotation_degrees = Vector3(7.0, 0.0, 0.0)
			_flashlight_mount.add_child(torch_holder)

		var body_mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.022
		cyl.bottom_radius = 0.017
		cyl.height = 0.19
		body_mi.mesh = cyl
		body_mi.rotation_degrees.x = 90.0
		body_mi.position.z = -0.05
		body_mi.material_override = AssetFactory.make_solid_material(Color(0.10, 0.11, 0.13), 0.35, 0.6)
		torch_holder.add_child(body_mi)

		flashlight = SpotLight3D.new()
		flashlight.light_color = Color(1.0, 0.94, 0.80)
		flashlight.light_energy = 0.0
		flashlight.spot_range = 14.5
		flashlight.spot_angle = 30.0
		flashlight.spot_angle_attenuation = 1.4
		flashlight.shadow_enabled = true
		flashlight.rotation_degrees.y = 180.0
		torch_holder.add_child(flashlight)

		volumetric_beam = AssetFactory.create_volumetric_beam(5.8, 1.35, Color(1.0, 0.95, 0.82), 0.22)
		volumetric_beam.visible = false
		torch_holder.add_child(volumetric_beam)


func set_sneak_mode(sneak: bool) -> void:
	_use_sneak = sneak


func set_flashlight_on(on: bool, energy := 5.8) -> void:
	if flashlight != null:
		flashlight.light_energy = energy if on else 0.0
	if volumetric_beam != null:
		volumetric_beam.visible = on


func play_anim(anim_name: String, blend := 0.26, speed := 1.0) -> void:
	if anim_player == null:
		return
	var target_anim := anim_name
	if not anim_player.has_animation(target_anim):
		if target_anim == "Sneak" and anim_player.has_animation("Walk"):
			target_anim = "Walk"
		else:
			return
	if _current_anim == target_anim:
		anim_player.speed_scale = speed
		return
	_current_anim = target_anim
	anim_player.play(target_anim, blend, speed)


func face_point(world_target: Vector3, delta: float, turn_speed := 5.8) -> void:
	var dir := world_target - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0004:
		return
	var desired_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, minf(1.0, delta * turn_speed))


func move_towards(target: Vector3, speed: float, delta: float, sound_mgr: SoundManager = null, step_parent: Node3D = null) -> bool:
	var diff := target - global_position
	diff.y = 0.0
	var dist := diff.length()
	if dist < 0.10:
		play_anim("Idle", 0.30)
		return true

	var step := minf(dist, speed * delta)
	global_position += (diff / dist) * step
	face_point(target, delta, 6.2)
	var walk_anim := "Sneak" if _use_sneak else "Walk"
	play_anim(walk_anim, 0.24, clampf(speed / 1.35, 0.72, 1.40))

	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = clampf(0.60 / maxf(speed, 0.6), 0.36, 0.72)
		if sound_mgr != null and step_parent != null:
			sound_mgr.play_3d(
				step_parent,
				global_position + Vector3(0, 0.08, 0),
				"sfx_footstep_wet" if _wet_steps else "sfx_footstep_dry",
				-2.5 if _wet_steps else -9.0,
				15.0
			)
	return false


func get_head_world_pos() -> Vector3:
	return global_position + Vector3(0.0, 1.58, 0.0)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null
