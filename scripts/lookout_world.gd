class_name LookoutWorld
extends Node3D

# Episode 3 World: Menara Pantau 07 — Hutan Larangan (inspired by Ironbark Lookout, original Indonesian forest lore)

var world_env: WorldEnvironment
var sun_moon_light: DirectionalLight3D
var cabin_light: OmniLight3D
var desk_lantern_light: OmniLight3D
var gen_light: OmniLight3D
var campfire_light: OmniLight3D
var ritual_fire_light: OmniLight3D
var skull_candle_light: OmniLight3D
var pickup_headlight: SpotLight3D

# Interactive & animated world props
var tower_door_pivot: Node3D
var _door_open := false
var _door_angle := 0.0

var ranger_darman: Node3D
var ranger_pickup: Node3D
var warung_truck_node: Node3D
var _warung_truck_body: StaticBody3D
var generator_node: Node3D
var fire_finder_node: Node3D
var camera_pickup_node: Node3D
var skull_omen_group: Node3D
var camp_logbook_node: Node3D
var ritual_group: Node3D
var ritual_cultists: Array[Node3D] = []
var _ritual_flames: Array[Node3D] = []
var _ritual_cultists_spawned := false
var stalker_cultist: Node3D
var _stalker_mesh_spawned := false
var stalker_anim: AnimationPlayer
var stalker_torch_light: OmniLight3D
var stalker_torch_enabled := true

var _flicker_t := 0.0
var _power_on := true
var _time_mode := "dusk"
var _is_built := false


func _ready() -> void:
	pass


func build_world_async(hud: HudManager = null) -> void:
	if _is_built:
		return
	_is_built = true
	_build_environment()
	if hud != null:
		hud.show_loading("● MEMUAT HUTAN GUNUNG RANGGA (1/5)...")
	await get_tree().process_frame
	_build_forest_terrain_and_woods()
	if hud != null:
		hud.show_loading("● MEMUAT WARUNG & POS GERBANG (2/5)...")
	await get_tree().process_frame
	_build_roadside_warung()
	_build_gatehouse_south()
	if hud != null:
		hud.show_loading("● MEMBANGUN MENARA PANTAU 07 (3/5)...")
	await get_tree().process_frame
	_build_generator_shed()
	_build_fire_lookout_tower()
	if hud != null:
		hud.show_loading("● MEMUAT SEKTOR UTARA & ALTAR (4/5)...")
	await get_tree().process_frame
	_build_skull_omen()
	_build_abandoned_camp_north()
	_build_ritual_clearing_north()
	_build_stalker_cultist()
	set_time_of_day("dusk")
	if hud != null:
		hud.show_loading("● MENYIAPKAN RADIO VHF (5/5)...")
	await get_tree().process_frame


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = AssetFactory.make_psx_day_sky(0.68)
	env.background_energy_multiplier = 0.68
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.30, 0.22)
	env.ambient_light_energy = 0.50
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.32, 0.22, 0.16)
	env.fog_density = 0.014
	world_env.environment = env
	add_child(world_env)

	sun_moon_light = DirectionalLight3D.new()
	sun_moon_light.rotation_degrees = Vector3(-22.0, -38.0, 0.0)
	sun_moon_light.light_color = Color(1.0, 0.68, 0.40)
	sun_moon_light.light_energy = 1.05
	sun_moon_light.shadow_enabled = true
	add_child(sun_moon_light)


