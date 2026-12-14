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
var generator_node: Node3D
var fire_finder_node: Node3D
var camera_pickup_node: Node3D
var skull_omen_group: Node3D
var camp_logbook_node: Node3D
var ritual_group: Node3D
var ritual_cultists: Array[Node3D] = []
var stalker_cultist: Node3D
var stalker_anim: AnimationPlayer
var stalker_torch_light: OmniLight3D

var _flicker_t := 0.0
var _power_on := true
var _time_mode := "dusk"


func _ready() -> void:
	_build_environment()
	_build_forest_terrain_and_woods()
	_build_roadside_warung()
	_build_gatehouse_south()
	_build_generator_shed()
	_build_fire_lookout_tower()
	_build_skull_omen()
	_build_abandoned_camp_north()
	_build_ritual_clearing_north()
	_build_stalker_cultist()
	set_time_of_day("dusk")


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

	# Main forest dirt road from Roadside Warung (z=70) -> South Gate (z=26) -> Tower (z=0) -> North Camp (z=-26)
	AssetFactory.make_box_collider(self, Vector3(4.6, 0.03, 100.0), Vector3(0.0, 0.006, 22.0), dirt_mat, false)
	# Side branch path to Generator Shed (x=-6.8, z=6.5)
	AssetFactory.make_box_collider(self, Vector3(6.5, 0.03, 2.2), Vector3(-3.8, 0.008, 6.5), dirt_mat, false)
	# Forest clearing patch around Tower base & Campfire
	AssetFactory.make_box_collider(self, Vector3(13.0, 0.02, 13.0), Vector3(0.0, 0.003, 0.0), leaf_mat, false)
	AssetFactory.make_box_collider(self, Vector3(12.0, 0.02, 12.0), Vector3(1.5, 0.003, -21.0), leaf_mat, false)

	# Invisible boundary perimeter so player stays inside playable forest corridor & clearings
	AssetFactory.make_box_collider(self, Vector3(1.0, 6.0, 124.0), Vector3(-16.5, 3.0, 16.0), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(1.0, 6.0, 124.0), Vector3(16.5, 3.0, 16.0), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(36.0, 6.0, 1.0), Vector3(0.0, 3.0, 74.5), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(36.0, 6.0, 1.0), Vector3(0.0, 3.0, -39.0), null, true, false)

	# DENSE ENCLOSED FOREST CANOPY (Imersa VEG_Pine_B, VEG_DeadTree_B, PSX pine trees, boulders, logs, bushes)
	# Deterministic placement keeps sightlines clear from Tower -> North Camp -> Ritual Altar while packing sides 360!
	var rng := RandomNumberGenerator.new()
	rng.seed = 7072026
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
		var tr: Node3D
		var roll := rng.randf()
		if roll < 0.58:
			tr = AssetFactory.spawn_ep3("env/VEG_Pine_B.glb", rng.randf_range(0.95, 1.45))
		elif roll < 0.74:
			tr = AssetFactory.spawn_ep3("env/VEG_DeadTree_B.glb", rng.randf_range(0.85, 1.25))
		else:
			tr = AssetFactory.spawn_psx_prop("tree_pine.glb", rng.randf_range(0.46, 0.64), "A_LOD2")
		tr.position = Vector3(tx, 0.0, tz)
		tr.rotation_degrees.y = rng.randf_range(0.0, 360.0)
		add_child(tr)

	# Extra dense backdrop wall of tall pines behind the North Ritual Altar so horizon is 100% solid forest
	for bx in [-26.0, -20.0, -14.0, -8.5, -3.5, 2.5, 8.0, 14.0, 20.0, 26.0]:
		var bt := AssetFactory.spawn_ep3("env/VEG_Pine_B.glb", rng.randf_range(1.25, 1.65))
		bt.position = Vector3(bx, 0.0, -39.5 + rng.randf_range(-2.5, 2.5))
		bt.rotation_degrees.y = bx * 21.0
		add_child(bt)

	# Rocks, fallen logs, dry bushes & tree stumps along forest trails
	for rpos in [
		Vector3(-5.8, 0.0, 17.0), Vector3(6.8, 0.0, 19.0), Vector3(-6.2, 0.0, -6.5),
		Vector3(6.4, 0.0, -9.0), Vector3(-7.4, 0.0, -18.0), Vector3(8.0, 0.0, -23.0),
		Vector3(-6.5, 0.0, -31.5), Vector3(6.8, 0.0, -31.0),
	]:
		var rock := AssetFactory.spawn_ep3("env/RCK_Boulder_M.glb", rng.randf_range(0.85, 1.35))
		rock.position = rpos
		rock.rotation_degrees.y = rng.randf_range(0.0, 360.0)
		add_child(rock)

	for lpos in [
		[Vector3(-6.4, 0.0, 12.0), 32.0],
		[Vector3(6.8, 0.0, -2.5), -48.0],
		[Vector3(-5.8, 0.0, -14.0), 65.0],
		[Vector3(7.2, 0.0, -27.5), 14.0],
	]:
		var lg := AssetFactory.spawn_ep3("env/VEG_Log_B.glb", 0.85)
		lg.position = lpos[0]
		lg.rotation_degrees.y = float(lpos[1])
		add_child(lg)

	for bpos in [
		Vector3(-4.2, 0.0, 21.0), Vector3(4.5, 0.0, 16.0), Vector3(-4.8, 0.0, -4.0),
		Vector3(4.8, 0.0, -12.0), Vector3(-4.4, 0.0, -22.5), Vector3(6.2, 0.0, -16.5),
	]:
		var bush := AssetFactory.spawn_ep3("env/VEG_Bush_Dry.glb", 0.9)
		bush.position = bpos
		add_child(bush)

	# REAL ALPHA-TEXTURED BROADLEAF OAK, DECIDUOUS TREES, FERNS & DRY GRASS lining the entire forestry highway & clearings!
	# (Zero untextured cartoon spheres or flat boxes — every leaf & grass card uses real alpha-cutout textures!)
	for rz in [32.0, 37.0, 42.0, 47.0, 52.0, 57.0, 62.0, 68.0]:
		for side in [-1.0, 1.0]:
			if rz >= 59.0 and side < 0.0:
				continue  # Keep Warung Kopi Gunung clearing open on West side!
			var idx_pick := (int(rz) + (1 if side > 0.0 else 0)) % 3
			var t_road: Node3D
			if idx_pick == 0:
				t_road = AssetFactory.spawn_ep3("custom/ep3_broadleaf_tree.glb", rng.randf_range(0.88, 1.15))
			elif idx_pick == 1:
				t_road = AssetFactory.spawn_ep3("custom/ep3_deciduous_tree.glb", rng.randf_range(0.85, 1.10))
			else:
				t_road = AssetFactory.spawn_ep3("env/VEG_Pine_B.glb", rng.randf_range(1.0, 1.35))
			t_road.position = Vector3(side * rng.randf_range(5.8, 9.6), 0.0, rz)
			t_road.rotation_degrees.y = rng.randf_range(0.0, 360.0)
			add_child(t_road)

			var fern := AssetFactory.spawn_ep3("custom/ep3_fern_clump.glb" if int(rz) % 2 == 0 else "env/VEG_Grass_Dry.glb", rng.randf_range(0.9, 1.35))
			fern.position = Vector3(side * rng.randf_range(3.0, 4.5), 0.0, rz + rng.randf_range(-1.8, 1.8))
			fern.rotation_degrees.y = rng.randf_range(0.0, 360.0)
			add_child(fern)

	# Extra alpha-textured forest ferns & dry grass around Menara 07, Generator Shed, and North Camp!
	for fpos in [
		Vector3(-4.0, 0.0, 10.5), Vector3(-4.4, 0.0, 2.5), Vector3(4.4, 0.0, 4.0),
		Vector3(4.8, 0.0, -5.5), Vector3(-4.2, 0.0, -10.5), Vector3(3.8, 0.0, -15.5),
		Vector3(-3.5, 0.0, -19.0), Vector3(5.6, 0.0, -22.5), Vector3(-4.5, 0.0, -25.5),
		Vector3(4.5, 0.0, -26.5),
	]:
		var f_clump := AssetFactory.spawn_ep3("custom/ep3_fern_clump.glb", rng.randf_range(0.95, 1.35))
		f_clump.position = fpos
		f_clump.rotation_degrees.y = rng.randf_range(0.0, 360.0)
		add_child(f_clump)

	# Wooden utility poles carrying forestry power cable from South Gate -> Generator Shed -> Menara 07!
	var pole_pts := [Vector3(-4.8, 0.0, 25.0), Vector3(-5.6, 0.0, 15.5), Vector3(-6.8, 0.0, 7.2)]
	for pp in pole_pts:
		var wp := AssetFactory.spawn_f2f("city/pole_wood.glb", 0.85)
		wp.position = pp
		add_child(wp)
	for i in range(pole_pts.size() - 1):
		AssetFactory.add_power_wire(self, pole_pts[i] + Vector3(0, 6.2, 0), pole_pts[i + 1] + Vector3(0, 6.2, 0), 0.42)
	AssetFactory.add_power_wire(self, Vector3(-6.8, 6.0, 7.2), Vector3(-2.3, 6.8, 2.3), 0.35)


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
	# Serving counter + hot coffee mug + wooden stools + warm lantern + missing poster
	AssetFactory.make_box_collider(self, Vector3(0.75, 0.96, 3.6), Vector3(-3.55, 0.48, 64.5), wood_cnt)
	var mug := AssetFactory.spawn_psx_detail("prop_coffee_mug.glb", 1.3)
	mug.position = Vector3(-3.35, 0.97, 64.2)
	add_child(mug)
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

	# Wooden Warning Signboard facing arriving player ("Sektor Utara — Dilarang Lewat >800m")
	AssetFactory.make_box_collider(self, Vector3(0.14, 1.9, 0.14), Vector3(3.0, 0.95, 23.2), beam_mat)
	AssetFactory.make_box_collider(self, Vector3(1.5, 0.85, 0.10), Vector3(3.0, 1.65, 23.2), wood_wall, false)

	# Gatekeeper Pak Darman (custom Blender rigged Ranger NPC playing Idle!)
	ranger_darman = AssetFactory.spawn_ep3("custom/ep3_ranger_darman.glb", 1.0)
	ranger_darman.position = Vector3(-1.55, 0.0, 25.3)
	ranger_darman.rotation_degrees.y = 65.0
	add_child(ranger_darman)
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

	var jerry := AssetFactory.spawn_f2f("props/ph_metal_jerrycan.glb", 1.1)
	jerry.position = Vector3(-6.05, 0.14, 7.15)
	jerry.rotation_degrees.y = -32.0
	add_child(jerry)

	var gen_fuse := AssetFactory.spawn_f2f("props/ph_power_box_01.glb", 0.95)
	gen_fuse.position = Vector3(-7.90, 1.25, 6.5)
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
	var glass_mat := AssetFactory.make_glass_material()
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

	# West wall (full panoramic view over Generator Shed & West Woods)
	AssetFactory.make_box_collider(self, Vector3(0.16, 1.05, 4.6), Vector3(-2.3, 6.52, 0.0), wall_ext)
	AssetFactory.make_box_collider(self, Vector3(0.05, 1.50, 4.4), Vector3(-2.3, 7.80, 0.0), glass_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.16, 0.30, 4.6), Vector3(-2.3, 8.70, 0.0), wall_ext, false)

	# South wall (full panoramic view toward South Gate & Ranger Pickup)
	AssetFactory.make_box_collider(self, Vector3(4.6, 1.05, 0.16), Vector3(0.0, 6.52, 2.3), wall_ext)
	AssetFactory.make_box_collider(self, Vector3(4.4, 1.50, 0.05), Vector3(0.0, 7.80, 2.3), glass_mat, false)
	AssetFactory.make_box_collider(self, Vector3(4.6, 0.30, 0.16), Vector3(0.0, 8.70, 2.3), wall_ext, false)

	# East wall with Entry Door opening at z = -1.6..-0.4 (right beside top of stairs!)
	AssetFactory.make_box_collider(self, Vector3(0.16, 1.05, 2.7), Vector3(2.3, 6.52, 0.95), wall_ext)
	AssetFactory.make_box_collider(self, Vector3(0.05, 1.50, 2.6), Vector3(2.3, 7.80, 0.95), glass_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.16, 2.85, 0.7), Vector3(2.3, 7.42, -1.95), wall_ext)
	AssetFactory.make_box_collider(self, Vector3(0.16, 0.65, 1.25), Vector3(2.3, 8.52, -1.0), wall_ext, false)

	# Hinged Wooden Lookout Cabin Door (opens outward onto East catwalk!)
	tower_door_pivot = Node3D.new()
	tower_door_pivot.position = Vector3(2.3, 6.0, -1.58)
	add_child(tower_door_pivot)
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.10, 2.15, 1.12), Vector3(0.0, 1.08, 0.56), wall_int)
	AssetFactory.make_box_collider(tower_door_pivot, Vector3(0.14, 0.12, 0.16), Vector3(0.0, 1.02, 0.96), AssetFactory.make_solid_material(Color(0.75, 0.62, 0.28), 0.3, 0.8), false)

	# Overhanging Pyramid Cabin Roof & Ceiling
	AssetFactory.make_box_collider(self, Vector3(6.2, 0.24, 6.2), Vector3(0.0, 8.95, 0.0), roof_mat, false)
	AssetFactory.make_box_collider(self, Vector3(4.2, 0.42, 4.2), Vector3(0.0, 9.25, 0.0), roof_mat, false)
	AssetFactory.make_box_collider(self, Vector3(1.8, 0.36, 1.8), Vector3(0.0, 9.60, 0.0), roof_mat, false)
	AssetFactory.make_box_collider(self, Vector3(4.6, 0.10, 4.6), Vector3(0.0, 8.80, 0.0), wall_int, false)

	# 5. RICH LIVED-IN OBSERVATION CABIN INTERIOR (y = 6.0m!)
	# Center Osborne Fire Finder + VHF Radio Console!
	fire_finder_node = AssetFactory.spawn_ep3("custom/ep3_fire_finder.glb", 1.0)
	fire_finder_node.position = Vector3(0.0, 6.0, 0.0)
	add_child(fire_finder_node)
	AssetFactory.make_box_collider(self, Vector3(0.95, 1.1, 0.72), Vector3(0.12, 6.55, 0.0), null, true, false)

	# Lookout Desk (West side) + Chair + Vintage 35mm Flash Camera + Oil Lantern + Books
	AssetFactory.make_box_collider(self, Vector3(0.78, 0.78, 1.65), Vector3(-1.72, 6.39, 0.15), wall_int)
	var chair := AssetFactory.spawn_f2f("interior/od_chair.glb", 0.95)
	chair.position = Vector3(-1.05, 6.0, 0.15)
	chair.rotation_degrees.y = -95.0
	add_child(chair)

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

	# Real Sculpted Poly Haven CC0 Ranger Bunk Bed (South-East corner — elevated for UNDER-BED HIDING SPOT!)
	var ph_tower_bed := AssetFactory.spawn_f2f("props/ph_vintage_day_bed.glb", 0.96)
	ph_tower_bed.position = Vector3(1.50, 6.26, 1.28)
	ph_tower_bed.rotation_degrees.y = 90.0
	add_child(ph_tower_bed)
	AssetFactory.make_box_collider(self, Vector3(1.22, 0.36, 1.80), Vector3(1.50, 6.78, 1.28), null, true, false)

	# Floor carpet + Real Poly Haven Wall Clock
	var rug := AssetFactory.spawn_f2f("interior/od_carpet.glb", 0.95)
	rug.position = Vector3(0.0, 6.085, 0.0)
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
	var tower_box := AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 0.92)
	tower_box.position = Vector3(-0.85, 6.0, 1.85)
	tower_box.rotation_degrees.y = 16.0
	add_child(tower_box)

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

	var firepit := AssetFactory.spawn_ep3("env/PRP_FirePit.glb", 0.72)
	firepit.position = Vector3(1.1, 0.35, -20.8)
	add_child(firepit)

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
	# Stone ritual altar + blazing bonfire + deer skull + melted candles
	AssetFactory.make_box_collider(ritual_group, Vector3(1.8, 0.85, 1.2), Vector3(0.0, 0.42, -1.8), stone_mat, false)
	var altar_skull := AssetFactory.spawn_ep3("props/SM_DeerSkull_01.glb", 1.65)
	altar_skull.position = Vector3(0.0, 0.86, -1.8)
	ritual_group.add_child(altar_skull)
	for cx in [-0.65, 0.65]:
		var cc := AssetFactory.spawn_ep3("props/SM_CandleCluster_01.glb", 1.45)
		cc.position = Vector3(cx, 0.86, -1.7)
		ritual_group.add_child(cc)

	var bonfire := AssetFactory.spawn_ep3("env/PRP_FirePit.glb", 1.18)
	bonfire.position = Vector3(0.0, 0.05, 0.2)
	ritual_group.add_child(bonfire)

	# Layered organic orange-crimson fire core seated inside the stone firepit
	for fcfg in [
		[Vector3(0.0, 0.56, 0.2), 0.06, 0.42, 0.95, Color(1.0, 0.34, 0.05), 3.6],
		[Vector3(0.14, 0.46, 0.30), 0.04, 0.26, 0.68, Color(1.0, 0.58, 0.12), 4.2],
		[Vector3(-0.14, 0.44, 0.12), 0.04, 0.24, 0.62, Color(1.0, 0.42, 0.08), 3.8],
	]:
		var flame_mesh := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = float(fcfg[1])
		fm.bottom_radius = float(fcfg[2])
		fm.height = float(fcfg[3])
		flame_mesh.mesh = fm
		flame_mesh.position = fcfg[0]
		flame_mesh.material_override = AssetFactory.make_solid_material(fcfg[4], 0.2, 0.0, float(fcfg[5]))
		ritual_group.add_child(flame_mesh)

	ritual_fire_light = OmniLight3D.new()
	ritual_fire_light.position = Vector3(0.0, 2.0, 0.2)
	ritual_fire_light.light_color = Color(1.0, 0.38, 0.10)
	ritual_fire_light.light_energy = 10.5
	ritual_fire_light.omni_range = 30.0
	ritual_group.add_child(ritual_fire_light)

	# 4 Mixamo-Rigged Robed Deer-Mask Cultists chanting around the blazing altar!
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
	# Active hunter cultist that climbs Menara Pantau 07 during Act 5 climax!
	stalker_cultist = AssetFactory.spawn_ep3("custom/ep3_cultist_robed.glb", 1.06)
	stalker_cultist.position = Vector3(0.0, 0.0, -12.0)
	stalker_cultist.visible = false
	add_child(stalker_cultist)

	stalker_anim = stalker_cultist.find_child("AnimationPlayer", true, false) as AnimationPlayer
	stalker_torch_light = OmniLight3D.new()
	stalker_torch_light.position = Vector3(0.28, 1.55, 0.36)
	stalker_torch_light.light_color = Color(1.0, 0.44, 0.12)
	stalker_torch_light.light_energy = 3.6
	stalker_torch_light.omni_range = 10.5
	stalker_cultist.add_child(stalker_torch_light)


func play_stalker_anim(anim_name: String) -> void:
	if stalker_anim != null and stalker_anim.has_animation(anim_name):
		if stalker_anim.current_animation != anim_name:
			stalker_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
			stalker_anim.play(anim_name, 0.18)


func snap_cultists_toward_tower() -> void:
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

	# Living firelight & oil lantern flicker!
	if campfire_light != null:
		campfire_light.light_energy = 3.0 + sin(_flicker_t * 7.4) * 0.45 + cos(_flicker_t * 13.2) * 0.25
	if ritual_fire_light != null and ritual_group.visible:
		ritual_fire_light.light_energy = 9.2 + sin(_flicker_t * 8.1) * 1.4 + cos(_flicker_t * 15.0) * 0.75
	if skull_candle_light != null and skull_omen_group.visible:
		skull_candle_light.light_energy = 2.2 + sin(_flicker_t * 9.5) * 0.35
	if desk_lantern_light != null:
		desk_lantern_light.light_energy = (1.35 if _power_on else 1.85) + sin(_flicker_t * 6.2) * 0.14
	if stalker_torch_light != null and stalker_cultist.visible:
		stalker_torch_light.light_energy = 3.5 + sin(_flicker_t * 11.0) * 0.5
