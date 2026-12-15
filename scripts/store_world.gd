class_name StoreWorld
extends Node3D

var world_env: WorldEnvironment
var _saved_env: Environment
var world_glb: Node3D
var ceiling_lights: Array[OmniLight3D] = []
var ceiling_mats: Array[StandardMaterial3D] = []
var backroom_light: OmniLight3D
var office_lamp_light: OmniLight3D
var fridge_light: OmniLight3D
var emergency_light: OmniLight3D
var street_light: OmniLight3D
var moon_light: DirectionalLight3D
var rain_emitters: Array[GPUParticles3D] = []
var glass_mat: ShaderMaterial
var lightning_light: DirectionalLight3D
var police_blue: OmniLight3D
var police_red: OmniLight3D
var current_weather := "clear_night"
var time_of_day := "night"

# Smooth spring-animated doors
var front_door_pivot: Node3D
var backroom_door_pivot: Node3D
var rear_door_pivot: Node3D
var _front_target_deg := 0.0
var _backroom_target_deg := 0.0
var _rear_target_deg := 0.0

# Gameplay, daily-life & investigation props
var logbook_node: Node3D
var office_report_node: Node3D
var cigarette_clue_node: Node3D
var spare_key_node: Node3D
var coffee_mug_node: Node3D
var restock_box_backroom: Node3D
var restock_box_fridge: Node3D
var trash_bag_indoor: Node3D
var dumpster_node: Node3D
var counter_item_1: Node3D
var counter_item_2: Node3D
var cctv_monitor_node: Node3D
var fridge_node: Node3D
var scooter_node: Node3D
var police_car_node: Node3D
var rear_bucket_body: RigidBody3D
var front_lock_mesh: MeshInstance3D

# Living midnight highway traffic (cohesive GGBot sedans & taxi with headlights!)
var _traffic_cars: Array[Dictionary] = []

var cctv_viewports: Array[SubViewport] = []
var cctv_textures: Array[ViewportTexture] = []
var hiding_spots: Array[Dictionary] = []

var _flicker_timer := 0.0
var _lightning_timer := 8.0
var _lightning_flash := 0.0
var _police_phase := 0.0


func _ready() -> void:
	_build_environment()
	_build_blender_world()
	_build_dynamic_doors()
	_build_dynamic_props_and_vehicles()
	_build_free_roam_bounds()
	_build_lighting()
	_build_cctv_cameras()
	_setup_hiding_spots()


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = AssetFactory.make_psx_night_sky()
	env.background_energy_multiplier = 0.62
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.11, 0.14, 0.21)
	env.ambient_light_energy = 0.24
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.50
	env.glow_strength = 0.80
	env.glow_bloom = 0.14
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.032, 0.044, 0.068)
	env.fog_density = 0.011
	env.fog_sky_affect = 0.32
	_saved_env = env
	world_env.environment = env
	add_child(world_env)


func set_env_active(active: bool) -> void:
	if world_env != null:
		world_env.environment = _saved_env if active else null


func set_time_of_day(tod: String) -> void:
	time_of_day = tod
	if _saved_env == null:
		return
	if tod == "evening":
		_saved_env.sky = AssetFactory.make_psx_day_sky(0.55)
		_saved_env.background_energy_multiplier = 0.55
		_saved_env.ambient_light_color = Color(0.42, 0.30, 0.24)
		_saved_env.ambient_light_energy = 0.48
		_saved_env.fog_light_color = Color(0.30, 0.21, 0.18)
		_saved_env.fog_density = 0.008
		if moon_light != null:
			moon_light.light_color = Color(1.0, 0.68, 0.42)
			moon_light.light_energy = 0.82
	else:
		_saved_env.sky = AssetFactory.make_psx_night_sky()
		_saved_env.ambient_light_color = Color(0.11, 0.14, 0.21)
		_saved_env.ambient_light_energy = 0.34
		if moon_light != null:
			moon_light.light_color = Color(0.64, 0.75, 0.94)
		set_weather(current_weather)


