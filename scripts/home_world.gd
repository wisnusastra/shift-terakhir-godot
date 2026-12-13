class_name HomeWorld
extends Node3D

# Protagonist's Indonesian rented house (Rumah Kontrakan) — Late Afternoon 16:30 WIB!
# Grounded Fears-to-Fathom daily life opener before riding scooter to Jaya Mart shift.
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var room_light: OmniLight3D
var front_door_pivot: Node3D
var _front_door_deg := 0.0

var alarm_node: Node3D
var coffee_mug_node: Node3D
var house_key_node: Node3D
var scooter_node: Node3D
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
	env.background_energy_multiplier = 0.85
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.62, 0.50)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.68, 0.56, 0.46)
	env.fog_density = 0.010
	env.fog_sky_affect = 0.25
	world_env.environment = env
	add_child(world_env)

	# Warm Indonesian golden-hour late afternoon sun (16:30 WIB)
	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-22.0, 38.0, 0.0)
	sun_light.light_color = Color(1.0, 0.80, 0.56)
	sun_light.light_energy = 1.35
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

	# Interior Furniture: Bed, Nightstand + Alarm, Kitchen Table + Microwave + Coffee Mug, Entry Desk + Brass Key
	var mattress_mat := AssetFactory.make_psx_texture_material(AssetFactory.PSX_TEX_DIR + "Mattress.jpg", Vector3.ONE, 0.90)
	AssetFactory.make_box_collider(self, Vector3(1.25, 0.44, 2.05), Vector3(-2.55, 0.44, 1.65), mattress_mat)
	AssetFactory.make_box_collider(self, Vector3(0.7, 0.14, 0.36), Vector3(-2.55, 0.72, 2.42), AssetFactory.make_solid_material(Color(0.85, 0.84, 0.80), 0.9), false)
	AssetFactory.add_contact_shadow(self, 1.5, 2.3, Vector3(-2.55, 0.0, 1.65))

	# Nightstand + Alarm Clock beside bed
	AssetFactory.make_box_collider(self, Vector3(0.55, 0.62, 0.55), Vector3(-1.55, 0.31, 2.35), wood_dark)
	alarm_node = AssetFactory.make_box_collider(self, Vector3(0.18, 0.10, 0.12), Vector3(-1.55, 0.67, 2.35), AssetFactory.make_solid_material(Color(0.14, 0.15, 0.17), 0.45), false)
	var clk_face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.06)
	clk_face.mesh = qm
	clk_face.position = Vector3(0, 0.01, -0.062)
	clk_face.rotation_degrees.y = 180.0
	clk_face.material_override = AssetFactory.make_solid_material(Color(0.95, 0.25, 0.20), 0.2, 0.0, 1.8)
	alarm_node.add_child(clk_face)

	# Kitchen counter on right side + PSX Microwave + Coffee Mug!
	AssetFactory.make_box_collider(self, Vector3(0.75, 0.84, 2.2), Vector3(2.85, 0.42, 1.25), wood_dark)
	AssetFactory.add_contact_shadow(self, 1.0, 2.4, Vector3(2.85, 0.0, 1.25))
	var micro := AssetFactory.spawn_psx_world("psx_microwave.glb", 1.0)
	micro.position = Vector3(2.82, 0.84, 1.85)
	micro.rotation_degrees.y = -90.0
	add_child(micro)

	coffee_mug_node = AssetFactory.spawn_psx_detail("prop_coffee_mug.glb", 1.2)
	coffee_mug_node.position = Vector3(2.75, 0.84, 0.72)
	add_child(coffee_mug_node)

	# Entry side table with Detailed Brass Scooter Key (prop_key.glb)!
	AssetFactory.make_box_collider(self, Vector3(1.1, 0.78, 0.55), Vector3(-1.65, 0.39, -2.55), wood_dark)
	house_key_node = AssetFactory.spawn_psx_detail("prop_key.glb", 1.8)
	house_key_node.position = Vector3(-1.55, 0.79, -2.52)
	house_key_node.rotation_degrees.y = 32.0
	add_child(house_key_node)

	# Bookshelf + Bathroom fixtures in corner
	var bcase := AssetFactory.make_psx_texture_material(AssetFactory.PSX_TEX_DIR + "Bookcase.jpg", Vector3.ONE, 0.82)
	AssetFactory.make_box_collider(self, Vector3(0.45, 1.55, 0.95), Vector3(3.05, 0.775, -1.25), bcase)
	var sink := AssetFactory.spawn_psx_world("psx_sink.glb", 0.95)
	sink.position = Vector3(1.35, 0.0, 2.55)
	add_child(sink)

	# Warm indoor ceiling lamp
	room_light = OmniLight3D.new()
	room_light.position = Vector3(0.0, 2.75, 0.0)
	room_light.light_color = Color(1.0, 0.93, 0.80)
	room_light.light_energy = 1.35
	room_light.omni_range = 8.5
	add_child(room_light)