func _build_forest_terrain_and_woods() -> void:
	var needle_mat := AssetFactory.make_ep3_material("I_ground_needle.png", Vector3(28.0, 32.0, 1.0), 0.94)
	var dirt_mat := AssetFactory.make_ep3_material("I_path_dirt.png", Vector3(2.4, 24.0, 1.0), 0.92)
	var leaf_mat := AssetFactory.make_ep3_material("forestleaves.png", Vector3(6.0, 6.0, 1.0), 0.94)

	# Large solid forest floor collider extending South to Roadside Warung Kopi Gunung (z=-55..78)
	AssetFactory.make_box_collider(self, Vector3(115.0, 0.4, 142.0), Vector3(0.0, -0.20, 12.0), needle_mat, true, false)

	# Main forest dirt road from Roadside Warung (z=70) -> South Gate (z=26) -> Tower (z=0) -> stops naturally at North Camp (z=-19.5, NOT cutting sharply into ritual clearing!)
	AssetFactory.make_box_collider(self, Vector3(4.6, 0.03, 91.5), Vector3(0.0, 0.006, 26.25), dirt_mat, false)
	# Side branch path to Generator Shed (x=-6.8, z=6.5)
	AssetFactory.make_box_collider(self, Vector3(6.5, 0.03, 2.2), Vector3(-3.8, 0.008, 6.5), dirt_mat, false)
	# Organic forest clearing leaf patches around Tower base & North Camp (avoid hard rectangle in front of ritual altar!)
	AssetFactory.make_box_collider(self, Vector3(13.0, 0.02, 13.0), Vector3(0.0, 0.003, 0.0), leaf_mat, false)

	# Invisible boundary perimeter so player stays inside playable forest corridor & clearings
	AssetFactory.make_box_collider(self, Vector3(1.0, 6.0, 124.0), Vector3(-16.5, 3.0, 16.0), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(1.0, 6.0, 124.0), Vector3(16.5, 3.0, 16.0), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(36.0, 6.0, 1.0), Vector3(0.0, 3.0, 74.5), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(36.0, 6.0, 1.0), Vector3(0.0, 3.0, -39.0), null, true, false)

	# GPU-INSTANCED MultiMeshInstance3D FOREST CANOPY (150+ trees, ferns, rocks & logs in ~10 draw calls — instant load & 60 FPS on iPhone!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7072026
	var xforms_pine: Array[Transform3D] = []
	var xforms_dead: Array[Transform3D] = []
	var xforms_psx_pine: Array[Transform3D] = []
	var xforms_broadleaf: Array[Transform3D] = []
	var xforms_deciduous: Array[Transform3D] = []
	var xforms_fern: Array[Transform3D] = []
	var xforms_grass: Array[Transform3D] = []
	var xforms_rock: Array[Transform3D] = []
	var xforms_log: Array[Transform3D] = []
	var xforms_bush: Array[Transform3D] = []

	for i in range(96):
		var angle := (float(i) / 96.0) * TAU + rng.randf_range(-0.08, 0.08)
		var ring := 1 if i < 38 else (2 if i < 72 else 3)
		var radius := rng.randf_range(12.5, 19.0) if ring == 1 else (rng.randf_range(20.0, 32.0) if ring == 2 else rng.randf_range(33.0, 48.0))
		var tx := cos(angle) * radius
		var tz := sin(angle) * radius - 4.0
		# Keep playable road, tower pad, generator shed, camp, and North ritual sightline clean!
		if absf(tx) < 5.2 and tz > -35.0 and tz < 32.0:
			continue
		if Vector2(tx - 5.4, tz - 12.2).length() < 4.5:
			continue
		if Vector2(tx + 6.8, tz - 6.5).length() < 4.8:
			continue
		if Vector2(tx, tz + 29.0).length() < 8.0:
			continue
		if Vector2(tx - 2.0, tz + 20.5).length() < 5.5:
			continue
		var yaw_r := deg_to_rad(rng.randf_range(0.0, 360.0))
		var roll := rng.randf()
		if roll < 0.58:
			var s := rng.randf_range(0.95, 1.45)
			xforms_pine.append(Transform3D(Basis(Vector3.UP, yaw_r).scaled(Vector3.ONE * s), Vector3(tx, 0.0, tz)))
		elif roll < 0.74:
			var s := rng.randf_range(0.85, 1.25)
			xforms_dead.append(Transform3D(Basis(Vector3.UP, yaw_r).scaled(Vector3.ONE * s), Vector3(tx, 0.0, tz)))
		else:
			var s := rng.randf_range(0.46, 0.64)
			xforms_psx_pine.append(Transform3D(Basis(Vector3.UP, yaw_r).scaled(Vector3.ONE * s), Vector3(tx, 0.0, tz)))

	# Extra dense backdrop wall of tall pines behind the North Ritual Altar so horizon is 100% solid forest
	for bx in [-26.0, -20.0, -14.0, -8.5, -3.5, 2.5, 8.0, 14.0, 20.0, 26.0]:
		var s := rng.randf_range(1.25, 1.65)
		xforms_pine.append(Transform3D(Basis(Vector3.UP, deg_to_rad(bx * 21.0)).scaled(Vector3.ONE * s), Vector3(bx, 0.0, -39.5 + rng.randf_range(-2.5, 2.5))))

	# Rocks, fallen logs, dry bushes & tree stumps along forest trails
	for rpos in [
		Vector3(-5.8, 0.0, 17.0), Vector3(6.8, 0.0, 19.0), Vector3(-6.2, 0.0, -6.5),
		Vector3(6.4, 0.0, -9.0), Vector3(-7.4, 0.0, -18.0), Vector3(8.0, 0.0, -23.0),
		Vector3(-6.5, 0.0, -31.5), Vector3(6.8, 0.0, -31.0),
	]:
		var s := rng.randf_range(0.85, 1.35)
		xforms_rock.append(Transform3D(Basis(Vector3.UP, deg_to_rad(rng.randf_range(0.0, 360.0))).scaled(Vector3.ONE * s), rpos))

	for lpos in [
		[Vector3(-6.4, 0.0, 12.0), 32.0],
		[Vector3(6.8, 0.0, -2.5), -48.0],
		[Vector3(-5.8, 0.0, -14.0), 65.0],
		[Vector3(7.2, 0.0, -27.5), 14.0],
	]:
		xforms_log.append(Transform3D(Basis(Vector3.UP, deg_to_rad(float(lpos[1]))).scaled(Vector3.ONE * 0.85), lpos[0]))

	for bpos in [
		Vector3(-4.2, 0.0, 21.0), Vector3(4.5, 0.0, 16.0), Vector3(-4.8, 0.0, -4.0),
		Vector3(4.8, 0.0, -12.0), Vector3(-4.4, 0.0, -22.5), Vector3(6.2, 0.0, -16.5),
	]:
		xforms_bush.append(Transform3D(Basis().scaled(Vector3.ONE * 0.9), bpos))

	# REAL ALPHA-TEXTURED BROADLEAF OAK, DECIDUOUS TREES, FERNS & DRY GRASS lining the entire forestry highway & clearings!
	for rz in [32.0, 37.0, 42.0, 47.0, 52.0, 57.0, 62.0, 68.0]:
		for side in [-1.0, 1.0]:
			if rz >= 59.0 and side < 0.0:
				continue  # Keep Warung Kopi Gunung clearing open on West side!
			var idx_pick := (int(rz) + (1 if side > 0.0 else 0)) % 3
			var tpos := Vector3(side * rng.randf_range(5.8, 9.6), 0.0, rz)
			var tyaw := deg_to_rad(rng.randf_range(0.0, 360.0))
			if idx_pick == 0:
				xforms_broadleaf.append(Transform3D(Basis(Vector3.UP, tyaw).scaled(Vector3.ONE * rng.randf_range(0.88, 1.15)), tpos))
			elif idx_pick == 1:
				xforms_deciduous.append(Transform3D(Basis(Vector3.UP, tyaw).scaled(Vector3.ONE * rng.randf_range(0.85, 1.10)), tpos))
			else:
				xforms_pine.append(Transform3D(Basis(Vector3.UP, tyaw).scaled(Vector3.ONE * rng.randf_range(1.0, 1.35)), tpos))

			var fpos := Vector3(side * rng.randf_range(3.0, 4.5), 0.0, rz + rng.randf_range(-1.8, 1.8))
			var fyaw := deg_to_rad(rng.randf_range(0.0, 360.0))
			var fs := rng.randf_range(0.9, 1.35)
			if int(rz) % 2 == 0:
				xforms_fern.append(Transform3D(Basis(Vector3.UP, fyaw).scaled(Vector3.ONE * fs), fpos))
			else:
				xforms_grass.append(Transform3D(Basis(Vector3.UP, fyaw).scaled(Vector3.ONE * fs), fpos))

	# Extra alpha-textured forest ferns around Menara 07, Generator Shed, and North Camp!
	for fpos in [
		Vector3(-4.0, 0.0, 10.5), Vector3(-4.4, 0.0, 2.5), Vector3(4.4, 0.0, 4.0),
		Vector3(4.8, 0.0, -5.5), Vector3(-4.2, 0.0, -10.5), Vector3(3.8, 0.0, -15.5),
		Vector3(-3.5, 0.0, -19.0), Vector3(5.6, 0.0, -22.5), Vector3(-4.5, 0.0, -25.5),
		Vector3(4.5, 0.0, -26.5),
	]:
		xforms_fern.append(Transform3D(Basis(Vector3.UP, deg_to_rad(rng.randf_range(0.0, 360.0))).scaled(Vector3.ONE * rng.randf_range(0.95, 1.35)), fpos))

	# Commit all 10 foliage/nature species as ultra-fast GPU MultiMeshInstance3D batches!
	_add_glb_multimesh("env/VEG_Pine_B.glb", xforms_pine)
	_add_glb_multimesh("env/VEG_DeadTree_B.glb", xforms_dead)
	_add_glb_multimesh("tree_pine.glb", xforms_psx_pine, true, "A_LOD2")
	_add_glb_multimesh("custom/ep3_broadleaf_tree.glb", xforms_broadleaf)
	_add_glb_multimesh("custom/ep3_deciduous_tree.glb", xforms_deciduous)
	_add_glb_multimesh("custom/ep3_fern_clump.glb", xforms_fern)
	_add_glb_multimesh("env/VEG_Grass_Dry.glb", xforms_grass)
	_add_glb_multimesh("env/RCK_Boulder_M.glb", xforms_rock)
	_add_glb_multimesh("env/VEG_Log_B.glb", xforms_log)
	_add_glb_multimesh("env/VEG_Bush_Dry.glb", xforms_bush)

	# Wooden utility poles carrying forestry power cable from South Gate -> Generator Shed -> Menara 07!
	var pole_pts := [Vector3(-4.8, 0.0, 25.0), Vector3(-5.6, 0.0, 15.5), Vector3(-6.8, 0.0, 7.2)]
	for pp in pole_pts:
		var wp := AssetFactory.spawn_f2f("city/pole_wood.glb", 0.85)
		wp.position = pp
		add_child(wp)
	for i in range(pole_pts.size() - 1):
		AssetFactory.add_power_wire(self, pole_pts[i] + Vector3(0, 6.2, 0), pole_pts[i + 1] + Vector3(0, 6.2, 0), 0.42)
	AssetFactory.add_power_wire(self, Vector3(-6.8, 6.0, 7.2), Vector3(-2.3, 6.8, 2.3), 0.35)


func _add_glb_multimesh(rel_path: String, transforms: Array[Transform3D], use_psx_prop := false, lod_filter := "") -> void:
	if transforms.is_empty():
		return
	var proto: Node3D = AssetFactory.spawn_psx_prop(rel_path, 1.0, lod_filter) if use_psx_prop else AssetFactory.spawn_ep3(rel_path, 1.0)
	if proto == null:
		return
	var mesh_entries: Array[Dictionary] = []
	_collect_visible_meshes(proto, Transform3D.IDENTITY, mesh_entries)
	for entry in mesh_entries:
		var mi: MeshInstance3D = entry["mi"]
		var local_xf: Transform3D = entry["xf"]
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi.mesh
		mm.instance_count = transforms.size()
		for idx in range(transforms.size()):
			mm.set_instance_transform(idx, transforms[idx] * local_xf)
		mmi.multimesh = mm
		# Disable shadow casting on instanced forest foliage so iOS Metal never stalls on 200k+ shadow triangles!
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.material_override != null:
			mmi.material_override = mi.material_override
		add_child(mmi)
	proto.queue_free()


func _collect_visible_meshes(node: Node, parent_xf: Transform3D, out: Array[Dictionary]) -> void:
	var xf := parent_xf
	if node is Node3D:
		var n3 := node as Node3D
		if not n3.visible:
			return
		xf = parent_xf * n3.transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.visible:
			out.append({"mi": mi, "xf": xf})
	for c in node.get_children():
		_collect_visible_meshes(c, xf, out)


func _apply_mat_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_apply_mat_recursive(c, mat)