func _build_blender_world() -> void:
	# Rain-streaked glass shader for storefront & front door
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = load("res://shaders/rain_glass.gdshader")
	glass_mat.set_shader_parameter("rain_amount", 0.0)

	# Load the full 360m wide Blender-authored Puni Mart 24 Jam & Indonesian Roadside World GLB
	# Includes 78 auto-generated `-col` static colliders, PBR materials, curved highway, roadblocks at X=+-58m,
	# and authentic Indonesian neighbors (TB. Sumber Rezeki, Bengkel Motor Berkah, Warung Soto Lamongan, Apotek Sehat Mandiri, Laundry Kiloan Kilat)!
	var glb_path := "res://assets/worlds/ep1_puni_mart_world.glb"
	var sc := load(glb_path) as PackedScene
	if sc != null:
		world_glb = sc.instantiate() as Node3D
		world_glb.name = "PuniMartBlenderWorld"
		add_child(world_glb)
		_post_process_blender_world(world_glb)
	else:
		push_error("[StoreWorld] Failed to load %s" % glb_path)


func _post_process_blender_world(root: Node) -> void:
	ceiling_mats.clear()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var n := mi.name
			# Apply dynamic rain-streak glass shader to storefront front glass panels
			if n.begins_with("JM_Front_Glass"):
				mi.material_override = glass_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Collect ceiling fluorescent tubes so power outages & flicker visibly dim/flash them!
			elif n.begins_with("JM_LightTube"):
				var fmat := AssetFactory.make_solid_material(Color(0.88, 0.98, 0.94), 0.2, 0.0, 2.2)
				mi.material_override = fmat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ceiling_mats.append(fmat)
			# Ensure smooth anisotropic filtering & disable shadow casting on distant horizon trees for 60 FPS iOS!
			else:
				if n.begins_with("Tree_") or n.begins_with("Shrub_") or n.begins_with("Wire_") or n.begins_with("RoadDash_"):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if mi.mesh != null:
					for s in range(mi.mesh.get_surface_count()):
						var m := mi.mesh.surface_get_material(s)
						if m is StandardMaterial3D:
							(m as StandardMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		for c in cur.get_children():
			stack.append(c)

	# Bind static Blender props that Episode1Director toggles/references
	coffee_mug_node = root.find_child("Prop_CoffeeMug", true, false) as Node3D
	cctv_monitor_node = root.find_child("Prop_CCTVMonitor", true, false) as Node3D
	fridge_node = root.find_child("Beverage_Chiller_col", true, false) as Node3D
	dumpster_node = root.find_child("Prop_FrontTrash_col", true, false) as Node3D


func _build_dynamic_doors() -> void:
	var frame_mat := AssetFactory.make_solid_material(Color(0.14, 0.16, 0.18), 0.52, 0.45)

	# 1. Front Storefront Glass Door (exact match to Blender opening X:-0.74..+0.74, Z=-6.0, Y:0..2.36)
	front_door_pivot = _make_door(Vector3(-0.70, 0.0, -6.0), 1.40, 2.34, glass_mat, frame_mat, true)
	front_lock_mesh = MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.18, 0.06, 0.08)
	front_lock_mesh.mesh = lb
	front_lock_mesh.material_override = AssetFactory.make_solid_material(Color(0.75, 0.78, 0.8), 0.35, 0.7)
	front_lock_mesh.position = Vector3(1.24, 0.42, 0.05)
	front_door_pivot.add_child(front_lock_mesh)

	# 2. Backroom Partition Door (exact match to Blender opening X:-0.60..+0.55, Z=+2.0, Y:0..2.28)
	var door_wood := AssetFactory.make_pbr_material("kost_wood_door", Vector3.ONE, 0.65, 0.05)
	backroom_door_pivot = _make_door(Vector3(-0.56, 0.0, 2.0), 1.08, 2.24, door_wood, frame_mat, false)

	# 3. Rear Steel Service Door (exact match to Blender opening X:2.22..3.38, Z=+6.0, Y:0..2.26)
	var metal_door := AssetFactory.make_pbr_material("locker_metal", Vector3.ONE, 0.6, 0.35)
	rear_door_pivot = _make_door(Vector3(2.26, 0.0, 6.0), 1.08, 2.22, metal_door, frame_mat, false)


