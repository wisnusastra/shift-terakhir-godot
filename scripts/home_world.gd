class_name HomeWorld
extends Node3D

# Protagonist's Indonesian rented house (Rumah Kontrakan) — Late Afternoon 16:30 WIB!
# Cohesive Poly Haven CC0 photorealistic interior & 360-degree enclosed neighborhood with full solid colliders.
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var room_light: OmniLight3D
var porch_light: OmniLight3D
var front_door_pivot: Node3D
var _front_door_deg := 0.0

var alarm_node: Node3D
var coffee_mug_node: Node3D
var kettle_node: Node3D
var house_key_node: Node3D
var scooter_node: Node3D
var ceiling_fan_node: Node3D
var front_door_open := false


func _ready() -> void:
	_build_environment()
	_build_house()
	_build_neighborhood()


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = AssetFactory.make_psx_day_sky(0.88)
	env.background_energy_multiplier = 0.88
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.65, 0.52)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.74, 0.63, 0.52)
	env.fog_density = 0.0075
	env.fog_sky_affect = 0.20
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-26.0, 38.0, 0.0)
	sun_light.light_color = Color(1.0, 0.84, 0.62)
	sun_light.light_energy = 1.38
	sun_light.shadow_enabled = true
	add_child(sun_light)


func _build_house() -> void:
	var wood_floor := AssetFactory.make_pbr_material("kost_floor_wood", Vector3(4.5, 4.5, 1.0), 0.55)
	var wall_mat := AssetFactory.make_pbr_material("kost_wall", Vector3(3.0, 1.0, 1.0), 0.90)
	var ceil_mat := AssetFactory.make_pbr_material("ceiling_grid", Vector3(3.5, 3.5, 1.0), 0.95)
	var door_mat := AssetFactory.make_pbr_material("kost_wood_door", Vector3.ONE, 0.62)
	var wood_dark := AssetFactory.make_solid_material(Color(0.24, 0.16, 0.11), 0.72)
	var roof_mat := AssetFactory.make_f2f_material("corrugated_metal.png", Vector3(4.0, 3.0, 1.0), 0.76, 0.22)
	var concrete_mat := AssetFactory.make_f2f_material("concrete.png", Vector3(3.0, 2.0, 1.0), 0.86)
	var trim_dark := AssetFactory.make_solid_material(Color(0.16, 0.13, 0.11), 0.72)

	# House interior footprint: X in [-3.4..3.4], Z in [-3.0..3.0]
	AssetFactory.make_box_collider(self, Vector3(7.0, 0.2, 6.2), Vector3(0, -0.1, 0), wood_floor, true, false)
	AssetFactory.make_box_collider(self, Vector3(7.2, 0.18, 6.4), Vector3(0, 3.06, 0), ceil_mat, true, false)

	# Exterior pitched/overhanging porch roof & concrete terrace step (eliminates bare dark cube look from outside!)
	AssetFactory.make_box_collider(self, Vector3(8.2, 0.22, 8.6), Vector3(0.0, 3.24, -0.8), roof_mat, false, true)
	AssetFactory.make_box_collider(self, Vector3(7.2, 0.08, 2.2), Vector3(0.0, -0.02, -4.1), concrete_mat, true, false)
	for px in [-3.35, 3.35]:
		AssetFactory.make_box_collider(self, Vector3(0.16, 3.2, 0.16), Vector3(px, 1.6, -4.9), concrete_mat)

	# Solid House Walls (Front door opening at Z = -3.0, X in [-0.55..0.55])
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 6.2), Vector3(-3.4, 1.5, 0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 6.2), Vector3(3.4, 1.5, 0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(7.0, 3.0, 0.18), Vector3(0, 1.5, 3.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(2.86, 3.0, 0.18), Vector3(-1.98, 1.5, -3.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(2.86, 3.0, 0.18), Vector3(1.98, 1.5, -3.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(1.12, 0.84, 0.18), Vector3(0.0, 2.58, -3.0), wall_mat)

	# Exterior House Details: Outdoor AC Unit, Terrace Plastic Chair, Shuttered Window Frames!
	var ac_ext := AssetFactory.spawn_f2f("city/ph_aircon_unit.glb", 1.0)
	ac_ext.position = Vector3(-3.82, 1.65, -1.2)
	ac_ext.rotation_degrees.y = -90.0
	add_child(ac_ext)
	var porch_chair := AssetFactory.spawn_f2f("props/ph_monobloc_chair.glb", 1.0)
	porch_chair.position = Vector3(-2.35, 0.02, -4.15)
	porch_chair.rotation_degrees.y = 28.0
	add_child(porch_chair)
	AssetFactory.add_mesh_bounds_collider(self, porch_chair, 0.04)

	# Subtle exterior front window recess frame on right facade (visual realism, zero Z-fighting!)
	AssetFactory.make_box_collider(self, Vector3(1.28, 1.08, 0.06), Vector3(2.05, 1.62, -3.12), trim_dark, false, false)
	var win_glass := AssetFactory.make_solid_material(Color(0.22, 0.28, 0.34), 0.12, 0.25)
	AssetFactory.make_box_collider(self, Vector3(1.12, 0.92, 0.04), Vector3(2.05, 1.62, -3.14), win_glass, false, false)

	# Non-overlapping Ceiling Crown Molding & Thick Doorframe
	AssetFactory.add_room_trim(self, -3.4, 3.4, -3.0, 3.0, 2.97)
	AssetFactory.add_door_frame(self, Vector3(0.0, 0.0, -3.0), 1.12, 2.18, false)

	# Smooth hinged front door with metallic lever handle & solid collider
	front_door_pivot = Node3D.new()
	front_door_pivot.position = Vector3(-0.54, 0.0, -3.0)
	add_child(front_door_pivot)
	var body := StaticBody3D.new()
	body.position = Vector3(0.54, 1.09, 0.0)
	var dmi := MeshInstance3D.new()
	var dbm := BoxMesh.new()
	dbm.size = Vector3(1.08, 2.18, 0.06)
	dmi.mesh = dbm
	dmi.material_override = door_mat
	body.add_child(dmi)
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.14, 0.04, 0.12)
	handle.mesh = hm
	handle.material_override = AssetFactory.make_solid_material(Color(0.68, 0.62, 0.48), 0.32, 0.78)
	handle.position = Vector3(0.42, -0.06, 0.0)
	body.add_child(handle)
	var dcol := CollisionShape3D.new()
	var dcs := BoxShape3D.new()
	dcs.size = dbm.size
	dcol.shape = dcs
	body.add_child(dcol)
	front_door_pivot.add_child(body)

	# Clean Floor Rug & Entrance Mat (cleanly raised above floor, zero clipping with door!)
	var carpet := AssetFactory.spawn_f2f("interior/f2f_real_rug.glb", 1.15)
	carpet.position = Vector3(-0.15, 0.002, 0.25)
	add_child(carpet)

	var mat_door := AssetFactory.spawn_f2f("interior/f2f_real_doormat.glb", 1.05)
	mat_door.position = Vector3(0.0, 0.002, -2.35)
	add_child(mat_door)

	var wall_clock := AssetFactory.spawn_f2f("props/ph_wall_clock.glb", 0.95)
	wall_clock.position = Vector3(1.68, 2.15, -2.89)
	wall_clock.rotation_degrees.y = 0.0
	add_child(wall_clock)

	# Realistic Indonesian Wooden Bed with Mattress, Folded Sheet, Duvet, 2 Pillows & Guling!
	var ph_bed := AssetFactory.spawn_f2f("props/f2f_real_bed.glb", 1.0)
	ph_bed.position = Vector3(-2.52, 0.0, 1.72)
	ph_bed.rotation_degrees.y = 0.0
	add_child(ph_bed)
	AssetFactory.add_mesh_bounds_collider(self, ph_bed, 0.05)

	var nightstand := AssetFactory.spawn_f2f("props/ph_coffee_table_01.glb", 0.65)
	nightstand.position = Vector3(-1.42, 0.0, 2.38)
	add_child(nightstand)
	AssetFactory.add_mesh_bounds_collider(self, nightstand, 0.04)
	alarm_node = AssetFactory.spawn_f2f("props/ph_alarm_clock_01.glb", 1.15)
	alarm_node.position = Vector3(-1.42, 0.30, 2.38)
	alarm_node.rotation_degrees.y = 165.0
	add_child(alarm_node)

	# Poly Haven Wooden Drawer + Photorealistic CRT TV (cleanly inside West wall X=-3.3!)
	var drawer := AssetFactory.spawn_f2f("props/ph_vintage_wooden_drawer_01.glb", 0.85)
	drawer.position = Vector3(-2.78, 0.0, -0.55)
	drawer.rotation_degrees.y = 90.0
	add_child(drawer)
	AssetFactory.add_mesh_bounds_collider(self, drawer, 0.05)

	var tv := AssetFactory.spawn_f2f("props/ph_television_02.glb", 0.95)
	tv.position = Vector3(-2.74, 0.96, -0.55)
	tv.rotation_degrees.y = 90.0
	add_child(tv)

	# FIXED Fuse Box Placement (back flush against Z=-2.91 front wall, cabinet front facing +Z into room!)
	var fuse_box := AssetFactory.spawn_f2f("props/ph_power_box_01.glb", 0.72)
	fuse_box.position = Vector3(1.12, 1.18, -2.58)
	fuse_box.rotation_degrees.y = 0.0
	add_child(fuse_box)

	var cage_light := AssetFactory.spawn_f2f("props/ph_caged_hanging_light.glb", 1.0)
	cage_light.position = Vector3(0.0, 2.58, -0.45)
	add_child(cage_light)

	ceiling_fan_node = AssetFactory.spawn_f2f("props/ph_ceiling_fan.glb", 1.0)
	ceiling_fan_node.position = Vector3(0.0, 2.95, 0.85)
	add_child(ceiling_fan_node)

	var sw_front := AssetFactory.spawn_f2f("props/f2f_light_switch.glb", 1.15)
	sw_front.position = Vector3(-0.78, 1.32, -2.89)
	sw_front.rotation_degrees.y = 180.0
	add_child(sw_front)

	var cal_mi := MeshInstance3D.new()
	var cal_q := QuadMesh.new()
	cal_q.size = Vector2(0.42, 0.56)
	cal_mi.mesh = cal_q
	cal_mi.position = Vector3(1.92, 1.56, -2.88)
	cal_mi.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/indo_calendar_2026.png", Vector3.ONE, 0.78)
	add_child(cal_mi)

	# Cozy Living Corner: Poly Haven Sofa + Coffee Table + Classic Laptop + Cardboard Box!
	var sofa := AssetFactory.spawn_f2f("props/ph_sofa_01.glb", 0.92)
	sofa.position = Vector3(-0.08, 0.0, 2.34)
	sofa.rotation_degrees.y = 180.0
	add_child(sofa)
	AssetFactory.add_mesh_bounds_collider(self, sofa, 0.08)

	var cbox := AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 1.0)
	cbox.position = Vector3(-2.78, 0.0, -1.78)
	cbox.rotation_degrees.y = 18.0
	add_child(cbox)
	AssetFactory.add_mesh_bounds_collider(self, cbox, 0.04)

	# 100% COHESIVE POLY HAVEN KITCHENETTE (PBR wood-textured counter, ZERO broken white microwave, ZERO flat dark cube!)
	var k_cnt_mat := AssetFactory.make_pbr_material("counter_front", Vector3(2.0, 1.0, 1.0), 0.58, 0.05)
	AssetFactory.make_box_collider(self, Vector3(0.75, 0.84, 2.25), Vector3(2.85, 0.42, 0.90), k_cnt_mat)

	var micro := AssetFactory.spawn_f2f("props/ph_vintage_microwave.glb", 1.0)
	micro.position = Vector3(2.84, 0.84, 1.55)
	micro.rotation_degrees.y = -90.0
	add_child(micro)

	var stove := AssetFactory.spawn_f2f("props/ph_electric_stove.glb", 1.0)
	stove.position = Vector3(2.82, 0.0, 2.45)
	stove.rotation_degrees.y = -90.0
	add_child(stove)
	AssetFactory.add_mesh_bounds_collider(self, stove, 0.05)

	var board := AssetFactory.spawn_f2f("interior/retro_board.glb", 0.92)
	board.position = Vector3(2.76, 0.845, 0.15)
	add_child(board)

	var plate := AssetFactory.spawn_f2f("interior/retro_plate.glb", 0.95)
	plate.position = Vector3(2.78, 0.845, -0.10)
	add_child(plate)

	coffee_mug_node = AssetFactory.spawn_f2f("props/f2f_coffee_mug.glb", 1.15)
	coffee_mug_node.position = Vector3(2.75, 0.845, 0.72)
	add_child(coffee_mug_node)

	kettle_node = AssetFactory.spawn_f2f("props/ph_vintage_electric_kettle.glb", 1.0)
	kettle_node.position = Vector3(2.86, 0.845, 0.48)
	kettle_node.rotation_degrees.y = -72.0
	add_child(kettle_node)

	var cleaner := AssetFactory.spawn_f2f("props/ph_all_purpose_cleaner.glb", 1.0)
	cleaner.position = Vector3(2.88, 0.845, 1.05)
	add_child(cleaner)

	# Utility Corner (clean spacing with ZERO overlap with sofa or South wall!)
	var gallon := AssetFactory.spawn_f2f("props/ph_plastic_bottle_gallon.glb", 1.05)
	gallon.position = Vector3(2.14, 0.0, 2.48)
	add_child(gallon)
	AssetFactory.add_mesh_bounds_collider(self, gallon, 0.04)
	var kitchen_bin := AssetFactory.spawn_f2f("props/ph_metal_trash_can.glb", 0.82)
	kitchen_bin.position = Vector3(1.52, 0.0, 2.48)
	add_child(kitchen_bin)
	AssetFactory.add_mesh_bounds_collider(self, kitchen_bin, 0.04)
	var broom := AssetFactory.spawn_f2f("props/ph_wooden_broom.glb", 1.0)
	broom.position = Vector3(2.96, 0.0, -0.52)
	broom.rotation_degrees = Vector3(4.0, -90.0, 0.0)
	add_child(broom)

	# Entry Wooden Table (cleanly inside Z=-2.85 front wall, zero overlap with dining chair!)
	var entry_tbl := AssetFactory.spawn_f2f("interior/retro_table.glb", 1.0)
	entry_tbl.position = Vector3(-1.65, 0.0, -2.06)
	add_child(entry_tbl)
	AssetFactory.add_mesh_bounds_collider(self, entry_tbl, 0.04)

	house_key_node = AssetFactory.spawn_psx_detail("prop_key.glb", 1.8)
	house_key_node.position = Vector3(-1.42, 0.785, -2.00)
	house_key_node.rotation_degrees.y = 32.0
	add_child(house_key_node)

	var cigs := AssetFactory.spawn_f2f("props/ph_cigarette_pack.glb", 1.15)
	cigs.position = Vector3(-1.72, 0.785, -1.90)
	cigs.rotation_degrees.y = 22.0
	add_child(cigs)

	var laptop := AssetFactory.spawn_f2f("props/ph_classic_laptop.glb", 1.0)
	laptop.position = Vector3(-1.92, 0.78, -2.12)
	laptop.rotation_degrees.y = 18.0
	add_child(laptop)

	var lamp := AssetFactory.spawn_f2f("interior/od_banker_lamp.glb", 1.0)
	lamp.position = Vector3(-1.22, 0.78, -2.20)
	lamp.rotation_degrees.y = -25.0
	add_child(lamp)

	var chair := AssetFactory.spawn_f2f("props/ph_dining_chair.glb", 1.0)
	chair.position = Vector3(-1.65, 0.0, -0.96)
	chair.rotation_degrees.y = 172.0
	add_child(chair)
	AssetFactory.add_mesh_bounds_collider(self, chair, 0.06)

	var bin := AssetFactory.spawn_f2f("interior/od_wastebasket.glb", 1.0)
	bin.position = Vector3(-2.55, 0.0, -2.55)
	add_child(bin)
	AssetFactory.add_mesh_bounds_collider(self, bin, 0.03)

	var shelf := AssetFactory.spawn_f2f("props/ph_wooden_bookshelf_worn.glb", 1.0)
	shelf.position = Vector3(2.92, 0.0, -1.52)
	shelf.rotation_degrees.y = -90.0
	add_child(shelf)
	AssetFactory.add_mesh_bounds_collider(self, shelf, 0.05)

	# Warm indoor lighting + cozy terrace porch light
	room_light = OmniLight3D.new()
	room_light.position = Vector3(0.0, 2.75, 0.0)
	room_light.light_color = Color(1.0, 0.92, 0.78)
	room_light.light_energy = 1.30
	room_light.omni_range = 8.8
	add_child(room_light)

	porch_light = OmniLight3D.new()
	porch_light.position = Vector3(0.0, 2.75, -4.1)
	porch_light.light_color = Color(1.0, 0.85, 0.62)
	porch_light.light_energy = 0.85
	porch_light.omni_range = 7.5
	add_child(porch_light)


func _build_neighborhood() -> void:
	var asphalt := AssetFactory.make_pbr_material("wet_asphalt", Vector3(14.0, 14.0, 1.0), 0.80, 0.03)
	var brick_mat := AssetFactory.make_f2f_material("brick_red.png", Vector3(6.0, 1.2, 1.0), 0.90)
	var yard_mat := AssetFactory.make_f2f_material("concrete.png", Vector3(5.0, 5.0, 1.0), 0.88)
	yard_mat.albedo_color = Color(0.56, 0.54, 0.50)

	# Wide solid ground extending 360° far past every fence & house (ZERO void drop-offs!)
	AssetFactory.make_box_collider(self, Vector3(130.0, 0.2, 130.0), Vector3(0, -0.14, -10.0), asphalt, true, false)
	# Paved courtyard inside our fenced lot (X=-8.8..8.8, Z=-10.4..7.2)
	AssetFactory.make_box_collider(self, Vector3(17.6, 0.04, 17.6), Vector3(0.0, -0.04, -1.6), yard_mat, false, false)

	# 360-DEGREE ENCLOSED BRICK PERIMETER WALL (Front + Both Sides + FULL BACKYARD at Z=+7.2!)
	AssetFactory.make_box_collider(self, Vector3(6.0, 1.75, 0.24), Vector3(-5.9, 0.875, -10.4), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(6.0, 1.75, 0.24), Vector3(5.9, 0.875, -10.4), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(0.24, 1.95, 17.8), Vector3(-8.8, 0.975, -1.6), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(0.24, 1.95, 17.8), Vector3(8.8, 0.975, -1.6), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(17.8, 2.15, 0.24), Vector3(0.0, 1.075, 7.2), brick_mat)
	# Solid gate boundary across front driveway opening so player stays safely in playable yard
	AssetFactory.make_box_collider(self, Vector3(6.2, 3.0, 0.30), Vector3(0.0, 1.5, -10.6), null, true, false)

	# Chainlink fence extensions & concrete barriers along side/rear yard corners for gritty realism!
	for fz in [-6.0, 1.5, 5.8]:
		var cf_l := AssetFactory.spawn_f2f("city/ph_chainlink_fence.glb", 0.95)
		cf_l.position = Vector3(-8.65, 0.0, fz)
		cf_l.rotation_degrees.y = 90.0
		add_child(cf_l)
		var cf_r := AssetFactory.spawn_f2f("city/ph_chainlink_fence.glb", 0.95)
		cf_r.position = Vector3(8.65, 0.0, fz)
		cf_r.rotation_degrees.y = 90.0
		add_child(cf_r)

	# Backyard lived-in details (so walking behind the house feels like a REAL Indonesian backyard, NOT void!)
	var back_trash := AssetFactory.spawn_f2f("props/ph_metal_trash_can.glb", 1.0)
	back_trash.position = Vector3(-4.8, 0.0, 4.6)
	add_child(back_trash)
	AssetFactory.add_mesh_bounds_collider(self, back_trash, 0.04)
	var back_crate := AssetFactory.spawn_f2f("props/ph_plastic_crate.glb", 1.1)
	back_crate.position = Vector3(4.5, 0.0, 4.2)
	back_crate.rotation_degrees.y = 22.0
	add_child(back_crate)
	AssetFactory.add_mesh_bounds_collider(self, back_crate, 0.04)
	var back_bags := AssetFactory.spawn_f2f("props/ph_compost_bags.glb", 1.0)
	back_bags.position = Vector3(-5.6, 0.0, 5.4)
	add_child(back_bags)
	AssetFactory.add_mesh_bounds_collider(self, back_bags, 0.04)

	# Photorealistic Poly Haven Shrubs & Trees strictly along OUTER perimeter (NEVER poking through house walls!)
	for sh_pos in [
		Vector3(-7.4, 0.0, -9.2), Vector3(7.4, 0.0, -9.2),
		Vector3(-7.4, 0.0, 6.0), Vector3(0.0, 0.0, 6.2), Vector3(7.2, 0.0, 6.0),
	]:
		var sh := AssetFactory.spawn_f2f("city/ph_shrub_01.glb" if int(absf(sh_pos.x)) % 2 == 0 else "city/ph_shrub_02.glb", 0.72)
		sh.position = sh_pos
		sh.rotation_degrees.y = sh_pos.x * 37.0 + sh_pos.z * 19.0
		add_child(sh)
	for tr_pos in [
		Vector3(-7.4, 0.0, 5.4), Vector3(7.2, 0.0, 5.2),
		Vector3(-12.5, 0.0, 12.5), Vector3(12.5, 0.0, 12.5),
		Vector3(-14.0, 0.0, -12.5), Vector3(14.0, 0.0, -12.5),
	]:
		var tr := AssetFactory.spawn_ep3("custom/ep3_broadleaf_tree.glb", 0.72)
		tr.position = tr_pos
		tr.rotation_degrees.y = tr_pos.x * 23.0
		add_child(tr)

	# Raised Concrete Sidewalks + Modular Asphalt Street
	for rx in [-28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0]:
		var sw1 := AssetFactory.spawn_f2f("city/city_sidewalk.glb", 1.0)
		sw1.position = Vector3(rx, 0.05, -12.0)
		add_child(sw1)
		var sw2 := AssetFactory.spawn_f2f("city/city_sidewalk.glb", 1.0)
		sw2.position = Vector3(rx, 0.05, -21.2)
		add_child(sw2)
	for rx in [-30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0]:
		var road := AssetFactory.spawn_psx_world("road_straight.glb", 1.0)
		road.position = Vector3(rx, -0.025, -16.6)
		road.rotation_degrees.y = 90.0
		add_child(road)

	# Utility Poles + Transformers + Real Overhead Power Cables + Poly Haven Street Lamp & Utility Box!
	var pole_xs := [-24.0, -10.0, 4.0, 18.0]
	for px in pole_xs:
		var pole := AssetFactory.spawn_f2f("city/pole_concrete.glb", 0.92)
		pole.position = Vector3(px, 0.0, -11.6)
		add_child(pole)
		if px == -10.0 or px == 18.0:
			var tf := AssetFactory.spawn_f2f("city/pole_transformer.glb", 0.9)
			tf.position = Vector3(px, 6.2, -11.1)
			add_child(tf)
	for i in range(pole_xs.size() - 1):
		for wy in [8.2, 8.75]:
			AssetFactory.add_power_wire(self, Vector3(pole_xs[i], wy, -11.6), Vector3(pole_xs[i + 1], wy, -11.6), 0.52)

	var slamp := AssetFactory.spawn_f2f("city/ph_street_lamp_01.glb", 1.0)
	slamp.position = Vector3(-4.2, 0.0, -11.6)
	slamp.rotation_degrees.y = 180.0
	add_child(slamp)
	var ubox := AssetFactory.spawn_f2f("city/ph_utility_box_01.glb", 1.0)
	ubox.position = Vector3(5.4, 0.0, -11.4)
	add_child(ubox)

	# Protagonist's parked Vespa Scooter in front yard WITH solid collider!
	scooter_node = AssetFactory.spawn_f2f("vehicles/vespa_scooter.glb", 1.0)
	scooter_node.position = Vector3(1.65, 0.0, -6.4)
	scooter_node.rotation_degrees.y = -58.0
	add_child(scooter_node)
	AssetFactory.add_mesh_bounds_collider(self, scooter_node, 0.08)

	# DENSE 360-DEGREE NEIGHBORING HOUSES & URBAN APARTMENT FACADES (ALL WITH SOLID COLLIDERS!)
	for hcfg in [
		# Front across the street
		[Vector3(-21.0, 0.0, -28.0), 0.0],
		[Vector3(-11.0, 0.0, -28.2), 180.0],
		[Vector3(-1.0, 0.0, -28.0), 0.0],
		[Vector3(9.5, 0.0, -28.2), 180.0],
		[Vector3(19.5, 0.0, -28.0), 0.0],
		# Left & Right neighbors
		[Vector3(-15.5, 0.0, -2.5), 90.0],
		[Vector3(15.5, 0.0, -2.0), -90.0],
		[Vector3(-15.5, 0.0, 8.5), 90.0],
		[Vector3(15.5, 0.0, 8.5), -90.0],
		# BEHIND THE BACKYARD (completely seals the rear horizon — ZERO void!)
		[Vector3(-10.0, 0.0, 15.5), 180.0],
		[Vector3(0.0, 0.0, 15.8), 0.0],
		[Vector3(10.0, 0.0, 15.5), 180.0],
	]:
		var house := AssetFactory.spawn_f2f("city/city_siding_house.glb", 1.0)
		house.position = hcfg[0]
		house.rotation_degrees.y = float(hcfg[1])
		add_child(house)
		AssetFactory.add_mesh_bounds_collider(self, house, 0.15, 6.0)

	# Solid Whole Neighboring Houses sealing the rear skyline (ZERO floating modular window kits!)
	for rear_h in [
		[Vector3(-19.5, 0.0, 15.8), 180.0],
		[Vector3(19.5, 0.0, 15.8), 0.0],
		[Vector3(-14.5, 0.0, 26.5), 0.0],
		[Vector3(0.0, 0.0, 26.8), 180.0],
		[Vector3(14.5, 0.0, 26.5), 0.0],
	]:
		var rh := AssetFactory.spawn_f2f("city/city_siding_house.glb", 1.0)
		rh.position = rear_h[0]
		rh.rotation_degrees.y = float(rear_h[1])
		add_child(rh)
		AssetFactory.add_mesh_bounds_collider(self, rh, 0.15, 6.0)

	var ncar := AssetFactory.spawn_f2f("vehicles/ggbot_sedan_blue.glb", 1.0)
	ncar.position = Vector3(-7.2, 0.0, -19.2)
	ncar.rotation_degrees.y = 3.0
	add_child(ncar)
	AssetFactory.add_mesh_bounds_collider(self, ncar, 0.10)

	# Dense 360° Background Treeline closing EVERY distant horizon gap!
	for tx in [-28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0]:
		var tree := AssetFactory.spawn_psx_prop("tree_pine.glb", 0.52, "A_LOD2")
		tree.position = Vector3(tx, 0.0, -38.0)
		tree.rotation_degrees.y = tx * 11.0
		add_child(tree)
		var tree_b := AssetFactory.spawn_psx_prop("tree_pine.glb", 0.50, "A_LOD2")
		tree_b.position = Vector3(tx, 0.0, 29.0)
		tree_b.rotation_degrees.y = tx * 17.0
		add_child(tree_b)


func set_front_door_open(open: bool) -> void:
	front_door_open = open
	_front_door_deg = -84.0 if open else 0.0


func update_environment(delta: float) -> void:
	front_door_pivot.rotation_degrees.y = lerpf(front_door_pivot.rotation_degrees.y, _front_door_deg, minf(1.0, delta * 6.0))
	if ceiling_fan_node != null:
		ceiling_fan_node.rotation.y += delta * 2.2