func _build_roadside_warung() -> void:
	# Cozy Fears-to-Fathom roadside "WARUNG KOPI GUNUNG" stop before driving into Hutan Larangan! (z = 64)
	var wall_mat := AssetFactory.make_ep3_material("I_wood_board_batten.png", Vector3(2.4, 1.2, 1.0), 0.88)
	var roof_mat := AssetFactory.make_f2f_material("corrugated_metal.png", Vector3(3.0, 2.0, 1.0), 0.72, 0.30)
	var beam_mat := AssetFactory.make_ep3_material("I_wood_beam.png", Vector3(1.0, 2.0, 1.0), 0.88)
	var wood_cnt := AssetFactory.make_ep3_material("I_wood_interior.png", Vector3(2.0, 1.0, 1.0), 0.82)

	# Warung building & warm open-front serving counter at West shoulder (x = -5.6, z = 64.5)
	AssetFactory.make_box_collider(self, Vector3(4.4, 2.8, 5.2), Vector3(-6.2, 1.4, 64.5), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(6.4, 0.16, 6.2), Vector3(-5.2, 2.88, 64.5), roof_mat, false)
	for pz in [61.8, 67.2]:
		AssetFactory.make_box_collider(self, Vector3(0.14, 2.8, 0.14), Vector3(-2.4, 1.4, pz), beam_mat)
	# Serving counter + glazed stoneware coffee mug + warm lantern + missing poster + wooden bench
	AssetFactory.make_box_collider(self, Vector3(0.75, 0.96, 3.6), Vector3(-3.55, 0.48, 64.5), wood_cnt)
	var mug := AssetFactory.spawn_f2f("props/f2f_coffee_mug.glb", 1.15)
	mug.position = Vector3(-3.35, 0.97, 64.2)
	add_child(mug)
	var w_kettle := AssetFactory.spawn_f2f("props/ph_vintage_electric_kettle.glb", 0.92)
	w_kettle.position = Vector3(-3.45, 0.97, 63.7)
	w_kettle.rotation_degrees.y = 65.0
	add_child(w_kettle)
	var w_chair := AssetFactory.spawn_f2f("props/ph_monobloc_chair.glb", 0.95)
	w_chair.position = Vector3(-2.65, 0.0, 63.6)
	w_chair.rotation_degrees.y = -72.0
	add_child(w_chair)
	AssetFactory.add_mesh_bounds_collider(self, w_chair, 0.04)
	var poster := AssetFactory.spawn_ep3("env/PRP_Poster_Missing.glb", 0.45)
	poster.position = Vector3(-3.98, 1.65, 66.2)
	poster.rotation_degrees.y = 90.0
	add_child(poster)
	var w_lantern := AssetFactory.spawn_ep3("env/PRP_Lantern_Gas.glb", 0.25)
	w_lantern.position = Vector3(-3.35, 1.00, 65.3)
	add_child(w_lantern)
	var wl := OmniLight3D.new()
	wl.position = Vector3(-2.8, 2.35, 64.5)
	wl.light_color = Color(1.0, 0.78, 0.42)
	wl.light_energy = 3.2
	wl.omni_range = 14.0
	add_child(wl)

	# Player's detailed FanZero 4x4 Pickup (spare tire + red jerrycan!) parked outside Warung facing North (-Z)
	warung_truck_node = AssetFactory.spawn_f2f("vehicles/fz_pickup.glb", 1.0)
	warung_truck_node.position = Vector3(0.2, 0.0, 61.5)
	warung_truck_node.rotation_degrees.y = 90.0
	add_child(warung_truck_node)
	AssetFactory.add_contact_shadow(warung_truck_node, 4.9, 2.2)
	# Separate toggleable collider disabled cleanly when player enters 4x4 driving mode!
	_warung_truck_body = StaticBody3D.new()
	_warung_truck_body.position = Vector3(0.2, 0.9, 61.5)
	var wt_col := CollisionShape3D.new()
	var wt_box := BoxShape3D.new()
	wt_box.size = Vector3(2.1, 1.8, 4.7)
	wt_col.shape = wt_box
	_warung_truck_body.add_child(wt_col)
	add_child(_warung_truck_body)


func set_warung_truck_active(active: bool) -> void:
	if warung_truck_node != null:
		warung_truck_node.visible = active
	if _warung_truck_body != null:
		for c in _warung_truck_body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = not active


func _build_gatehouse_south() -> void:
	var wood_wall := AssetFactory.make_ep3_material("I_wood_board_batten.png", Vector3(2.0, 1.2, 1.0), 0.88)
	var roof_mat := AssetFactory.make_ep3_material("I_shingle_brown.png", Vector3(2.0, 2.0, 1.0), 0.90)
	var beam_mat := AssetFactory.make_ep3_material("I_wood_beam.png", Vector3(1.0, 2.0, 1.0), 0.88)
	var gate_red := AssetFactory.make_solid_material(Color(0.76, 0.16, 0.14), 0.55)
	var gate_white := AssetFactory.make_solid_material(Color(0.92, 0.90, 0.86), 0.55)

	# Forestry Ranger Gate Booth (west side of South Gate at x=-3.6, z=25.5)
	AssetFactory.make_box_collider(self, Vector3(2.6, 2.5, 2.4), Vector3(-3.6, 1.25, 25.5), wood_wall)
	AssetFactory.make_box_collider(self, Vector3(3.1, 0.22, 2.9), Vector3(-3.6, 2.58, 25.5), roof_mat, false)

	# Missing person poster pinned right on the gatehouse front wall!
	var poster := AssetFactory.spawn_ep3("env/PRP_Poster_Missing.glb", 0.42)
	poster.position = Vector3(-2.28, 1.55, 25.5)
	poster.rotation_degrees.y = 90.0
	add_child(poster)

	# Warm gas lantern hanging by the gatehouse window
	var gate_lantern := AssetFactory.spawn_ep3("env/PRP_Lantern_Gas.glb", 0.24)
	gate_lantern.position = Vector3(-2.12, 1.82, 24.75)
	add_child(gate_lantern)
	var gl := OmniLight3D.new()
	gl.position = Vector3(-1.9, 2.0, 24.75)
	gl.light_color = Color(1.0, 0.78, 0.44)
	gl.light_energy = 2.1
	gl.omni_range = 10.5
	add_child(gl)

	# Forest Barrier Posts & Open Red/White Gate Arm
	AssetFactory.make_box_collider(self, Vector3(0.22, 1.2, 0.22), Vector3(-2.1, 0.6, 24.4), beam_mat)
	AssetFactory.make_box_collider(self, Vector3(0.22, 1.2, 0.22), Vector3(2.5, 0.6, 24.4), beam_mat)
	AssetFactory.make_box_collider(self, Vector3(0.10, 0.12, 3.8), Vector3(2.4, 1.1, 22.8), gate_red, false)
	AssetFactory.make_box_collider(self, Vector3(0.11, 0.13, 1.2), Vector3(2.4, 1.1, 22.8), gate_white, false)

	# Wooden Warning Signboard with Real Weathered Indonesian Forestry Warning Placard (post cleanly supports from below!)
	AssetFactory.make_box_collider(self, Vector3(0.14, 1.32, 0.14), Vector3(3.0, 0.66, 23.2), beam_mat)
	AssetFactory.make_box_collider(self, Vector3(1.5, 0.85, 0.10), Vector3(3.0, 1.65, 23.2), wood_wall, false)
	var sign_face := MeshInstance3D.new()
	var sign_q := QuadMesh.new()
	sign_q.size = Vector2(1.44, 0.78)
	sign_face.mesh = sign_q
	sign_face.position = Vector3(3.0, 1.65, 23.265)
	sign_face.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/forest_warning_sign.png", Vector3.ONE, 0.82)
	add_child(sign_face)

	# Gatekeeper Pak Darman (custom Blender rigged Ranger NPC playing Idle + solid body collider!)
	ranger_darman = AssetFactory.spawn_ep3("custom/ep3_ranger_darman.glb", 1.0)
	ranger_darman.position = Vector3(-1.55, 0.0, 25.3)
	ranger_darman.rotation_degrees.y = 65.0
	add_child(ranger_darman)
	AssetFactory.make_box_collider(self, Vector3(0.55, 1.78, 0.55), Vector3(-1.55, 0.89, 25.3), null, true, false)
	var d_anim := ranger_darman.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if d_anim != null and d_anim.has_animation("Idle"):
		d_anim.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		d_anim.play("Idle")

	# Park Ranger Pak Darman's 4x4 Mountain SUV (FanZero todoterreno!) parked beside Pos Gerbang Selatan!
	var gate_suv := AssetFactory.spawn_f2f("vehicles/fz_suv.glb", 1.0)
	gate_suv.position = Vector3(5.6, 0.0, 26.2)
	gate_suv.rotation_degrees.y = -75.0
	add_child(gate_suv)
	AssetFactory.add_contact_shadow(gate_suv, 4.2, 2.2)
	AssetFactory.add_mesh_bounds_collider(self, gate_suv, 0.06)

	# Player's detailed FanZero 4x4 Pickup parked along the clearing near Menara 07!
	ranger_pickup = AssetFactory.spawn_f2f("vehicles/fz_pickup.glb", 1.0)
	ranger_pickup.position = Vector3(5.4, 0.0, 12.2)
	ranger_pickup.rotation_degrees.y = -76.0
	add_child(ranger_pickup)
	AssetFactory.add_contact_shadow(ranger_pickup, 4.9, 2.2)
	AssetFactory.make_box_collider(self, Vector3(2.0, 1.8, 4.7), Vector3(5.4, 0.9, 12.2), null, true, false)

	pickup_headlight = SpotLight3D.new()
	pickup_headlight.light_color = Color(1.0, 0.95, 0.80)
	pickup_headlight.light_energy = 0.0
	pickup_headlight.spot_range = 24.0
	pickup_headlight.spot_angle = 38.0
	pickup_headlight.position = Vector3(5.9, 1.05, 14.5)
	pickup_headlight.rotation_degrees = Vector3(-6.0, 166.0, 0.0)
	add_child(pickup_headlight)