func _make_door(hinge_pos: Vector3, width: float, height: float, panel_mat: Material, frame_mat: Material, is_glass: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = hinge_pos
	add_child(pivot)
	var body := StaticBody3D.new()
	body.position = Vector3(width * 0.5, height * 0.5, 0.0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, height, 0.06)
	mi.mesh = bm
	mi.material_override = panel_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_glass else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mi)
	if is_glass:
		# Aluminum perimeter rails around glass entrance door so it reads crisp against the night!
		for ry in [-height * 0.46, height * 0.46]:
			var rmi := MeshInstance3D.new()
			var rbm := BoxMesh.new()
			rbm.size = Vector3(width, 0.09, 0.075)
			rmi.mesh = rbm
			rmi.material_override = frame_mat
			rmi.position = Vector3(0.0, ry, 0.0)
			body.add_child(rmi)
		for rx in [-width * 0.47, width * 0.47]:
			var smi := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector3(0.08, height, 0.075)
			smi.mesh = sbm
			smi.material_override = frame_mat
			smi.position = Vector3(rx, 0.0, 0.0)
			body.add_child(smi)
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.045, 0.34, 0.12)
	handle.mesh = hm
	handle.material_override = frame_mat
	handle.position = Vector3(width * 0.38, -0.06, 0.0)
	body.add_child(handle)
	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(width, height, 0.08)
	col.shape = cs
	body.add_child(col)
	pivot.add_child(body)
	return pivot


