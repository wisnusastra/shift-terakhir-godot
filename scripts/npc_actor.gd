class_name NpcActor
extends Node3D

var model_root: Node3D
var anim_player: AnimationPlayer
var flashlight: SpotLight3D
var volumetric_beam: MeshInstance3D
var _flashlight_mount: Node3D
var _current_anim := "Idle"
var _anim_speed := 1.0
var _proc_time := 0.0
var _is_psx_mesh := false
var _step_timer := 0.0
var _wet_steps := false


func setup(model_id: String, face_tex := "", jacket_tex := "", has_flashlight := false, wet_steps := false) -> void:
	_wet_steps = wet_steps
	if model_id.begins_with("psx:"):
		_is_psx_mesh = true
		var char_name := model_id.substr(4)
		var target_h := 1.78 if char_name == "Character#2" else (1.72 if char_name == "Character#3" else 1.66)
		model_root = AssetFactory.spawn_psx_character(char_name, target_h, false)
		add_child(model_root)
	else:
		_is_psx_mesh = false
		model_root = AssetFactory.spawn_glb(model_id)
		add_child(model_root)
		if face_tex != "":
			AssetFactory.apply_character_textures(model_root, face_tex, jacket_tex)

	AssetFactory.add_contact_shadow(self, 0.78, 0.78)

	anim_player = _find_anim_player(model_root)
	if anim_player != null:
		for anim_name in ["Idle", "Walk", "LookAround"]:
			if anim_player.has_animation(anim_name):
				anim_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		play_anim("Idle", 0.0)

	if has_flashlight:
		_flashlight_mount = _find_node_by_name(model_root, "Torso")
		if _flashlight_mount == null:
			_flashlight_mount = model_root
		var torch_holder := Node3D.new()
		torch_holder.position = Vector3(0.24, 1.18, 0.24) if _is_psx_mesh else Vector3(0.28, 0.34, 0.34)
		torch_holder.rotation_degrees = Vector3(7.0, 0.0, 0.0)
		_flashlight_mount.add_child(torch_holder)

		# Small dark flashlight body in hand
		var body_mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.024
		cyl.bottom_radius = 0.018
		cyl.height = 0.20
		body_mi.mesh = cyl
		body_mi.rotation_degrees.x = 90.0
		body_mi.position.z = -0.05
		body_mi.material_override = AssetFactory.make_solid_material(Color(0.10, 0.11, 0.13), 0.35, 0.6)
		torch_holder.add_child(body_mi)

		flashlight = SpotLight3D.new()
		flashlight.light_color = Color(1.0, 0.94, 0.80)
		flashlight.light_energy = 0.0
		flashlight.spot_range = 14.0
		flashlight.spot_angle = 30.0
		flashlight.spot_angle_attenuation = 1.4
		flashlight.shadow_enabled = true
		# SpotLight3D points along -Z in Godot, while our character faces +Z
		flashlight.rotation_degrees.y = 180.0
		torch_holder.add_child(flashlight)

		volumetric_beam = AssetFactory.create_volumetric_beam(5.8, 1.35, Color(1.0, 0.95, 0.82), 0.22)
		volumetric_beam.visible = false
		torch_holder.add_child(volumetric_beam)


func _process(delta: float) -> void:
	if not _is_psx_mesh or model_root == null or not visible:
		return
	_proc_time += delta * _anim_speed
	match _current_anim:
		"Walk":
			var phase := _proc_time * 7.2
			model_root.position.y = absf(sin(phase)) * 0.055
			model_root.rotation.z = sin(phase) * 0.032
			model_root.rotation.x = 0.045
			model_root.rotation.y = sin(phase) * 0.04
			model_root.scale = Vector3.ONE
		"LookAround":
			var sweep := sin(_proc_time * 1.45)
			model_root.position.y = sin(_proc_time * 2.1) * 0.01
			model_root.rotation.y = lerpf(model_root.rotation.y, sweep * 0.42, minf(1.0, delta * 5.0))
			model_root.rotation.z = lerpf(model_root.rotation.z, sweep * 0.025, minf(1.0, delta * 5.0))
			model_root.rotation.x = lerpf(model_root.rotation.x, 0.02, minf(1.0, delta * 5.0))
			model_root.scale = Vector3.ONE
		_:
			# Subtle creepy PSX breathing idle
			var breath := sin(_proc_time * 1.8)
			model_root.position.y = lerpf(model_root.position.y, 0.0, minf(1.0, delta * 6.0))
			model_root.rotation.z = lerpf(model_root.rotation.z, sin(_proc_time * 0.85) * 0.012, minf(1.0, delta * 5.0))
			model_root.rotation.x = lerpf(model_root.rotation.x, 0.0, minf(1.0, delta * 6.0))
			model_root.rotation.y = lerpf(model_root.rotation.y, 0.0, minf(1.0, delta * 5.0))
			model_root.scale = Vector3(1.0 + breath * 0.008, 1.0 + breath * 0.012, 1.0 + breath * 0.008)


func set_flashlight_on(on: bool, energy := 5.8) -> void:
	if flashlight != null:
		flashlight.light_energy = energy if on else 0.0
	if volumetric_beam != null:
		volumetric_beam.visible = on


func play_anim(anim_name: String, blend := 0.22, speed := 1.0) -> void:
	_anim_speed = speed
	if _is_psx_mesh:
		_current_anim = anim_name
		return
	if anim_player == null or not anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name:
		anim_player.speed_scale = speed
		return
	_current_anim = anim_name
	anim_player.play(anim_name, blend, speed)


func face_point(world_target: Vector3, delta: float, turn_speed := 6.5) -> void:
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
	if dist < 0.09:
		play_anim("Idle", 0.25)
		return true

	var step := minf(dist, speed * delta)
	global_position += (diff / dist) * step
	face_point(target, delta, 7.5)
	play_anim("Walk", 0.2, clampf(speed / 1.45, 0.72, 1.45))

	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = clampf(0.62 / maxf(speed, 0.6), 0.34, 0.74)
		if sound_mgr != null and step_parent != null:
			sound_mgr.play_3d(
				step_parent,
				global_position + Vector3(0, 0.1, 0),
				"sfx_footstep_wet" if _wet_steps else "sfx_footstep_dry",
				-0.5 if _wet_steps else -8.0,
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


func _find_node_by_name(node: Node, target_name: String) -> Node3D:
	if node.name == target_name and node is Node3D:
		return node as Node3D
	for c in node.get_children():
		var found := _find_node_by_name(c, target_name)
		if found != null:
			return found
	return null