func _build_generator_shed() -> void:
	var beam_mat := AssetFactory.make_ep3_material("I_wood_beam.png", Vector3(1.0, 2.0, 1.0), 0.90)
	var roof_mat := AssetFactory.make_f2f_material("corrugated_metal.png", Vector3(2.0, 1.5, 1.0), 0.72, 0.35)
	var pad_mat := AssetFactory.make_f2f_material("concrete.png", Vector3(2.0, 2.0, 1.0), 0.86)

	# Concrete slab & 4-post open timber generator shed at x=-6.8, z=6.5
	AssetFactory.make_box_collider(self, Vector3(2.6, 0.14, 2.4), Vector3(-6.8, 0.07, 6.5), pad_mat)
	for sx in [-8.0, -5.6]:
		for sz in [5.4, 7.6]:
			AssetFactory.make_box_collider(self, Vector3(0.14, 2.2, 0.14), Vector3(sx, 1.1, sz), beam_mat)
	AssetFactory.make_box_collider(self, Vector3(2.9, 0.12, 2.7), Vector3(-6.8, 2.25, 6.5), roof_mat, false)

	generator_node = AssetFactory.spawn_f2f("props/ph_portable_generator.glb", 1.25)
	generator_node.position = Vector3(-6.8, 0.14, 6.5)
	generator_node.rotation_degrees.y = 90.0
	add_child(generator_node)
	AssetFactory.add_mesh_bounds_collider(self, generator_node, 0.04)

	var jerry := AssetFactory.spawn_f2f("props/ph_metal_jerrycan.glb", 1.1)
	jerry.position = Vector3(-6.05, 0.14, 7.15)
	jerry.rotation_degrees.y = -32.0
	add_child(jerry)

	# Fuse box flush on West generator post (front facing +X, compensating PropRoot -0.177 offset!)
	var gen_fuse := AssetFactory.spawn_f2f("props/ph_power_box_01.glb", 0.72)
	gen_fuse.position = Vector3(-7.75, 1.10, 6.5)
	gen_fuse.rotation_degrees.y = 90.0
	add_child(gen_fuse)

	gen_light = OmniLight3D.new()
	gen_light.position = Vector3(-6.4, 1.85, 6.5)
	gen_light.light_color = Color(0.95, 0.76, 0.42)
	gen_light.light_energy = 1.4
	gen_light.omni_range = 7.5
	add_child(gen_light)