func _build_dynamic_props_and_vehicles() -> void:
	# Dynamic Gameplay Props (toggled/picked up during Acts 1-5)
	logbook_node = AssetFactory.spawn_psx_detail("prop_logbook.glb", 1.15)
	logbook_node.position = Vector3(-2.58, 1.032, -1.58)
	logbook_node.rotation_degrees.y = -18.0
	add_child(logbook_node)

	counter_item_1 = AssetFactory.spawn_f2f("props/sig_chips.glb", 1.0)
	counter_item_1.position = Vector3(-2.36, 1.03, -2.54)
	counter_item_1.rotation_degrees.y = -32.0
	counter_item_1.visible = false
	add_child(counter_item_1)

	counter_item_2 = AssetFactory.spawn_f2f("props/sig_noodle.glb", 1.15)
	counter_item_2.position = Vector3(-2.36, 1.03, -2.78)
	counter_item_2.rotation_degrees.y = 24.0
	counter_item_2.visible = false
	add_child(counter_item_2)

	trash_bag_indoor = AssetFactory.spawn_f2f("city/city_trashbag.glb", 0.95)
	trash_bag_indoor.position = Vector3(-4.25, 0.02, 0.95)
	add_child(trash_bag_indoor)
	AssetFactory.add_contact_shadow(self, 0.65, 0.65, Vector3(-4.25, 0.02, 0.95))

	office_report_node = AssetFactory.spawn_psx_detail("prop_envelope.glb", 1.25)
	office_report_node.position = Vector3(-2.62, 0.848, 5.22)
	office_report_node.rotation_degrees.y = 14.0
	add_child(office_report_node)

	spare_key_node = AssetFactory.spawn_psx_detail("prop_key.glb", 1.75)
	spare_key_node.position = Vector3(-2.12, 0.850, 5.22)
	spare_key_node.rotation_degrees.y = -28.0
	add_child(spare_key_node)

	if coffee_mug_node == null:
		coffee_mug_node = AssetFactory.spawn_f2f("props/f2f_coffee_mug.glb", 1.15)
		coffee_mug_node.position = Vector3(-1.88, 0.842, 5.02)
		add_child(coffee_mug_node)

	restock_box_backroom = AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 1.05)
	restock_box_backroom.position = Vector3(0.25, 0.02, 4.65)
	restock_box_backroom.rotation_degrees.y = 12.0
	add_child(restock_box_backroom)

	restock_box_fridge = AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 1.05)
	restock_box_fridge.position = Vector3(2.95, 0.02, 0.85)
	restock_box_fridge.rotation_degrees.y = -18.0
	restock_box_fridge.visible = false
	add_child(restock_box_fridge)

	# Extra compost bags beside Prop_FrontTrash_col so the front trash disposal area is unmistakable!
	var front_bags := AssetFactory.spawn_f2f("props/ph_compost_bags.glb", 1.1)
	front_bags.position = Vector3(-5.32, 0.01, -6.72)
	front_bags.rotation_degrees.y = -24.0
	add_child(front_bags)
	if dumpster_node == null:
		dumpster_node = front_bags

	# Lit cigarette clue on wet concrete near front trash bin
	cigarette_clue_node = AssetFactory.spawn_psx_detail("prop_cigarette.glb", 1.35)
	cigarette_clue_node.position = Vector3(-5.1, 0.022, -7.2)
	cigarette_clue_node.rotation_degrees.y = 38.0
	var ember_l := OmniLight3D.new()
	ember_l.light_color = Color(1.0, 0.34, 0.08)
	ember_l.light_energy = 0.65
	ember_l.omni_range = 1.4
	ember_l.position = Vector3(0.08, 0.04, 0.0)
	cigarette_clue_node.add_child(ember_l)
	cigarette_clue_node.visible = false
	add_child(cigarette_clue_node)

	# REAL RigidBody3D Physical Paint Bucket propping rear door!
	rear_bucket_body = RigidBody3D.new()
	rear_bucket_body.mass = 2.4
	rear_bucket_body.linear_damp = 0.6
	rear_bucket_body.angular_damp = 0.8
	rear_bucket_body.position = Vector3(2.82, 0.03, 5.55)
	var bmesh := AssetFactory.spawn_psx_detail("prop_paint_bucket.glb", 1.05)
	rear_bucket_body.add_child(bmesh)
	var bcol := CollisionShape3D.new()
	var bcyl := CylinderShape3D.new()
	bcyl.radius = 0.17
	bcyl.height = 0.36
	bcol.shape = bcyl
	bcol.position.y = 0.18
	rear_bucket_body.add_child(bcol)
	add_child(rear_bucket_body)

	# Dynamic Story Vehicles (spawned in Act 3 & Act 5 — NEVER double-parked with Blender vehicles!)
	scooter_node = AssetFactory.spawn_f2f("vehicles/vespa_scooter.glb", 1.0)
	scooter_node.position = Vector3(3.6, 0.01, -10.4)
	scooter_node.rotation_degrees.y = -32.0
	scooter_node.visible = false
	AssetFactory.add_contact_shadow(scooter_node, 1.2, 1.8)
	add_child(scooter_node)

	police_car_node = AssetFactory.spawn_f2f("vehicles/ggbot_police.glb", 1.0)
	police_car_node.position = Vector3(-1.8, 0.01, -11.4)
	police_car_node.rotation_degrees.y = 12.0
	police_car_node.visible = false
	AssetFactory.add_contact_shadow(police_car_node, 4.5, 2.0)
	add_child(police_car_node)

	# LIVING WIDE-HIGHWAY TRAFFIC (lanes aligned to Blender curved highway centerline Z=-21.0: -18.8 & -23.2!)
	# GGBot front grille is at local -X -> rotate 180 for +X travel, 0 for -X travel!
	_traffic_cars.clear()
	for tc in [
		{"model": "vehicles/ggbot_sedan_blue.glb", "z": -18.8, "dir": 1.0, "speed": 11.5, "x": -48.0, "wait": 5.0},
		{"model": "vehicles/ggbot_taxi.glb", "z": -23.2, "dir": -1.0, "speed": 13.0, "x": 48.0, "wait": 14.0},
	]:
		var car := AssetFactory.spawn_f2f(tc["model"], 1.0)
		car.position = Vector3(tc["x"], -0.02, tc["z"])
		car.rotation_degrees.y = 180.0 if tc["dir"] > 0.0 else 0.0
		var hl := SpotLight3D.new()
		hl.light_color = Color(1.0, 0.94, 0.78)
		hl.light_energy = 6.2
		hl.spot_range = 24.0
		hl.spot_angle = 36.0
		hl.position = Vector3(-2.22, 0.65, 0.0)
		hl.rotation_degrees.y = 90.0
		car.add_child(hl)
		add_child(car)
		tc["node"] = car
		tc["light"] = hl
		_traffic_cars.append(tc)

	# STRICTLY EXTERIOR-ONLY 3D Rain Particles covering wide forecourt, highway & rear alley (ZERO indoor penetration!)
	rain_emitters.clear()
	var rain_zones := [
		[Vector3(0.0, 6.8, -19.5), Vector3(26.0, 0.3, 11.5), 620],
		[Vector3(0.0, 6.4, 10.6), Vector3(6.8, 0.3, 2.8), 180],
	]
	for rz in rain_zones:
		var rp := GPUParticles3D.new()
		rp.amount = int(rz[2])
		rp.lifetime = 0.58
		rp.emitting = false
		rp.position = rz[0]
		var ext: Vector3 = rz[1]
		rp.visibility_aabb = AABB(Vector3(-ext.x - 1.0, -7.6, -ext.z - 1.0), Vector3((ext.x + 1.0) * 2.0, 8.6, (ext.z + 1.0) * 2.0))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = ext
		pm.direction = Vector3(0.0, -1.0, 0.0)
		pm.spread = 0.8
		pm.initial_velocity_min = 12.5
		pm.initial_velocity_max = 15.5
		pm.gravity = Vector3(0.0, -3.5, 0.0)
		rp.process_material = pm
		var drop_mesh := BoxMesh.new()
		drop_mesh.size = Vector3(0.011, 0.34, 0.011)
		var drop_mat := StandardMaterial3D.new()
		drop_mat.albedo_color = Color(0.68, 0.78, 0.86, 0.30)
		drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		drop_mesh.material = drop_mat
		rp.draw_pass_1 = drop_mesh
		add_child(rp)
		rain_emitters.append(rp)


