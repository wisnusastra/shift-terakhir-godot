class_name HomeWorld
extends Node3D

# Protagonist's Indonesian rented house (Rumah Kontrakan) — Late Afternoon 16:30 WIB!
# Dense, lived-in Fears-to-Fathom domestic space opening onto a tightly enclosed neighborhood.
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var room_light: OmniLight3D
var front_door_pivot: Node3D
var _front_door_deg := 0.0

var alarm_node: Node3D
var coffee_mug_node: Node3D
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
	env.sky = AssetFactory.make_psx_day_sky(0.82)
	env.background_energy_multiplier = 0.80
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.58, 0.48)
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.66, 0.56, 0.48)
	env.fog_density = 0.009
	env.fog_sky_affect = 0.25
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-24.0, 36.0, 0.0)
	sun_light.light_color = Color(1.0, 0.82, 0.58)
	sun_light.light_energy = 1.25
	sun_light.shadow_enabled = true
	add_child(sun_light)


func _build_house() -> void:
	var wood_floor := AssetFactory.make_pbr_material("kost_floor_wood", Vector3(4.5, 4.5, 1.0), 0.52)
	var wall_mat := AssetFactory.make_pbr_material("kost_wall", Vector3(3.0, 1.0, 1.0), 0.90)
	var ceil_mat := AssetFactory.make_pbr_material("ceiling_grid", Vector3(3.5, 3.5, 1.0), 0.95)
	var door_mat := AssetFactory.make_pbr_material("kost_wood_door", Vector3.ONE, 0.62)
	var wood_dark := AssetFactory.make_solid_material(Color(0.24, 0.16, 0.11), 0.68)

	# House interior: X in [-3.4..3.4], Z in [-3.0..3.0]
	AssetFactory.make_box_collider(self, Vector3(7.0, 0.2, 6.2), Vector3(0, -0.1, 0), wood_floor, true, false)
	AssetFactory.make_box_collider(self, Vector3(7.2, 0.2, 6.4), Vector3(0, 3.05, 0), ceil_mat, true, false)

	# Walls (Front door at Z = -3.0, X in [-0.55..0.55])
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 6.2), Vector3(-3.4, 1.5, 0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 6.2), Vector3(3.4, 1.5, 0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(7.0, 3.0, 0.18), Vector3(0, 1.5, 3.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(2.9, 3.0, 0.18), Vector3(-2.0, 1.5, -3.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(2.9, 3.0, 0.18), Vector3(2.0, 1.5, -3.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(1.2, 0.85, 0.18), Vector3(0.0, 2.6, -3.0), wall_mat)

	# Architectural Baseboards, Crown Molding & Thick Doorframe (zero bare boxes!)
	AssetFactory.add_room_trim(self, -3.4, 3.4, -3.0, 3.0, 2.98)
	AssetFactory.add_door_frame(self, Vector3(0.0, 0.0, -3.0), 1.12, 2.18, false)

	# Smooth front door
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
	var dcol := CollisionShape3D.new()
	var dcs := BoxShape3D.new()
	dcs.size = dbm.size
	dcol.shape = dcs
	body.add_child(dcol)
	front_door_pivot.add_child(body)

	# Lived-In Floor Rug, Entrance Mat & Wall Clock!
	var carpet := AssetFactory.spawn_f2f("interior/od_carpet.glb", 1.15)
	carpet.position = Vector3(-0.1, 0.095, 0.1)
	add_child(carpet)

	var mat_door := AssetFactory.spawn_f2f("interior/retro_mat.glb", 1.0)
	mat_door.position = Vector3(0.0, 0.005, -2.52)
	add_child(mat_door)

	var wall_clock := AssetFactory.spawn_f2f("interior/retro_clock.glb", 1.0)
	wall_clock.position = Vector3(1.65, 2.08, -2.92)
	wall_clock.rotation_degrees.y = -90.0
	add_child(wall_clock)

	# Real Sculpted Poly Haven CC0 Vintage Day Bed + Nightstand + Real Alarm Clock!
	var ph_bed := AssetFactory.spawn_f2f("props/ph_vintage_day_bed.glb", 1.0)
	ph_bed.position = Vector3(-2.50, 0.0, 1.65)
	ph_bed.rotation_degrees.y = 90.0
	add_child(ph_bed)
	AssetFactory.make_box_collider(self, Vector3(1.25, 0.72, 2.05), Vector3(-2.50, 0.36, 1.65), null, true, false)
	AssetFactory.add_contact_shadow(self, 1.5, 2.3, Vector3(-2.50, 0.0, 1.65))

	AssetFactory.make_box_collider(self, Vector3(0.55, 0.62, 0.55), Vector3(-1.45, 0.31, 2.35), wood_dark)
	alarm_node = AssetFactory.spawn_f2f("props/ph_alarm_clock_01.glb", 1.15)
	alarm_node.position = Vector3(-1.45, 0.62, 2.35)
	alarm_node.rotation_degrees.y = 165.0
	add_child(alarm_node)

	# Real Poly Haven Weathered Wooden Drawer + Photorealistic CRT TV + Kettle + Fuse Box + Cage Ceiling Light!
	var drawer := AssetFactory.spawn_f2f("props/ph_vintage_wooden_drawer_01.glb", 0.85)
	drawer.position = Vector3(-2.98, 0.0, -0.65)
	drawer.rotation_degrees.y = 90.0
	add_child(drawer)
	AssetFactory.make_box_collider(self, Vector3(0.60, 0.98, 1.15), Vector3(-2.98, 0.49, -0.65), null, true, false)
	var tv := AssetFactory.spawn_f2f("props/ph_television_02.glb", 0.95)
	tv.position = Vector3(-2.95, 0.98, -0.65)
	tv.rotation_degrees.y = 90.0
	add_child(tv)

	var fuse_box := AssetFactory.spawn_f2f("props/ph_power_box_01.glb", 0.95)
	fuse_box.position = Vector3(1.10, 1.48, -2.86)
	fuse_box.rotation_degrees.y = 90.0
	add_child(fuse_box)

	var cage_light := AssetFactory.spawn_f2f("props/ph_caged_hanging_light.glb", 1.0)
	cage_light.position = Vector3(0.0, 2.58, 0.0)
	add_child(cage_light)

	# Rotating Poly Haven Ceiling Fan + Wall Light Switch + Indonesian 2026 Calendar + Daily Clutter!
	ceiling_fan_node = AssetFactory.spawn_f2f("props/ph_ceiling_fan.glb", 1.0)
	ceiling_fan_node.position = Vector3(0.0, 2.95, 0.65)
	add_child(ceiling_fan_node)

	var sw_front := AssetFactory.spawn_f2f("props/f2f_light_switch.glb", 1.15)
	sw_front.position = Vector3(-0.78, 1.32, -2.90)
	sw_front.rotation_degrees.y = 180.0
	add_child(sw_front)

	var cal_mi := MeshInstance3D.new()
	var cal_q := QuadMesh.new()
	cal_q.size = Vector2(0.42, 0.56)
	cal_mi.mesh = cal_q
	cal_mi.position = Vector3(1.92, 1.62, -2.89)
	cal_mi.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/indo_calendar_2026.png", Vector3.ONE, 0.78)
	add_child(cal_mi)

	var gallon := AssetFactory.spawn_f2f("props/ph_plastic_bottle_gallon.glb", 1.05)
	gallon.position = Vector3(2.15, 0.0, 2.48)
	add_child(gallon)

	var cleaner := AssetFactory.spawn_f2f("props/ph_all_purpose_cleaner.glb", 1.05)
	cleaner.position = Vector3(2.85, 0.84, 2.30)
	add_child(cleaner)

	var cbox := AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 1.0)
	cbox.position = Vector3(-2.78, 0.0, -1.78)
	cbox.rotation_degrees.y = 18.0
	add_child(cbox)

	# Kitchen counter on right side: Microwave, Gas Burner, Cutting Board, Plate & Coffee Mug!
	AssetFactory.make_box_collider(self, Vector3(0.75, 0.84, 2.6), Vector3(2.85, 0.42, 1.15), wood_dark)
	AssetFactory.add_contact_shadow(self, 1.0, 2.8, Vector3(2.85, 0.0, 1.15))

	var micro := AssetFactory.spawn_psx_world("psx_microwave.glb", 1.0)
	micro.position = Vector3(2.82, 0.84, 2.05)
	micro.rotation_degrees.y = -90.0
	add_child(micro)

	var burner := AssetFactory.spawn_f2f("interior/retro_burner.glb", 1.1)
	burner.position = Vector3(2.82, 0.84, 1.32)
	burner.rotation_degrees.y = -90.0
	add_child(burner)

	var board := AssetFactory.spawn_f2f("interior/retro_board.glb", 1.0)
	board.position = Vector3(2.76, 0.84, 0.30)
	add_child(board)

	var plate := AssetFactory.spawn_f2f("interior/retro_plate.glb", 1.0)
	plate.position = Vector3(2.78, 0.84, -0.05)
	add_child(plate)

	coffee_mug_node = AssetFactory.spawn_psx_detail("prop_coffee_mug.glb", 1.2)
	coffee_mug_node.position = Vector3(2.75, 0.84, 0.72)
	add_child(coffee_mug_node)

	var kettle := AssetFactory.spawn_f2f("props/ph_vintage_electric_kettle.glb", 1.0)
	kettle.position = Vector3(2.84, 0.84, 0.48)
	kettle.rotation_degrees.y = -72.0
	add_child(kettle)

	var cigs := AssetFactory.spawn_f2f("props/ph_cigarette_pack.glb", 1.15)
	cigs.position = Vector3(-1.82, 0.785, -2.30)
	cigs.rotation_degrees.y = 22.0
	add_child(cigs)

	# Entry Wooden Table (retro_table) + Brass Scooter Key + Banker Lamp + Books + Chair + Wastebasket!
	var entry_tbl := AssetFactory.spawn_f2f("interior/retro_table.glb", 1.0)
	entry_tbl.position = Vector3(-1.65, 0.0, -2.42)
	add_child(entry_tbl)
	AssetFactory.make_box_collider(self, Vector3(1.1, 0.78, 0.65), Vector3(-1.65, 0.39, -2.42), null, true, false)

	house_key_node = AssetFactory.spawn_psx_detail("prop_key.glb", 1.8)
	house_key_node.position = Vector3(-1.55, 0.785, -2.42)
	house_key_node.rotation_degrees.y = 32.0
	add_child(house_key_node)

	var lamp := AssetFactory.spawn_f2f("interior/od_banker_lamp.glb", 1.0)
	lamp.position = Vector3(-2.02, 0.78, -2.45)
	lamp.rotation_degrees.y = 25.0
	add_child(lamp)

	var books := AssetFactory.spawn_f2f("interior/od_books.glb", 1.0)
	books.position = Vector3(-1.25, 0.78, -2.52)
	books.rotation_degrees.y = -18.0
	add_child(books)

	var chair := AssetFactory.spawn_f2f("interior/od_chair.glb", 1.0)
	chair.position = Vector3(-1.62, 0.0, -1.78)
	chair.rotation_degrees.y = 165.0
	add_child(chair)

	var bin := AssetFactory.spawn_f2f("interior/od_wastebasket.glb", 1.0)
	bin.position = Vector3(-2.55, 0.0, -2.55)
	add_child(bin)

	# Filled Wooden Bookshelf & Sink
	var shelf := AssetFactory.spawn_f2f("interior/od_bookshelf.glb", 1.0)
	shelf.position = Vector3(2.92, 0.0, -1.55)
	shelf.rotation_degrees.y = -90.0
	add_child(shelf)
	var sink := AssetFactory.spawn_psx_world("psx_sink.glb", 0.95)
	sink.position = Vector3(1.35, 0.0, 2.55)
	add_child(sink)

	# Warm indoor lighting
	room_light = OmniLight3D.new()
	room_light.position = Vector3(0.0, 2.75, 0.0)
	room_light.light_color = Color(1.0, 0.92, 0.78)
	room_light.light_energy = 1.25
	room_light.omni_range = 8.5
	add_child(room_light)


func _build_neighborhood() -> void:
	var asphalt := AssetFactory.make_pbr_material("wet_asphalt", Vector3(12.0, 10.0, 1.0), 0.78, 0.04)
	var brick_mat := AssetFactory.make_f2f_material("brick_red.png", Vector3(6.0, 1.2, 1.0), 0.90)
	AssetFactory.make_box_collider(self, Vector3(95.0, 0.2, 75.0), Vector3(0, -0.14, -26.0), asphalt, true, false)

	# Front yard brick perimeter wall (encloses the yard realistically with driveway gap!)
	AssetFactory.make_box_collider(self, Vector3(6.0, 1.45, 0.22), Vector3(-6.2, 0.72, -10.4), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(6.0, 1.45, 0.22), Vector3(6.2, 0.72, -10.4), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(0.22, 1.45, 11.0), Vector3(-9.2, 0.72, -5.0), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(0.22, 1.45, 11.0), Vector3(9.2, 0.72, -5.0), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(7.0, 3.5, 0.3), Vector3(0, 1.75, -10.8), null, true, false)

	# Raised Concrete Sidewalks + Modular Asphalt Street
	for rx in [-28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0]:
		var sw1 := AssetFactory.spawn_f2f("city/city_sidewalk.glb", 1.0)
		sw1.position = Vector3(rx, 0.06, -12.0)
		add_child(sw1)
		var sw2 := AssetFactory.spawn_f2f("city/city_sidewalk.glb", 1.0)
		sw2.position = Vector3(rx, 0.06, -21.2)
		add_child(sw2)
	for rx in [-30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0]:
		var road := AssetFactory.spawn_psx_world("road_straight.glb", 1.0)
		road.position = Vector3(rx, -0.02, -16.6)
		road.rotation_degrees.y = 90.0
		add_child(road)

	# Concrete Utility Poles + Transformers + Real Sagging Overhead Power Cables!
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

	var slamp := AssetFactory.spawn_f2f("city/city_streetlight.glb", 0.85)
	slamp.position = Vector3(-4.2, 0.0, -11.8)
	slamp.rotation_degrees.y = 180.0
	add_child(slamp)

	# Protagonist's parked PSX Scooter in front yard!
	scooter_node = AssetFactory.spawn_f2f("vehicles/vespa_scooter.glb", 1.0)
	scooter_node.position = Vector3(1.65, 0.0, -6.4)
	scooter_node.rotation_degrees.y = -58.0
	AssetFactory.add_contact_shadow(scooter_node, 1.1, 1.8)
	add_child(scooter_node)

	# DENSE Neighboring Suburban Houses (city_siding_house.glb) & GGBot Cars across the street!
	for hcfg in [
		[Vector3(-21.0, 0.0, -28.0), 0.0],
		[Vector3(-11.0, 0.0, -28.2), 180.0],
		[Vector3(-1.0, 0.0, -28.0), 0.0],
		[Vector3(9.5, 0.0, -28.2), 180.0],
		[Vector3(19.5, 0.0, -28.0), 0.0],
		[Vector3(-15.5, 0.0, -2.5), 90.0],
		[Vector3(15.5, 0.0, -2.0), -90.0],
	]:
		var house := AssetFactory.spawn_f2f("city/city_siding_house.glb", 1.0)
		house.position = hcfg[0]
		house.rotation_degrees.y = float(hcfg[1])
		add_child(house)

	var ncar := AssetFactory.spawn_f2f("vehicles/ggbot_sedan_blue.glb", 1.0)
	ncar.position = Vector3(-7.2, 0.0, -19.2)
	ncar.rotation_degrees.y = 3.0
	add_child(ncar)

	# Dense Background Treeline closing the entire horizon!
	for tx in [-28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0]:
		var tree := AssetFactory.spawn_psx_prop("tree_pine.glb", 0.50, "A_LOD2")
		tree.position = Vector3(tx, 0.0, -37.0)
		tree.rotation_degrees.y = tx * 11.0
		add_child(tree)


func set_front_door_open(open: bool) -> void:
	front_door_open = open
	_front_door_deg = -84.0 if open else 0.0


func update_environment(delta: float) -> void:
	front_door_pivot.rotation_degrees.y = lerpf(front_door_pivot.rotation_degrees.y, _front_door_deg, minf(1.0, delta * 6.0))
	if ceiling_fan_node != null:
		ceiling_fan_node.rotation.y += delta * 2.2