func _build_fire_lookout_tower() -> void:
	var beam_mat := AssetFactory.make_ep3_material("I_wood_beam.png", Vector3(1.0, 3.0, 1.0), 0.88)
	var beam_gray := AssetFactory.make_ep3_material("I_wood_beam_gray.png", Vector3(1.0, 2.0, 1.0), 0.90)
	var plank_mat := AssetFactory.make_ep3_material("I_wood_floor.png", Vector3(3.0, 3.0, 1.0), 0.82)
	var wall_ext := AssetFactory.make_ep3_material("I_wood_board_batten.png", Vector3(2.5, 1.0, 1.0), 0.88)
	var wall_int := AssetFactory.make_ep3_material("I_wood_interior.png", Vector3(2.0, 1.2, 1.0), 0.84)
	var roof_mat := AssetFactory.make_ep3_material("I_shingle_brown.png", Vector3(3.0, 3.0, 1.0), 0.90)
	# Crystal-clear unlit cabin window glass (never washes out exterior night view under cabin light!)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.62, 0.74, 0.84, 0.045)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass_mat.cull_mode = BaseMaterial3D.CULL_BACK
	var conc_mat := AssetFactory.make_f2f_material("concrete.png", Vector3(1.0, 1.0, 1.0), 0.88)

	# 1. TOWER SUPPORT STILTS & CROSS-BRACES (4 corner stilts + mid-platform, deck Y = 6.0m!)
	for sx in [-2.35, 2.35]:
		for sz in [-2.35, 2.35]:
			AssetFactory.make_box_collider(self, Vector3(0.55, 0.45, 0.55), Vector3(sx, 0.22, sz), conc_mat)
			AssetFactory.make_box_collider(self, Vector3(0.28, 6.1, 0.28), Vector3(sx, 3.05, sz), beam_mat)
	# Horizontal structural ties at y=3.0m & y=5.85m
	for hy in [3.0, 5.85]:
		AssetFactory.make_box_collider(self, Vector3(5.0, 0.22, 0.22), Vector3(0.0, hy, -2.35), beam_gray, false)
		AssetFactory.make_box_collider(self, Vector3(5.0, 0.22, 0.22), Vector3(0.0, hy, 2.35), beam_gray, false)
		AssetFactory.make_box_collider(self, Vector3(0.22, 0.22, 5.0), Vector3(-2.35, hy, 0.0), beam_gray, false)
		AssetFactory.make_box_collider(self, Vector3(0.22, 0.22, 5.0), Vector3(2.35, hy, 0.0), beam_gray, false)
	# X-brace diagonal timber struts (pure visual steel/wood fire-tower silhouette!)
	for side_z in [-2.35, 2.35]:
		for ang in [36.0, -36.0]:
			var br := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(5.6, 0.14, 0.14)
			br.mesh = bm
			br.material_override = beam_gray
			br.position = Vector3(0.0, 3.0, side_z)
			br.rotation_degrees.z = ang
			add_child(br)

	# 2. WALKABLE 2-FLIGHT WOODEN STAIRCASE (Ground y=0 -> Mid-Landing y=3.0 -> Catwalk y=6.0!)
	# Flight 1: starts at South-West ground (x=-2.2, z=7.2, y=0) -> rises to Mid-Landing (x=-2.2, z=2.7, y=3.0)
	_build_stair_flight(Vector3(-2.2, 0.0, 7.2), Vector3(-2.2, 3.0, 2.7), 1.35, beam_mat, plank_mat)
	# Mid-Landing Platform at y=3.0m (spans x=-3.1..3.1, z=2.2..3.6) with open timber handrail
	AssetFactory.make_box_collider(self, Vector3(6.2, 0.18, 1.5), Vector3(0.0, 2.91, 2.95), plank_mat)
	AssetFactory.make_box_collider(self, Vector3(6.2, 1.0, 0.10), Vector3(0.0, 3.45, 3.68), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(6.2, 0.10, 0.10), Vector3(0.0, 3.92, 3.68), beam_mat, false)
	AssetFactory.make_box_collider(self, Vector3(6.2, 0.08, 0.08), Vector3(0.0, 3.45, 3.68), beam_gray, false)
	for rx in [-3.0, -1.0, 1.0, 3.0]:
		AssetFactory.make_box_collider(self, Vector3(0.10, 1.0, 0.10), Vector3(rx, 3.45, 3.68), beam_mat, false)
	# Flight 2: rises from Mid-Landing (x=2.2, z=2.95, y=3.0) -> East Catwalk Top (x=2.95, z=-1.8, y=6.0)
	_build_stair_flight(Vector3(2.95, 3.0, 2.7), Vector3(2.95, 6.0, -1.8), 1.35, beam_mat, plank_mat)

	# 3. WRAP-AROUND CATWALK DECK (y = 6.0m, 6.8m x 6.8m outer deck!)
	# Main cabin floor (4.8m x 4.8m) + South/West/North/East catwalks (with stair cutout on East side z=-1.8..2.7!)
	AssetFactory.make_box_collider(self, Vector3(4.8, 0.20, 4.8), Vector3(0.0, 5.90, 0.0), plank_mat)
	# North catwalk (z = -3.4..-2.4, x = -3.6..3.6)
	AssetFactory.make_box_collider(self, Vector3(7.2, 0.18, 1.2), Vector3(0.0, 5.91, -2.95), plank_mat)
	# South catwalk (z = 2.4..3.6, x = -3.6..2.3)
	AssetFactory.make_box_collider(self, Vector3(6.0, 0.18, 1.2), Vector3(-0.6, 5.91, 2.95), plank_mat)
	# West catwalk (x = -3.6..-2.4, z = -2.4..2.4)
	AssetFactory.make_box_collider(self, Vector3(1.2, 0.18, 4.8), Vector3(-2.95, 5.91, 0.0), plank_mat)
	# East catwalk top landing (x = 2.4..3.6, z = -2.4..-1.7)
	AssetFactory.make_box_collider(self, Vector3(1.3, 0.18, 1.1), Vector3(2.95, 5.91, -2.1), plank_mat)

	# Open-slat waist-high perimeter catwalk railings (invisible collider + authentic timber posts & rails!)
	# North rail
	AssetFactory.make_box_collider(self, Vector3(7.2, 1.05, 0.10), Vector3(0.0, 6.52, -3.52), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(7.2, 0.10, 0.10), Vector3(0.0, 7.02, -3.52), beam_mat, false)
	AssetFactory.make_box_collider(self, Vector3(7.2, 0.08, 0.08), Vector3(0.0, 6.52, -3.52), beam_gray, false)
	# South rail
	AssetFactory.make_box_collider(self, Vector3(6.0, 1.05, 0.10), Vector3(-0.6, 6.52, 3.52), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(6.0, 0.10, 0.10), Vector3(-0.6, 7.02, 3.52), beam_mat, false)
	AssetFactory.make_box_collider(self, Vector3(6.0, 0.08, 0.08), Vector3(-0.6, 6.52, 3.52), beam_gray, false)
	# West rail
	AssetFactory.make_box_collider(self, Vector3(0.10, 1.05, 7.1), Vector3(-3.52, 6.52, 0.0), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.10, 0.10, 7.1), Vector3(-3.52, 7.02, 0.0), beam_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.08, 0.08, 7.1), Vector3(-3.52, 6.52, 0.0), beam_gray, false)
	# East outer rail (protects stair landing)
	AssetFactory.make_box_collider(self, Vector3(0.10, 1.05, 2.0), Vector3(3.58, 6.52, -2.55), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.10, 0.10, 2.0), Vector3(3.58, 7.02, -2.55), beam_mat, false)
	# Vertical wooden balustrade posts around catwalk
	for post_p in [
		Vector3(-3.52, 6.52, -3.52), Vector3(-1.2, 6.52, -3.52), Vector3(1.2, 6.52, -3.52), Vector3(3.52, 6.52, -3.52),
		Vector3(-3.52, 6.52, 3.52), Vector3(-1.2, 6.52, 3.52), Vector3(1.2, 6.52, 3.52), Vector3(2.3, 6.52, 3.52),
		Vector3(-3.52, 6.52, -1.2), Vector3(-3.52, 6.52, 1.2), Vector3(3.58, 6.52, -1.6),
	]:
		AssetFactory.make_box_collider(self, Vector3(0.10, 1.04, 0.10), post_p, beam_mat, false)

	# 4. 360-DEGREE PANORAMIC OBSERVATION CABIN (x = -2.3..2.3, z = -2.3..2.3, y = 6.0..8.85m!)
	# Corner posts
	for cx in [-2.3, 2.3]:
		for cz in [-2.3, 2.3]:
			AssetFactory.make_box_collider(self, Vector3(0.18, 2.85, 0.18), Vector3(cx, 7.42, cz), beam_mat)
	# Lower wooden wainscoting walls (y = 6.0..7.05m) + glass panoramic windows (y = 7.05..8.55m)
	# North wall (full panoramic view over Sektor Utara & Ritual Altar!)
	AssetFactory.make_box_collider(self, Vector3(4.6, 1.05, 0.16), Vector3(0.0, 6.52, -2.3), wall_ext)
	AssetFactory.make_box_collider(self, Vector3(4.4, 1.50, 0.05), Vector3(0.0, 7.80, -2.3), glass_mat, false)
	AssetFactory.make_box_collider(self, Vector3(4.6, 0.30, 0.16), Vector3(0.0, 8.70, -2.3), wall_ext, false)
	for mx in [-1.1, 0.0, 1.1]:
		AssetFactory.make_box_collider(self, Vector3(0.08, 1.55, 0.12), Vector3(mx, 7.80, -2.3), beam_mat, false)

	# West wall (full panoramic view over Generator Shed & West Woods + real window mullions & sill!)
	AssetFactory.make_box_collider(self, Vector3(0.16, 1.05, 4.6), Vector3(-2.3, 6.52, 0.0), wall_ext)
	AssetFactory.make_box_collider(self, Vector3(0.22, 0.06, 4.6), Vector3(-2.3, 7.06, 0.0), beam_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.03, 1.50, 4.4), Vector3(-2.3, 7.80, 0.0), glass_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.16, 0.30, 4.6), Vector3(-2.3, 8.70, 0.0), wall_ext, false)
	for mz in [-1.1, 0.0, 1.1]:
		AssetFactory.make_box_collider(self, Vector3(0.10, 1.55, 0.07), Vector3(-2.3, 7.80, mz), beam_mat, false)

	# South wall (full panoramic view toward South Gate & Ranger Pickup + real window mullions & sill!)
	AssetFactory.make_box_collider(self, Vector3(4.6, 1.05, 0.16), Vector3(0.0, 6.52, 2.3), wall_ext)
	AssetFactory.make_box_collider(self, Vector3(4.6, 0.06, 0.22), Vector3(0.0, 7.06, 2.3), beam_mat, false)
	AssetFactory.make_box_collider(self, Vector3(4.4, 1.50, 0.03), Vector3(0.0, 7.80, 2.3), glass_mat, false)
	AssetFactory.make_box_collider(self, Vector3(4.6, 0.30, 0.16), Vector3(0.0, 8.70, 2.3), wall_ext, false)
	for mx in [-1.1, 0.0, 1.1]:
		AssetFactory.make_box_collider(self, Vector3(0.07, 1.55, 0.10), Vector3(mx, 7.80, 2.3), beam_mat, false)

	# East wall with Entry Door opening at z = -1.6..-0.4 + window mullions!
	AssetFactory.make_box_collider(self, Vector3(0.16, 1.05, 2.7), Vector3(2.3, 6.52, 0.95), wall_ext)
	AssetFactory.make_box_collider(self, Vector3(0.22, 0.06, 2.7), Vector3(2.3, 7.06, 0.95), beam_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.03, 1.50, 2.6), Vector3(2.3, 7.80, 0.95), glass_mat, false)
	for mz in [0.05, 1.15]:
		AssetFactory.make_box_collider(self, Vector3(0.10, 1.55, 0.07), Vector3(2.3, 7.80, mz), beam_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.16, 2.85, 0.7), Vector3(2.3, 7.42, -1.95), wall_ext)
	AssetFactory.make_box_collider(self, Vector3(0.16, 0.65, 1.25), Vector3(2.3, 8.52, -1.0), wall_ext, false)

	# Hinged Wooden Lookout Cabin Door with Framed Trim & Sleek Dark-Iron Lever Handle (NOT a chunky yellow brick!)
	var iron_mat := AssetFactory.make_solid_material(Color(0.16, 0.17, 0.18), 0.38, 0.78)
	tower_door_pivot = Node3D.new()
	tower_door_pivot.position = Vector3(2.3, 6.0, -1.58)
	add_child(tower_door_pivot)
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.09, 2.15, 1.12), Vector3(0.0, 1.08, 0.56), wall_int)
	# Timber door stiles & rails
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.11, 2.15, 0.07), Vector3(0.0, 1.08, 0.04), beam_mat, false)
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.11, 2.15, 0.07), Vector3(0.0, 1.08, 1.08), beam_mat, false)
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.11, 0.08, 1.12), Vector3(0.0, 2.11, 0.56), beam_mat, false)
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.11, 0.08, 1.12), Vector3(0.0, 1.02, 0.56), beam_mat, false)
	# Slim escutcheon backplate + cast-iron lever handle on both interior & exterior sides
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.115, 0.15, 0.042), Vector3(0.0, 1.02, 0.98), iron_mat, false)
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.18, 0.024, 0.024), Vector3(0.0, 1.04, 0.98), iron_mat, false)
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.022, 0.022, 0.12), Vector3(-0.085, 1.04, 0.93), iron_mat, false)
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.022, 0.022, 0.12), Vector3(0.085, 1.04, 0.93), iron_mat, false)

	# Overhanging Pyramid Cabin Roof & Ceiling
	AssetFactory.make_box_collider(self, Vector3(6.2, 0.24, 6.2), Vector3(0.0, 8.95, 0.0), roof_mat, false)
	AssetFactory.make_box_collider(self, Vector3(4.2, 0.42, 4.2), Vector3(0.0, 9.25, 0.0), roof_mat, false)
	AssetFactory.make_box_collider(self, Vector3(1.8, 0.36, 1.8), Vector3(0.0, 9.60, 0.0), roof_mat, false)
	AssetFactory.make_box_collider(self, Vector3(4.6, 0.10, 4.6), Vector3(0.0, 8.80, 0.0), wall_int, false)

	# 5. RICH LIVED-IN OBSERVATION CABIN INTERIOR (y = 6.0m!)
	# Center Osborne Fire Finder + Topographic 360° Forest Sector Map Dial + Dark Brass Sight Vanes!
	fire_finder_node = AssetFactory.spawn_ep3("custom/ep3_fire_finder.glb", 1.0)
	fire_finder_node.position = Vector3(0.0, 6.0, 0.0)
	add_child(fire_finder_node)
	var bronze_mat := AssetFactory.make_solid_material(Color(0.32, 0.26, 0.14), 0.34, 0.80)
	for bname in ["AlidadeBar", "BrassRing", "SightBack", "SightFront"]:
		var bn := fire_finder_node.find_child(bname, true, false) as MeshInstance3D
		if bn != null:
			bn.material_override = bronze_mat
	var ff_map := MeshInstance3D.new()
	var ff_q := QuadMesh.new()
	ff_q.size = Vector2(0.58, 0.58)
	ff_map.mesh = ff_q
	ff_map.position = Vector3(0.0, 1.028, 0.0)
	ff_map.rotation_degrees.x = -90.0
	var ff_mat := AssetFactory.make_psx_texture_material("res://assets/textures/fire_finder_map.png", Vector3.ONE, 0.72, 0.08)
	ff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ff_map.material_override = ff_mat
	fire_finder_node.add_child(ff_map)
	AssetFactory.make_box_collider(self, Vector3(0.95, 1.1, 0.72), Vector3(0.12, 6.55, 0.0), null, true, false)

	# Realistic Multi-Part Wooden Lookout Desk (West side) + Chair + Vintage 35mm Flash Camera + Oil Lantern
	AssetFactory.make_box_collider(self, Vector3(0.78, 0.78, 1.65), Vector3(-1.72, 6.39, 0.15), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.80, 0.055, 1.66), Vector3(-1.72, 6.752, 0.15), plank_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.72, 0.72, 0.44), Vector3(-1.72, 6.36, 0.72), wall_int, false)
	for lx in [-2.06, -1.38]:
		AssetFactory.make_box_collider(self, Vector3(0.055, 0.72, 0.055), Vector3(lx, 6.36, -0.62), beam_mat, false)
	var chair := AssetFactory.spawn_f2f("interior/od_chair.glb", 0.95)
	chair.position = Vector3(-1.05, 6.0, 0.15)
	chair.rotation_degrees.y = -95.0
	add_child(chair)
	AssetFactory.add_mesh_bounds_collider(self, chair, 0.04)

	camera_pickup_node = AssetFactory.spawn_ep3("custom/ep3_camera_flash.glb", 1.25)
	camera_pickup_node.position = Vector3(-1.62, 6.79, -0.25)
	camera_pickup_node.rotation_degrees.y = 40.0
	add_child(camera_pickup_node)

	var desk_lantern := AssetFactory.spawn_f2f("props/ph_vintage_oil_lamp.glb", 1.0)
	desk_lantern.position = Vector3(-1.78, 6.78, 0.58)
	add_child(desk_lantern)

	var vhf_radio := AssetFactory.spawn_f2f("props/ph_vintage_radio_transceiver.glb", 1.05)
	vhf_radio.position = Vector3(-1.75, 6.78, -0.52)
	vhf_radio.rotation_degrees.y = 85.0
	add_child(vhf_radio)

	var binocs := AssetFactory.spawn_f2f("props/ph_binoculars.glb", 1.25)
	binocs.position = Vector3(-1.55, 6.78, 0.25)
	binocs.rotation_degrees.y = -48.0
	add_child(binocs)

	var cabin_alarm := AssetFactory.spawn_f2f("props/ph_alarm_clock_01.glb", 1.05)
	cabin_alarm.position = Vector3(-1.62, 6.78, 0.82)
	cabin_alarm.rotation_degrees.y = 70.0
	add_child(cabin_alarm)

	var cabin_cage := AssetFactory.spawn_f2f("props/ph_caged_hanging_light.glb", 1.0)
	cabin_cage.position = Vector3(0.0, 8.38, 0.0)
	add_child(cabin_cage)

	var tower_shelf := AssetFactory.spawn_f2f("props/ph_wooden_bookshelf_worn.glb", 0.85)
	tower_shelf.position = Vector3(-1.75, 6.0, 1.82)
	tower_shelf.rotation_degrees.y = 180.0
	add_child(tower_shelf)
	AssetFactory.add_mesh_bounds_collider(self, tower_shelf, 0.04)

	# Realistic Wooden Ranger Bunk Bed (f2f_real_bed.glb elevated 0.24m on timber risers for UNDER-BED HIDING SPOT!)
	var tower_bed := AssetFactory.spawn_f2f("props/f2f_real_bed.glb", 0.88)
	tower_bed.position = Vector3(1.50, 6.24, 1.24)
	tower_bed.rotation_degrees.y = 0.0
	add_child(tower_bed)
	for rx in [1.02, 1.98]:
		for rz in [0.44, 2.04]:
			AssetFactory.make_box_collider(self, Vector3(0.08, 0.26, 0.08), Vector3(rx, 6.13, rz), beam_mat, false)
	AssetFactory.make_box_collider(self, Vector3(1.16, 0.42, 1.84), Vector3(1.50, 6.72, 1.24), null, true, false)

	# Floor carpet (flush at y=6.012, zero floating!) + Real Poly Haven Wall Clock
	var rug := AssetFactory.spawn_f2f("interior/f2f_real_rug.glb", 1.0)
	rug.position = Vector3(0.0, 6.002, 0.0)
	add_child(rug)

	var clk := AssetFactory.spawn_f2f("props/ph_wall_clock.glb", 1.0)
	clk.position = Vector3(2.22, 7.92, -1.92)
	clk.rotation_degrees.y = -90.0
	add_child(clk)

	var sw_tower := AssetFactory.spawn_f2f("props/f2f_light_switch.glb", 1.15)
	sw_tower.position = Vector3(2.20, 7.28, -1.82)
	sw_tower.rotation_degrees.y = -90.0
	add_child(sw_tower)

	var tower_cal := MeshInstance3D.new()
	var tc_q := QuadMesh.new()
	tc_q.size = Vector2(0.38, 0.50)
	tower_cal.mesh = tc_q
	tower_cal.position = Vector3(-2.20, 7.25, 1.05)
	tower_cal.rotation_degrees.y = 90.0
	tower_cal.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/indo_calendar_2026.png", Vector3.ONE, 0.80)
	add_child(tower_cal)

	var tower_gallon := AssetFactory.spawn_f2f("props/ph_plastic_bottle_gallon.glb", 1.0)
	tower_gallon.position = Vector3(1.88, 6.0, -1.85)
	add_child(tower_gallon)
	AssetFactory.add_mesh_bounds_collider(self, tower_gallon, 0.03)
	var tower_box := AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 0.92)
	tower_box.position = Vector3(-0.85, 6.0, 1.85)
	tower_box.rotation_degrees.y = 16.0
	add_child(tower_box)
	AssetFactory.add_mesh_bounds_collider(self, tower_box, 0.04)

	# Warm Overhead Cabin Light + Oil Lantern Glow
	cabin_light = OmniLight3D.new()
	cabin_light.position = Vector3(0.0, 8.55, 0.0)
	cabin_light.light_color = Color(1.0, 0.86, 0.64)
	cabin_light.light_energy = 2.4
	cabin_light.omni_range = 10.5
	add_child(cabin_light)

	desk_lantern_light = OmniLight3D.new()
	desk_lantern_light.position = Vector3(-1.55, 7.18, 0.55)
	desk_lantern_light.light_color = Color(1.0, 0.68, 0.32)
	desk_lantern_light.light_energy = 1.4
	desk_lantern_light.omni_range = 6.2
	add_child(desk_lantern_light)