func _build_free_roam_bounds() -> void:
	# EXPANSIVE FREE-ROAM HIGHWAY BOUNDS:
	# Player can freely walk out of Puni Mart, across the 34m forecourt, across the 2-lane highway,
	# explore every Indonesian roadside shop, and walk all the way West & East up to the physical roadblock barriers at X = +-58m!
	# Invisible safety walls ONLY at the very outer roadblocks & behind distant building rows:
	AssetFactory.make_box_collider(self, Vector3(0.6, 6.0, 62.0), Vector3(-56.8, 3.0, -14.0), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.6, 6.0, 62.0), Vector3( 56.8, 3.0, -14.0), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(118.0, 6.0, 0.6), Vector3(0.0, 3.0, -43.0), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(118.0, 6.0, 0.6), Vector3(0.0, 3.0,  14.8), null, true, false)


func knock_rear_bucket_physically() -> void:
	if rear_bucket_body != null:
		rear_bucket_body.apply_impulse(Vector3(-2.6, 1.8, -5.8), Vector3(0.0, 0.25, 0.08))


func reset_rear_bucket() -> void:
	if rear_bucket_body != null:
		rear_bucket_body.linear_velocity = Vector3.ZERO
		rear_bucket_body.angular_velocity = Vector3.ZERO
		rear_bucket_body.position = Vector3(2.82, 0.03, 5.55)
		rear_bucket_body.rotation = Vector3.ZERO