func _build_neighborhood() -> void:
	var asphalt := AssetFactory.make_pbr_material("wet_asphalt", Vector3(10.0, 8.0, 1.0), 0.75, 0.04)
	# Yard + neighborhood street extending wide!
	AssetFactory.make_box_collider(self, Vector3(80.0, 0.2, 60.0), Vector3(0, -0.14, -22.0), asphalt, true, false)

	# Invisible yard boundary so player walks freely outside to their parked scooter
	AssetFactory.make_box_collider(self, Vector3(18.0, 4.0, 0.4), Vector3(0, 2.0, -11.5), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.4, 4.0, 12.0), Vector3(-8.5, 2.0, -6.5), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.4, 4.0, 12.0), Vector3(8.5, 2.0, -6.5), null, true, false)

	# Modular PSX Neighborhood Road in front of the house (Z = -14.5)
	for rx in [-30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0]:
		var road := AssetFactory.spawn_psx_world("road_straight.glb", 1.0)
		road.position = Vector3(rx, -0.02, -14.5)
		road.rotation_degrees.y = 90.0
		add_child(road)

	# Protagonist's parked PSX Scooter in front yard!
	scooter_node = AssetFactory.spawn_psx_world("psx_scooter.glb", 1.0)
	scooter_node.position = Vector3(1.65, 0.0, -6.4)
	scooter_node.rotation_degrees.y = -58.0
	AssetFactory.add_contact_shadow(scooter_node, 1.1, 1.8)
	add_child(scooter_node)

	# Neighboring PSX Houses across the street & beside our house (living real neighborhood!)
	for hcfg in [
		[Vector3(-12.5, 0.0, -26.0), 0.0],
		[Vector3(0.0, 0.0, -26.5), 180.0],
		[Vector3(13.0, 0.0, -25.8), 0.0],
		[Vector3(-13.5, 0.0, 0.5), 90.0],
		[Vector3(13.5, 0.0, 0.5), -90.0],
	]:
		var house := AssetFactory.spawn_psx_world("psx_house_a.glb", 1.0)
		house.position = hcfg[0]
		house.rotation_degrees.y = float(hcfg[1])
		add_child(house)

	# Parked neighbor PSX car across the road
	var ncar := AssetFactory.spawn_psx_world("psx_car_civilian.glb", 1.0)
	ncar.position = Vector3(-7.5, 0.0, -18.8)
	ncar.rotation_degrees.y = 4.0
	add_child(ncar)

	# Neighborhood PSX pine trees, bushes, and distant utility tower
	for tcfg in [
		[Vector3(-16.0, 0.0, -10.5), 0.42, 20.0],
		[Vector3(15.0, 0.0, -10.0), 0.45, -75.0],
		[Vector3(-22.0, 0.0, -22.0), 0.52, 130.0],
		[Vector3(23.0, 0.0, -24.0), 0.48, 45.0],
	]:
		var tree := AssetFactory.spawn_psx_prop("tree_pine.glb", float(tcfg[1]), "A_LOD2")
		tree.position = tcfg[0]
		tree.rotation_degrees.y = float(tcfg[2])
		add_child(tree)

	var tower := AssetFactory.spawn_psx_world("utility_tower.glb", 0.65)
	tower.position = Vector3(-18.0, 0.0, -48.0)
	add_child(tower)


func set_front_door_open(open: bool) -> void:
	front_door_open = open
	_front_door_deg = -84.0 if open else 0.0


func update_environment(delta: float) -> void:
	front_door_pivot.rotation_degrees.y = lerpf(front_door_pivot.rotation_degrees.y, _front_door_deg, minf(1.0, delta * 6.0))