func _build_stair_flight(p_from: Vector3, p_to: Vector3, width: float, rail_mat: Material, tread_mat: Material) -> void:
	# Smooth invisible collision ramp + visible timber stair treads & twin handrails!
	var diff := p_to - p_from
	var horiz := Vector2(diff.x, diff.z).length()
	var length := diff.length()
	var pitch := atan2(diff.y, horiz)
	var yaw := atan2(diff.x, diff.z)

	var ramp_holder := Node3D.new()
	ramp_holder.position = (p_from + p_to) * 0.5
	ramp_holder.rotation = Vector3(-pitch, yaw, 0.0)
	add_child(ramp_holder)
	# Solid smooth walkable ramp collider (slightly below visual treads)
	AssetFactory.make_box_collider(ramp_holder, Vector3(width, 0.14, length + 0.25), Vector3(0.0, -0.07, 0.0), rail_mat, true, false)
	# Visible angled stringers & twin wooden handrails
	for sx in [-width * 0.48, width * 0.48]:
		AssetFactory.make_box_collider(ramp_holder, Vector3(0.10, 0.22, length + 0.2), Vector3(sx, -0.05, 0.0), rail_mat, false)
		AssetFactory.make_box_collider(ramp_holder, Vector3(0.08, 0.08, length + 0.15), Vector3(sx, 0.96, 0.0), rail_mat, false)
		# Invisible guard rail collider so player never slides off stairs
		AssetFactory.make_box_collider(ramp_holder, Vector3(0.08, 1.0, length), Vector3(sx, 0.50, 0.0), null, true, false)

	# Visual individual wooden steps (12 steps per flight)
	var steps := 12
	for i in range(steps):
		var u := (float(i) + 0.5) / float(steps)
		var spos := p_from.lerp(p_to, u)
		var tread := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(width - 0.08, 0.07, (horiz / float(steps)) * 1.15)
		tread.mesh = tm
		tread.material_override = tread_mat
		tread.position = spos + Vector3(0.0, -0.03, 0.0)
		tread.rotation.y = yaw
		add_child(tread)