func _build_lighting() -> void:
	moon_light = DirectionalLight3D.new()
	moon_light.rotation_degrees = Vector3(-34.0, -18.0, 0.0)
	moon_light.light_color = Color(0.64, 0.75, 0.94)
	moon_light.light_energy = 0.28
	add_child(moon_light)

	# 4 Sales Floor Overhead Lights (aligned with Blender JM_LightTube positions!)
	var light_positions := [
		Vector3(-2.4, 2.86, -3.6),
		Vector3( 2.4, 2.86, -3.6),
		Vector3( 2.4, 2.86, -0.4),
		Vector3(-2.4, 2.86, -0.4),
	]
	ceiling_lights.clear()
	for i in range(light_positions.size()):
		var p: Vector3 = light_positions[i]
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(0.86, 0.96, 0.91)
		l.light_energy = 0.92
		l.omni_range = 7.6
		l.shadow_enabled = (i < 2)
		add_child(l)
		ceiling_lights.append(l)

	backroom_light = OmniLight3D.new()
	backroom_light.position = Vector3(0.0, 2.76, 4.0)
	backroom_light.light_color = Color(0.95, 0.86, 0.68)
	backroom_light.light_energy = 1.20
	backroom_light.omni_range = 7.6
	add_child(backroom_light)

	office_lamp_light = OmniLight3D.new()
	office_lamp_light.position = Vector3(-1.82, 1.32, 5.42)
	office_lamp_light.light_color = Color(1.0, 0.82, 0.50)
	office_lamp_light.light_energy = 0.92
	office_lamp_light.omni_range = 3.8
	add_child(office_lamp_light)

	fridge_light = OmniLight3D.new()
	fridge_light.position = Vector3(3.15, 1.45, 0.92)
	fridge_light.light_color = Color(0.72, 0.90, 1.0)
	fridge_light.light_energy = 1.15
	fridge_light.omni_range = 5.4
	add_child(fridge_light)

	emergency_light = OmniLight3D.new()
	emergency_light.position = Vector3(0.0, 2.65, -5.55)
	emergency_light.light_color = Color(0.98, 0.16, 0.14)
	emergency_light.light_energy = 0.25
	emergency_light.omni_range = 6.5
	add_child(emergency_light)

	# Puni Mart Canopy & Forecourt Glow
	street_light = OmniLight3D.new()
	street_light.position = Vector3(0.0, 2.95, -7.8)
	street_light.light_color = Color(0.92, 0.96, 1.0)
	street_light.light_energy = 2.6
	street_light.omni_range = 15.0
	add_child(street_light)

	# Warm Sodium-Vapor Highway Streetlamps along the entire free-roam corridor!
	for slx in [-44.0, -24.0, -10.5, 10.5, 28.0, 48.0]:
		var sl := OmniLight3D.new()
		sl.position = Vector3(slx, 7.1, -18.0)
		sl.light_color = Color(1.0, 0.72, 0.36)
		sl.light_energy = 3.8
		sl.omni_range = 24.0
		add_child(sl)

	# Warm Indonesian roadside shopfront fills (TB. Sumber Rezeki, Bengkel, Warung Soto, Apotek, Laundry)
	for shop_l in [
		[Vector3(-1.5, 2.8, -30.5), Color(1.0, 0.78, 0.48), 2.0, 14.0],
		[Vector3(-17.0, 2.8, -30.8), Color(1.0, 0.74, 0.42), 1.8, 13.0],
		[Vector3(15.0, 2.8, -30.5), Color(1.0, 0.76, 0.44), 2.0, 13.0],
		[Vector3(-28.0, 3.0, -8.5), Color(0.75, 0.96, 0.88), 2.1, 14.0],
		[Vector3(28.0, 3.0, -8.5), Color(0.76, 0.88, 1.0), 1.8, 13.0],
		[Vector3(2.8, 2.55, 7.2), Color(1.0, 0.82, 0.56), 1.5, 9.5],
	]:
		var pl := OmniLight3D.new()
		pl.position = shop_l[0]
		pl.light_color = shop_l[1]
		pl.light_energy = float(shop_l[2])
		pl.omni_range = float(shop_l[3])
		add_child(pl)

	lightning_light = DirectionalLight3D.new()
	lightning_light.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	lightning_light.light_color = Color(0.78, 0.88, 1.0)
	lightning_light.light_energy = 0.0
	add_child(lightning_light)

	police_blue = OmniLight3D.new()
	police_blue.position = Vector3(-0.9, 1.85, -12.6)
	police_blue.light_color = Color(0.12, 0.42, 1.0)
	police_blue.light_energy = 0.0
	police_blue.omni_range = 24.0
	add_child(police_blue)

	police_red = OmniLight3D.new()
	police_red.position = Vector3(-1.9, 1.85, -12.6)
	police_red.light_color = Color(1.0, 0.12, 0.14)
	police_red.light_energy = 0.0
	police_red.omni_range = 24.0
	add_child(police_red)


func _build_cctv_cameras() -> void:
	var configs := [
		[Vector3(-3.8, 2.85, -6.4), Vector3(2.5, 0.5, -10.2)],
		[Vector3(-0.8, 2.85, -0.4), Vector3(-3.2, 1.1, -2.5)],
		[Vector3(4.5, 2.85, -5.2), Vector3(1.2, 1.0, 0.8)],
		[Vector3(1.4, 2.75, 9.2), Vector3(2.8, 1.45, 6.2)],
	]
	for cfg in configs:
		var vp := SubViewport.new()
		vp.size = Vector2i(320, 200)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 72.0
		vp.add_child(cam)
		cam.global_position = cfg[0]
		cam.look_at(cfg[1], Vector3.UP)
		cctv_viewports.append(vp)
		cctv_textures.append(vp.get_texture())


func set_cctv_active(active: bool) -> void:
	for vp in cctv_viewports:
		if vp != null:
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED


func _setup_hiding_spots() -> void:
	hiding_spots = [
		{
			"id": "spot_counter",
			"name": "Kolong Meja Kasir",
			"interact_pos": Vector3(-3.1, 0.7, -2.4),
			"enter_pos": Vector3(-3.25, 0.02, -2.45),
			"exit_pos": Vector3(-3.65, 0.02, -2.45),
			"look_yaw": -PI * 0.5,
			"look_pitch": -0.02,
			"eye_height": 0.72,
			"max_yaw": 0.65,
		},
		{
			"id": "spot_locker",
			"name": "Loker Karyawan Gudang",
			"interact_pos": Vector3(-4.0, 1.1, 4.75),
			"enter_pos": Vector3(-4.25, 0.02, 4.75),
			"exit_pos": Vector3(-3.45, 0.02, 4.75),
			"look_yaw": -PI * 0.5,
			"look_pitch": 0.0,
			"eye_height": 1.32,
			"max_yaw": 0.52,
		},
		{
			"id": "spot_fridge",
			"name": "Celah Pojok Kulkas",
			"interact_pos": Vector3(1.45, 0.8, 1.45),
			"enter_pos": Vector3(1.42, 0.02, 1.52),
			"exit_pos": Vector3(1.42, 0.02, 0.82),
			"look_yaw": 0.0,
			"look_pitch": -0.04,
			"eye_height": 0.88,
			"max_yaw": 0.62,
		},
		{
			"id": "spot_office",
			"name": "Kolong Meja Kantor Gudang",
			"interact_pos": Vector3(-2.45, 0.5, 4.85),
			"enter_pos": Vector3(-2.45, 0.02, 5.18),
			"exit_pos": Vector3(-2.45, 0.02, 4.25),
			"look_yaw": 0.0,
			"look_pitch": -0.02,
			"eye_height": 0.68,
			"max_yaw": 0.60,
		},
	]


func set_door_open(door: String, open: bool) -> void:
	match door:
		"front":
			_front_target_deg = -84.0 if open else 0.0
		"backroom":
			_backroom_target_deg = 86.0 if open else 0.0
		"rear":
			_rear_target_deg = -58.0 if open else 0.0


func set_front_locked(locked: bool) -> void:
	front_lock_mesh.position.x = 1.34 if locked else 1.24
	front_lock_mesh.material_override = AssetFactory.make_solid_material(
		Color(0.88, 0.25, 0.25) if locked else Color(0.75, 0.78, 0.80), 0.35, 0.7
	)


func set_weather(weather: String) -> void:
	current_weather = weather
	if _saved_env == null:
		return
	match weather:
		"clear_night":
			for rp in rain_emitters:
				rp.emitting = false
			if glass_mat != null:
				glass_mat.set_shader_parameter("rain_amount", 0.0)
			if time_of_day == "night":
				if moon_light != null:
					moon_light.light_energy = 0.28
				_saved_env.background_energy_multiplier = 0.62
				_saved_env.fog_light_color = Color(0.032, 0.044, 0.068)
				_saved_env.fog_density = 0.011
				_saved_env.fog_sky_affect = 0.32
		"foggy_wind":
			for rp in rain_emitters:
				rp.emitting = false
			if glass_mat != null:
				glass_mat.set_shader_parameter("rain_amount", 0.0)
			if moon_light != null:
				moon_light.light_energy = 0.16
			_saved_env.background_energy_multiplier = 0.42
			_saved_env.fog_light_color = Color(0.048, 0.060, 0.074)
			_saved_env.fog_density = 0.026
			_saved_env.fog_sky_affect = 0.62
		"drizzle":
			for rp in rain_emitters:
				rp.emitting = true
				rp.amount_ratio = 0.35
			if glass_mat != null:
				glass_mat.set_shader_parameter("rain_amount", 0.45)
			if moon_light != null:
				moon_light.light_energy = 0.08
			_saved_env.background_energy_multiplier = 0.24
			_saved_env.fog_light_color = Color(0.032, 0.042, 0.056)
			_saved_env.fog_density = 0.028
			_saved_env.fog_sky_affect = 0.82
		"storm":
			for rp in rain_emitters:
				rp.emitting = true
				rp.amount_ratio = 1.0
			if glass_mat != null:
				glass_mat.set_shader_parameter("rain_amount", 0.95)
			if moon_light != null:
				moon_light.light_energy = 0.0
			_saved_env.background_energy_multiplier = 0.12
			_saved_env.fog_light_color = Color(0.022, 0.028, 0.040)
			_saved_env.fog_density = 0.038
			_saved_env.fog_sky_affect = 0.92