func _build_skull_omen() -> void:
	# Ritual warning placed right outside the bottom of the tower stairs in Act 3!
	skull_omen_group = Node3D.new()
	skull_omen_group.position = Vector3(-0.3, 0.0, 5.2)
	skull_omen_group.visible = false
	add_child(skull_omen_group)

	var stump := AssetFactory.spawn_ep3("env/VEG_Stump.glb", 0.55)
	stump.position = Vector3(0.0, 0.28, 0.0)
	skull_omen_group.add_child(stump)

	var skull := AssetFactory.spawn_ep3("props/SM_DeerSkull_01.glb", 1.35)
	skull.position = Vector3(0.0, 0.68, 0.0)
	skull.rotation_degrees.y = 18.0
	skull_omen_group.add_child(skull)

	for cpos in [Vector3(-0.34, 0.0, 0.26), Vector3(0.32, 0.0, 0.24), Vector3(0.0, 0.0, -0.34)]:
		var candles := AssetFactory.spawn_ep3("props/SM_CandleCluster_01.glb", 1.25)
		candles.position = cpos
		skull_omen_group.add_child(candles)

	skull_candle_light = OmniLight3D.new()
	skull_candle_light.position = Vector3(0.0, 0.55, 0.15)
	skull_candle_light.light_color = Color(1.0, 0.46, 0.12)
	skull_candle_light.light_energy = 2.4
	skull_candle_light.omni_range = 6.5
	skull_omen_group.add_child(skull_candle_light)


func _build_abandoned_camp_north() -> void:
	# Sektor Utara — Perkemahan Sungai Emas (z = -20.5): A-Frame Tent, Glowing Campfire, Chair, 1930s Gravestones, Bear Trap!
	var tent := AssetFactory.spawn_ep3("env/PRP_Tent_AFrame.glb", 0.85)
	tent.position = Vector3(3.8, 0.85, -20.2)
	tent.rotation_degrees.y = -36.0
	add_child(tent)
	AssetFactory.add_mesh_bounds_collider(self, tent, 0.06)

	var firepit := AssetFactory.spawn_ep3("env/PRP_FirePit.glb", 0.72)
	firepit.position = Vector3(1.1, 0.35, -20.8)
	add_child(firepit)
	AssetFactory.add_mesh_bounds_collider(self, firepit, 0.04)

	campfire_light = OmniLight3D.new()
	campfire_light.position = Vector3(1.1, 0.75, -20.8)
	campfire_light.light_color = Color(1.0, 0.48, 0.14)
	campfire_light.light_energy = 3.2
	campfire_light.omni_range = 12.0
	add_child(campfire_light)

	var lawn_chair := AssetFactory.spawn_ep3("env/PRP_Chair_Lawn.glb", 0.65)
	lawn_chair.position = Vector3(-0.6, 0.55, -19.6)
	lawn_chair.rotation_degrees.y = 42.0
	add_child(lawn_chair)

	# Weathered 1930s forestry gravestones & rusty bear trap warning on the northern edge
	for gpos in [Vector3(-3.8, 0.55, -22.4), Vector3(-4.8, 0.55, -21.2)]:
		var grv := AssetFactory.spawn_ep3("env/PRP_Gravestone_A.glb", 0.65)
		grv.position = gpos
		grv.rotation_degrees.y = 22.0
		add_child(grv)

	var trap := AssetFactory.spawn_ep3("props/SM_BearTrap_01.glb", 1.25)
	trap.position = Vector3(-1.9, 0.0, -17.5)
	add_child(trap)

	# Dropped Camper Journal beside campfire (Clue 2!) + Authentic Abandoned Camping Clutter!
	camp_logbook_node = AssetFactory.spawn_psx_detail("prop_logbook.glb", 1.25)
	camp_logbook_node.position = Vector3(0.45, 0.04, -19.4)
	camp_logbook_node.rotation_degrees.y = -28.0
	add_child(camp_logbook_node)

	for camp_cfg in [
		["props/retro_sleepingbag.glb", Vector3(2.55, 0.0, -19.2), 25.0, 1.15],
		["props/retro_cooker.glb", Vector3(0.35, 0.0, -21.5), -18.0, 1.1],
		["props/retro_pan_a.glb", Vector3(0.35, 0.22, -21.5), 40.0, 1.0],
		["props/retro_icebox.glb", Vector3(2.65, 0.0, -21.6), -45.0, 1.1],
		["props/retro_bag.glb", Vector3(4.2, 0.0, -18.8), 62.0, 1.15],
		["props/retro_thermalbottle.glb", Vector3(-0.35, 0.0, -19.2), 14.0, 1.1],
		["props/ph_vintage_oil_lamp.glb", Vector3(2.1, 0.0, -20.5), 0.0, 1.05],
	]:
		var cp := AssetFactory.spawn_f2f(camp_cfg[0], float(camp_cfg[3]))
		cp.position = camp_cfg[1]
		cp.rotation_degrees.y = float(camp_cfg[2])
		add_child(cp)


func _build_ritual_clearing_north() -> void:
	# Altar Bukit Tua (z = -29.0) — Directly visible from Menara Pantau 07's North windows during Act 4!
	ritual_group = Node3D.new()
	ritual_group.position = Vector3(0.0, 0.0, -29.2)
	ritual_group.visible = false
	add_child(ritual_group)

	var stone_mat := AssetFactory.make_ep3_material("I_rock.png", Vector3(2.0, 1.0, 1.0), 0.92)
	var cloth_mat := AssetFactory.make_solid_material(Color(0.28, 0.045, 0.045), 0.92)
	# Multi-tiered weathered stone ritual altar (plinth + carved body + overhanging top slab + dark crimson altar cloth!)
	AssetFactory.make_box_collider(ritual_group, Vector3(2.15, 0.18, 1.45), Vector3(0.0, 0.09, -1.8), stone_mat, false)
	AssetFactory.make_box_collider(ritual_group, Vector3(1.75, 0.58, 1.12), Vector3(0.0, 0.46, -1.8), stone_mat, true)
	AssetFactory.make_box_collider(ritual_group, Vector3(1.98, 0.12, 1.30), Vector3(0.0, 0.80, -1.8), stone_mat, false)
	AssetFactory.make_box_collider(ritual_group, Vector3(0.86, 0.03, 1.34), Vector3(0.0, 0.868, -1.8), cloth_mat, false)
	AssetFactory.make_box_collider(ritual_group, Vector3(0.84, 0.54, 0.03), Vector3(0.0, 0.59, -1.14), cloth_mat, false)
	var altar_skull := AssetFactory.spawn_ep3("props/SM_DeerSkull_01.glb", 1.65)
	altar_skull.position = Vector3(0.0, 0.88, -1.8)
	ritual_group.add_child(altar_skull)
	for cx in [-0.65, 0.65]:
		var cc := AssetFactory.spawn_ep3("props/SM_CandleCluster_01.glb", 1.45)
		cc.position = Vector3(cx, 0.88, -1.7)
		ritual_group.add_child(cc)

	var bonfire := AssetFactory.spawn_ep3("env/PRP_FirePit.glb", 1.24)
	bonfire.position = Vector3(0.0, 0.05, 0.2)
	ritual_group.add_child(bonfire)

	# Charred crossed firewood logs inside the stone ring + organic crossed alpha-textured flame tongues + rising ember sparks!
	var charred_wood := AssetFactory.make_ep3_material("I_wood_beam.png", Vector3(1.0, 1.0, 1.0), 0.94)
	charred_wood.albedo_color = Color(0.22, 0.16, 0.12)
	for lrot in [22.0, 82.0, 144.0]:
		var log_m := MeshInstance3D.new()
		var lc := CylinderMesh.new()
		lc.top_radius = 0.065
		lc.bottom_radius = 0.075
		lc.height = 0.85
		log_m.mesh = lc
		log_m.position = Vector3(0.0, 0.24, 0.2)
		log_m.rotation_degrees = Vector3(58.0, lrot, 0.0)
		log_m.material_override = charred_wood
		ritual_group.add_child(log_m)

	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_texture = load("res://assets/textures/bonfire_flame_sprite.png")
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flame_mat.no_depth_test = false

	_ritual_flames.clear()
	for fcfg in [
		[Vector3(0.0, 0.74, 0.2), Vector2(1.18, 1.42), 0.0],
		[Vector3(0.0, 0.72, 0.2), Vector2(1.12, 1.36), 60.0],
		[Vector3(0.0, 0.70, 0.2), Vector2(1.08, 1.32), 120.0],
		[Vector3(0.14, 0.56, 0.26), Vector2(0.74, 0.96), 28.0],
		[Vector3(-0.14, 0.54, 0.14), Vector2(0.70, 0.90), -34.0],
	]:
		var fquad := MeshInstance3D.new()
		var fq := QuadMesh.new()
		fq.size = fcfg[1]
		fquad.mesh = fq
		fquad.position = fcfg[0]
		fquad.rotation_degrees.y = float(fcfg[2])
		fquad.material_override = flame_mat
		ritual_group.add_child(fquad)
		_ritual_flames.append(fquad)

	# Rising glowing ember sparks floating up into the night trees!
	var embers := GPUParticles3D.new()
	embers.position = Vector3(0.0, 0.45, 0.2)
	embers.amount = 36
	embers.lifetime = 2.2
	var ep := ParticleProcessMaterial.new()
	ep.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ep.emission_sphere_radius = 0.35
	ep.direction = Vector3(0.0, 1.0, 0.0)
	ep.spread = 22.0
	ep.initial_velocity_min = 0.8
	ep.initial_velocity_max = 1.9
	ep.gravity = Vector3(0.0, 0.25, 0.0)
	ep.scale_min = 0.6
	ep.scale_max = 1.3
	embers.process_material = ep
	var em_mesh := BoxMesh.new()
	em_mesh.size = Vector3(0.025, 0.025, 0.025)
	var em_mat := StandardMaterial3D.new()
	em_mat.albedo_color = Color(1.0, 0.58, 0.12)
	em_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em_mesh.material = em_mat
	embers.draw_pass_1 = em_mesh
	ritual_group.add_child(embers)

	ritual_fire_light = OmniLight3D.new()
	ritual_fire_light.position = Vector3(0.0, 2.0, 0.2)
	ritual_fire_light.light_color = Color(1.0, 0.38, 0.10)
	ritual_fire_light.light_energy = 10.5
	ritual_fire_light.omni_range = 30.0
	ritual_group.add_child(ritual_fire_light)

	# Cultists are spawned LAZILY when ritual_group becomes visible (saves 8.5 MB skeletal load at Ep3 start on iPhone!)
	ritual_cultists.clear()
	_ritual_cultists_spawned = false