func set_power_on(on: bool) -> void:
	for i in range(ceiling_lights.size()):
		ceiling_lights[i].light_energy = 0.92 if on else 0.0
	for m in ceiling_mats:
		m.emission_energy_multiplier = 2.0 if on else 0.0
	if backroom_light != null:
		backroom_light.light_energy = 1.05 if on else 0.0
	if office_lamp_light != null:
		office_lamp_light.light_energy = 0.85 if on else 0.0
	if fridge_light != null:
		fridge_light.light_energy = 1.05 if on else 0.28
	if emergency_light != null:
		emergency_light.light_energy = 0.25 if on else 1.45
	if _saved_env != null:
		_saved_env.ambient_light_energy = 0.24 if on else 0.06
		if not on:
			_saved_env.fog_density = 0.055


func update_environment(delta: float, power_on: bool, flicker_active: bool, police_active: bool) -> void:
	front_door_pivot.rotation_degrees.y = lerpf(front_door_pivot.rotation_degrees.y, _front_target_deg, minf(1.0, delta * 6.5))
	backroom_door_pivot.rotation_degrees.y = lerpf(backroom_door_pivot.rotation_degrees.y, _backroom_target_deg, minf(1.0, delta * 6.5))
	rear_door_pivot.rotation_degrees.y = lerpf(rear_door_pivot.rotation_degrees.y, _rear_target_deg, minf(1.0, delta * 5.0))

	# Smooth highway traffic cruising cleanly within the straight unblocked stretch (-48..+48) with headlight fade!
	for tc in _traffic_cars:
		var car_node: Node3D = tc["node"]
		var hl: SpotLight3D = tc["light"]
		if float(tc["wait"]) > 0.0:
			tc["wait"] = float(tc["wait"]) - delta
			car_node.visible = false
			continue
		car_node.visible = true
		var dir: float = float(tc["dir"])
		tc["x"] = float(tc["x"]) + dir * float(tc["speed"]) * delta
		var cx: float = float(tc["x"])
		car_node.position.x = cx
		var edge_fade := clampf((49.0 - absf(cx)) / 7.0, 0.0, 1.0)
		hl.light_energy = 6.2 * edge_fade
		if (dir > 0.0 and cx > 49.0) or (dir < 0.0 and cx < -49.0):
			tc["x"] = -49.0 if dir > 0.0 else 49.0
			tc["wait"] = randf_range(12.0, 24.0) if time_of_day == "night" else randf_range(5.0, 10.0)

	if power_on and flicker_active:
		_flicker_timer -= delta
		if _flicker_timer <= 0.0:
			_flicker_timer = randf_range(0.05, 0.24)
			var dim := randf() < 0.38
			if ceiling_lights.size() > 1:
				ceiling_lights[1].light_energy = 0.18 if dim else 0.92
			if ceiling_mats.size() > 1:
				ceiling_mats[1].emission_energy_multiplier = 0.30 if dim else 2.0
	elif not power_on:
		if fridge_light != null:
			fridge_light.light_energy = 0.24 + sin(Time.get_ticks_msec() * 0.014) * 0.08

	if current_weather == "storm":
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(9.0, 18.0)
			_lightning_flash = 1.4
	if _lightning_flash > 0.0:
		_lightning_flash = maxf(0.0, _lightning_flash - delta * 3.8)
		lightning_light.light_energy = _lightning_flash
	else:
		lightning_light.light_energy = 0.0

	if police_active:
		_police_phase += delta * 11.0
		var blue_on := sin(_police_phase) > 0.0
		police_blue.light_energy = 8.5 if blue_on else 0.4
		police_red.light_energy = 0.4 if blue_on else 8.5
	else:
		police_blue.light_energy = 0.0
		police_red.light_energy = 0.0