func _ensure_ritual_cultists() -> void:
	if _ritual_cultists_spawned or ritual_group == null:
		return
	_ritual_cultists_spawned = true
	ritual_cultists.clear()
	for cfg in [
		[Vector3(-2.6, 0.0, 0.8), 70.0],
		[Vector3(2.6, 0.0, 0.8), -70.0],
		[Vector3(-1.9, 0.0, -1.6), 145.0],
		[Vector3(1.9, 0.0, -1.6), -145.0],
	]:
		var cult := AssetFactory.spawn_ep3("custom/ep3_cultist_robed.glb", 1.05)
		cult.position = cfg[0]
		cult.rotation_degrees.y = float(cfg[1])
		ritual_group.add_child(cult)
		var ap := cult.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null:
			var aname := "Ritual" if ap.has_animation("Ritual") else ("Chant" if ap.has_animation("Chant") else "Idle")
			if ap.has_animation(aname):
				ap.get_animation(aname).loop_mode = Animation.LOOP_LINEAR
				ap.play(aname)
		ritual_cultists.append(cult)


func _build_stalker_cultist() -> void:
	# Lightweight container at startup; heavy 2.1 MB skeletal cultist loads LAZILY when Act 5 climax starts!
	stalker_cultist = Node3D.new()
	stalker_cultist.position = Vector3(0.0, 0.0, -12.0)
	stalker_cultist.visible = false
	add_child(stalker_cultist)
	_stalker_mesh_spawned = false

	stalker_torch_light = OmniLight3D.new()
	stalker_torch_light.position = Vector3(0.28, 1.55, 0.36)
	stalker_torch_light.light_color = Color(1.0, 0.44, 0.12)
	stalker_torch_light.light_energy = 3.6
	stalker_torch_light.omni_range = 10.5
	stalker_cultist.add_child(stalker_torch_light)


func _ensure_stalker_cultist() -> void:
	if _stalker_mesh_spawned or stalker_cultist == null:
		return
	_stalker_mesh_spawned = true
	var mesh_root := AssetFactory.spawn_ep3("custom/ep3_cultist_robed.glb", 1.06)
	stalker_cultist.add_child(mesh_root)
	stalker_anim = mesh_root.find_child("AnimationPlayer", true, false) as AnimationPlayer


func play_stalker_anim(anim_name: String) -> void:
	_ensure_stalker_cultist()
	if stalker_anim != null and stalker_anim.has_animation(anim_name):
		if stalker_anim.current_animation != anim_name:
			stalker_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
			stalker_anim.play(anim_name, 0.18)


func snap_cultists_toward_tower() -> void:
	_ensure_ritual_cultists()
	# Spine-chilling moment right after the 35mm camera flash: all 4 Mixamo cultists stop chanting & stare straight at Menara 07 (+Z)!
	for c in ritual_cultists:
		var ap := c.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.has_animation("Idle"):
			ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
			ap.play("Idle", 0.1)
		c.rotation_degrees.y = 0.0


func set_tower_door_open(open: bool) -> void:
	_door_open = open


func set_power_state(on: bool) -> void:
	_power_on = on
	if cabin_light != null:
		cabin_light.light_energy = 2.4 if on else 0.0
	if gen_light != null:
		gen_light.light_color = Color(0.95, 0.76, 0.42) if on else Color(0.95, 0.16, 0.12)
		gen_light.light_energy = 1.4 if on else 0.45


func set_pickup_headlights(on: bool) -> void:
	if pickup_headlight != null:
		pickup_headlight.light_energy = 8.5 if on else 0.0


func set_time_of_day(mode: String) -> void:
	_time_mode = mode
	var env := world_env.environment
	match mode:
		"dusk":
			env.sky = AssetFactory.make_psx_day_sky(0.66)
			env.background_energy_multiplier = 0.66
			env.ambient_light_color = Color(0.46, 0.31, 0.22)
			env.ambient_light_energy = 0.54
			env.fog_light_color = Color(0.36, 0.24, 0.17)
			env.fog_density = 0.013
			sun_moon_light.light_color = Color(1.0, 0.66, 0.36)
			sun_moon_light.light_energy = 1.05
		"night":
			env.sky = AssetFactory.make_psx_night_sky()
			env.background_energy_multiplier = 0.72
			env.ambient_light_color = Color(0.14, 0.19, 0.27)
			env.ambient_light_energy = 0.26
			env.fog_light_color = Color(0.05, 0.07, 0.11)
			env.fog_density = 0.019
			sun_moon_light.light_color = Color(0.58, 0.70, 0.92)
			sun_moon_light.light_energy = 0.32
		"ritual":
			env.sky = AssetFactory.make_psx_night_sky()
			env.background_energy_multiplier = 0.45
			env.ambient_light_color = Color(0.15, 0.11, 0.14)
			env.ambient_light_energy = 0.20
			env.fog_light_color = Color(0.10, 0.04, 0.04)
			env.fog_density = 0.023
			sun_moon_light.light_color = Color(0.62, 0.56, 0.68)
			sun_moon_light.light_energy = 0.22


func update_environment(delta: float) -> void:
	_flicker_t += delta
	var target_door := -1.48 if _door_open else 0.0
	_door_angle = lerpf(_door_angle, target_door, minf(1.0, delta * 7.0))
	if tower_door_pivot != null:
		tower_door_pivot.rotation.y = _door_angle

	# Lazy-spawn cultists on the exact frame they become visible (keeps Episode 3 iPhone load instant!)
	if ritual_group != null and ritual_group.visible and not _ritual_cultists_spawned:
		_ensure_ritual_cultists()
	if stalker_cultist != null and stalker_cultist.visible and not _stalker_mesh_spawned:
		_ensure_stalker_cultist()

	# Living firelight & oil lantern flicker!
	if campfire_light != null:
		campfire_light.light_energy = 3.0 + sin(_flicker_t * 7.4) * 0.45 + cos(_flicker_t * 13.2) * 0.25
	if ritual_fire_light != null and ritual_group.visible:
		ritual_fire_light.light_energy = 9.2 + sin(_flicker_t * 8.1) * 1.4 + cos(_flicker_t * 15.0) * 0.75
		for fi in range(_ritual_flames.size()):
			var fl := _ritual_flames[fi]
			var s_y := 0.92 + sin(_flicker_t * (9.5 + fi * 1.7) + fi * 1.3) * 0.14
			var s_x := 0.96 + cos(_flicker_t * (7.2 + fi * 1.1)) * 0.08
			fl.scale = Vector3(s_x, s_y, 1.0)
	if skull_candle_light != null and skull_omen_group.visible:
		skull_candle_light.light_energy = 2.2 + sin(_flicker_t * 9.5) * 0.35
	if desk_lantern_light != null:
		desk_lantern_light.light_energy = (1.35 if _power_on else 1.85) + sin(_flicker_t * 6.2) * 0.14
	if stalker_torch_light != null and stalker_cultist.visible:
		stalker_torch_light.light_energy = (3.5 + sin(_flicker_t * 11.0) * 0.5) if stalker_torch_enabled else 0.0
