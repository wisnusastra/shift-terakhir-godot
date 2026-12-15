class_name StoreWorld
extends Node3D

var world_env: WorldEnvironment
var _saved_env: Environment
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
	_build_architecture()
	_build_interior_props()
	_build_real_world_exterior()
	_build_lighting()
	_build_cctv_cameras()
	_setup_hiding_spots()


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = AssetFactory.make_psx_night_sky()
	env.background_energy_multiplier = 0.55
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.09, 0.12, 0.17)
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.52
	env.glow_strength = 0.82
	env.glow_bloom = 0.14
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.025, 0.036, 0.052)
	env.fog_density = 0.015
	env.fog_sky_affect = 0.30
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
		_saved_env.sky = AssetFactory.make_psx_day_sky(0.48)
		_saved_env.background_energy_multiplier = 0.48
		_saved_env.ambient_light_color = Color(0.38, 0.28, 0.23)
		_saved_env.ambient_light_energy = 0.45
		_saved_env.fog_light_color = Color(0.28, 0.20, 0.18)
		_saved_env.fog_density = 0.012
		moon_light.light_color = Color(1.0, 0.68, 0.42)
		moon_light.light_energy = 0.72
	else:
		_saved_env.sky = AssetFactory.make_psx_night_sky()
		_saved_env.ambient_light_color = Color(0.09, 0.12, 0.17)
		_saved_env.ambient_light_energy = 0.28
		moon_light.light_color = Color(0.62, 0.72, 0.88)
		set_weather(current_weather)


func _build_architecture() -> void:
	var floor_mat := AssetFactory.make_pbr_material("floor_tile", Vector3(7.0, 8.5, 1.0), 0.42, 0.08)
	var ceil_mat := AssetFactory.make_pbr_material("ceiling_grid", Vector3(5.0, 6.0, 1.0), 0.94, 0.02)
	var wall_mat := AssetFactory.make_pbr_material("wall_minimarket", Vector3(3.5, 1.0, 1.0), 0.88, 0.02)
	var back_mat := AssetFactory.make_pbr_material("backroom_wall", Vector3(2.5, 1.0, 1.0), 0.92, 0.02)
	var frame_mat := AssetFactory.make_solid_material(Color(0.14, 0.16, 0.18), 0.52, 0.45)

	glass_mat = ShaderMaterial.new()
	glass_mat.shader = load("res://shaders/rain_glass.gdshader")
	glass_mat.set_shader_parameter("rain_amount", 0.0)

	# Main floor & ceiling
	AssetFactory.make_box_collider(self, Vector3(10.4, 0.2, 12.4), Vector3(0, -0.1, 0), floor_mat, true, false)
	AssetFactory.make_box_collider(self, Vector3(10.4, 0.15, 12.4), Vector3(0, 3.18, 0), ceil_mat, true, false)

	# Walls
	AssetFactory.make_box_collider(self, Vector3(0.22, 3.2, 12.2), Vector3(-5.0, 1.6, 0.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(0.22, 3.2, 12.2), Vector3(5.0, 1.6, 0.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(7.3, 3.2, 0.22), Vector3(-1.45, 1.6, 6.0), back_mat)
	AssetFactory.make_box_collider(self, Vector3(1.7, 3.2, 0.22), Vector3(4.25, 1.6, 6.0), back_mat)
	AssetFactory.make_box_collider(self, Vector3(1.4, 0.9, 0.22), Vector3(2.8, 2.75, 6.0), back_mat)

	# Partition wall separating store & backroom at Z = +2.2
	AssetFactory.make_box_collider(self, Vector3(4.4, 3.2, 0.18), Vector3(-2.85, 1.6, 2.2), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(4.4, 3.2, 0.18), Vector3(2.85, 1.6, 2.2), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(1.5, 0.9, 0.18), Vector3(0.0, 2.75, 2.2), wall_mat)

	# Front glass storefront at Z = -6.0 + vertical mullions for realistic commercial glass!
	AssetFactory.make_box_collider(self, Vector3(4.25, 0.65, 0.16), Vector3(-2.875, 0.325, -6.0), frame_mat)
	AssetFactory.make_box_collider(self, Vector3(4.25, 0.65, 0.16), Vector3(2.875, 0.325, -6.0), frame_mat)
	AssetFactory.make_box_collider(self, Vector3(4.25, 2.15, 0.06), Vector3(-2.875, 1.72, -6.0), glass_mat, true, false)
	AssetFactory.make_box_collider(self, Vector3(4.25, 2.15, 0.06), Vector3(2.875, 1.72, -6.0), glass_mat, true, false)
	AssetFactory.make_box_collider(self, Vector3(10.2, 0.42, 0.22), Vector3(0.0, 2.98, -6.0), frame_mat)
	for mx in [-4.95, -2.85, -0.75, 0.75, 2.85, 4.95]:
		AssetFactory.make_box_collider(self, Vector3(0.10, 3.15, 0.16), Vector3(mx, 1.58, -6.0), frame_mat, false, false)

	# Architectural Trim & Thick Doorframes!
	AssetFactory.add_room_trim(self, -5.0, 5.0, -6.0, 2.2, 3.10, Color(0.14, 0.16, 0.18))
	AssetFactory.add_room_trim(self, -5.0, 5.0, 2.2, 6.0, 3.10, Color(0.16, 0.16, 0.17))
	AssetFactory.add_door_frame(self, Vector3(0.0, 0.0, 2.2), 1.38, 2.30, false, Color(0.16, 0.17, 0.19))
	AssetFactory.add_door_frame(self, Vector3(2.8, 0.0, 6.0), 1.22, 2.28, false, Color(0.14, 0.15, 0.17))

	# Smooth-pivoting Doors
	front_door_pivot = _make_door(Vector3(-0.72, 0.0, -6.0), 1.42, 2.35, glass_mat, frame_mat, true)
	front_lock_mesh = MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.18, 0.06, 0.08)
	front_lock_mesh.mesh = lb
	front_lock_mesh.material_override = AssetFactory.make_solid_material(Color(0.75, 0.78, 0.8), 0.35, 0.7)
	front_lock_mesh.position = Vector3(1.26, 0.42, 0.05)
	front_door_pivot.add_child(front_lock_mesh)

	var door_wood := AssetFactory.make_pbr_material("kost_wood_door", Vector3.ONE, 0.65, 0.05)
	backroom_door_pivot = _make_door(Vector3(-0.68, 0.0, 2.2), 1.32, 2.28, door_wood, frame_mat, false)
	var metal_door := AssetFactory.make_pbr_material("locker_metal", Vector3.ONE, 0.6, 0.35)
	rear_door_pivot = _make_door(Vector3(2.22, 0.0, 6.0), 1.16, 2.25, metal_door, frame_mat, false)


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
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.05, 0.28, 0.12)
	handle.mesh = hm
	handle.material_override = frame_mat
	handle.position = Vector3(width * 0.38, -0.1, 0.0)
	body.add_child(handle)
	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(width, height, 0.08)
	col.shape = cs
	body.add_child(col)
	pivot.add_child(body)
	return pivot


func _build_interior_props() -> void:
	var counter_mat := AssetFactory.make_pbr_material("counter_front", Vector3(2.0, 1.0, 1.0), 0.55, 0.08)
	var dark_metal := AssetFactory.make_solid_material(Color(0.16, 0.19, 0.21), 0.45, 0.55)
	var shelf_mat := AssetFactory.make_pbr_material("shelf_products", Vector3(2.2, 1.0, 1.0), 0.52, 0.06)
	var fridge_mat := AssetFactory.make_pbr_material("fridge_drinks", Vector3(2.0, 1.0, 1.0), 0.20, 0.12, Color(0.65, 0.85, 0.96), 0.18)
	var cardboard_mat := AssetFactory.make_pbr_material("cardboard_box", Vector3.ONE, 0.90)

	# Entrance Doormat & Wall Clock (cleanly raised above floor, zero Z-fighting!)
	var mat_in := AssetFactory.spawn_f2f("interior/f2f_real_doormat.glb", 1.25)
	mat_in.position = Vector3(0.0, 0.002, -5.28)
	add_child(mat_in)

	var clock := AssetFactory.spawn_f2f("props/ph_wall_clock.glb", 0.95)
	clock.position = Vector3(-4.88, 2.25, -2.1)
	clock.rotation_degrees.y = 90.0
	add_child(clock)

	# Cashier Counter + 100% COHESIVE POLY HAVEN CC0 CASH REGISTER, CRT CCTV MONITOR, MICROWAVE & REAL SIGVERSE RETAIL ITEMS!
	AssetFactory.make_box_collider(self, Vector3(0.75, 1.02, 2.9), Vector3(-2.55, 0.51, -2.4), counter_mat)
	AssetFactory.make_box_collider(self, Vector3(1.85, 1.02, 0.65), Vector3(-3.85, 0.51, -1.25), counter_mat)

	var cash_reg := AssetFactory.spawn_f2f("props/ph_cash_register.glb", 1.0)
	cash_reg.position = Vector3(-2.52, 1.02, -2.10)
	cash_reg.rotation_degrees.y = -90.0
	add_child(cash_reg)

	logbook_node = AssetFactory.spawn_psx_detail("prop_logbook.glb", 1.15)
	logbook_node.position = Vector3(-2.58, 1.025, -1.58)
	logbook_node.rotation_degrees.y = -18.0
	add_child(logbook_node)

	# REAL Poly Haven Vintage Microwave (replaces broken hollow white psx_microwave!)
	var counter_micro := AssetFactory.spawn_f2f("props/ph_vintage_microwave.glb", 1.0)
	counter_micro.position = Vector3(-3.92, 1.02, -1.25)
	counter_micro.rotation_degrees.y = 180.0
	add_child(counter_micro)

	# REAL Poly Haven CRT Monitor for 4-Channel CCTV (replaces broken black box with sticking-out green quad!)
	cctv_monitor_node = AssetFactory.spawn_f2f("props/ph_crt_monitor.glb", 0.95)
	cctv_monitor_node.position = Vector3(-2.54, 1.02, -3.22)
	cctv_monitor_node.rotation_degrees.y = -90.0
	add_child(cctv_monitor_node)

	# REAL Scanned SIGVerse Retail Products on Checkout Counter (opaque solid scans — ZERO plain boxes, ZERO transparent shards!)
	counter_item_1 = AssetFactory.spawn_f2f("props/sig_chips.glb", 1.0)
	counter_item_1.position = Vector3(-2.36, 1.02, -2.54)
	counter_item_1.rotation_degrees.y = -32.0
	counter_item_1.visible = false
	add_child(counter_item_1)

	counter_item_2 = AssetFactory.spawn_f2f("props/sig_noodle.glb", 1.15)
	counter_item_2.position = Vector3(-2.36, 1.02, -2.78)
	counter_item_2.rotation_degrees.y = 24.0
	counter_item_2.visible = false
	add_child(counter_item_2)

	# Subtle counter impulse-buy clutter (real snacks & tissue box on counter end!)
	var counter_can := AssetFactory.spawn_f2f("props/ph_food_can.glb", 1.0)
	counter_can.position = Vector3(-3.35, 1.02, -1.22)
	counter_can.rotation_degrees.y = 15.0
	add_child(counter_can)
	var counter_tissue := AssetFactory.spawn_f2f("props/sig_tissue.glb", 1.0)
	counter_tissue.position = Vector3(-2.52, 1.02, -3.62)
	add_child(counter_tissue)
	var counter_cleaner := AssetFactory.spawn_f2f("props/ph_bleach_bottle.glb", 0.92)
	counter_cleaner.position = Vector3(-3.55, 1.02, -1.35)
	add_child(counter_cleaner)

	var ext_prop := AssetFactory.spawn_psx_prop("fire_extinguisher.glb", 1.0)
	ext_prop.position = Vector3(1.12, 0.0, 1.92)
	ext_prop.rotation_degrees.y = -35.0
	add_child(ext_prop)

	var icebox_prop := AssetFactory.spawn_psx_prop("icebox.glb", 1.15)
	icebox_prop.position = Vector3(3.85, 0.0, 3.25)
	icebox_prop.rotation_degrees.y = -90.0
	add_child(icebox_prop)
	AssetFactory.add_mesh_bounds_collider(self, icebox_prop, 0.04)

	# Stocked Gondola Shelves & Beverage Chiller
	for sx in [0.65, 2.85]:
		AssetFactory.make_box_collider(self, Vector3(0.78, 1.72, 3.6), Vector3(sx, 0.86, -2.1), shelf_mat)
		AssetFactory.add_contact_shadow(self, 1.15, 3.9, Vector3(sx, 0.0, -2.1))
	AssetFactory.make_box_collider(self, Vector3(0.52, 1.78, 3.2), Vector3(4.62, 0.89, -3.4), shelf_mat)
	AssetFactory.add_contact_shadow(self, 0.85, 3.4, Vector3(4.62, 0.0, -3.4))

	fridge_node = AssetFactory.make_box_collider(self, Vector3(2.8, 2.25, 0.75), Vector3(3.15, 1.125, 1.68), fridge_mat)
	AssetFactory.add_contact_shadow(self, 3.1, 1.1, Vector3(3.15, 0.0, 1.68))

	# Promo poster & CCTV Warning Sign
	var poster := MeshInstance3D.new()
	var pm := QuadMesh.new()
	pm.size = Vector2(0.75, 1.1)
	poster.mesh = pm
	poster.material_override = AssetFactory.make_pbr_material("promo_poster", Vector3.ONE, 0.65)
	poster.position = Vector3(-4.86, 1.75, -4.4)
	poster.rotation_degrees.y = 90.0
	add_child(poster)

	var cctv_sign := MeshInstance3D.new()
	var sm := QuadMesh.new()
	sm.size = Vector2(0.72, 0.36)
	cctv_sign.mesh = sm
	cctv_sign.material_override = AssetFactory.make_pbr_material("cctv_warning", Vector3.ONE, 0.65)
	cctv_sign.position = Vector3(-2.6, 2.35, 2.08)
	cctv_sign.rotation_degrees.y = 180.0
	add_child(cctv_sign)

	# Indoor Trash Bag
	trash_bag_indoor = AssetFactory.spawn_f2f("city/city_trashbag.glb", 0.95)
	trash_bag_indoor.position = Vector3(-4.25, 0.0, 0.95)
	add_child(trash_bag_indoor)
	AssetFactory.add_contact_shadow(self, 0.65, 0.65, Vector3(-4.25, 0.0, 0.95))

	# Backroom REAL Employee Metal Locker (retro_locker) + Cluttered Office Desk!
	var locker_prop := AssetFactory.spawn_f2f("interior/retro_locker.glb", 1.0)
	locker_prop.position = Vector3(-4.35, 0.0, 4.75)
	locker_prop.rotation_degrees.y = 90.0
	add_child(locker_prop)
	AssetFactory.make_box_collider(self, Vector3(0.78, 2.05, 0.72), Vector3(-4.35, 1.025, 4.75), null, true, false)

	# Multi-Part Backroom Wooden Office Desk (textured tabletop + legs + drawer cabinet — NOT a solid block!)
	var desk_top_mat := AssetFactory.make_pbr_material("kost_floor_wood", Vector3(2.0, 1.5, 1.0), 0.52, 0.05)
	var desk_leg_mat := AssetFactory.make_solid_material(Color(0.16, 0.12, 0.09), 0.62)
	AssetFactory.make_box_collider(self, Vector3(1.55, 0.84, 0.78), Vector3(-2.45, 0.42, 5.25), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(1.56, 0.055, 0.80), Vector3(-2.45, 0.812, 5.25), desk_top_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.46, 0.78, 0.72), Vector3(-1.92, 0.39, 5.25), counter_mat, false)
	for lz in [4.90, 5.60]:
		AssetFactory.make_box_collider(self, Vector3(0.06, 0.79, 0.06), Vector3(-3.18, 0.395, lz), desk_leg_mat, false)
	AssetFactory.add_contact_shadow(self, 1.85, 1.05, Vector3(-2.45, 0.0, 5.25))

	# Office chair pulled cleanly to the right so under-desk hiding spot (-2.45, 4.85) stays 100% clear!
	var office_chair := AssetFactory.spawn_f2f("props/ph_dining_chair.glb", 1.0)
	office_chair.position = Vector3(-1.68, 0.0, 4.65)
	office_chair.rotation_degrees.y = -28.0
	add_child(office_chair)
	AssetFactory.add_mesh_bounds_collider(self, office_chair, 0.04)

	var office_laptop := AssetFactory.spawn_f2f("props/ph_classic_laptop.glb", 0.95)
	office_laptop.position = Vector3(-2.95, 0.84, 5.26)
	office_laptop.rotation_degrees.y = 162.0
	add_child(office_laptop)

	var office_clip := AssetFactory.spawn_f2f("props/ph_clipboard.glb", 1.1)
	office_clip.position = Vector3(-2.38, 0.845, 5.10)
	office_clip.rotation_degrees.y = -20.0
	add_child(office_clip)

	var office_lamp := AssetFactory.spawn_f2f("interior/od_banker_lamp.glb", 1.0)
	office_lamp.position = Vector3(-1.82, 0.84, 5.42)
	office_lamp.rotation_degrees.y = -35.0
	add_child(office_lamp)

	var office_bin := AssetFactory.spawn_f2f("interior/od_wastebasket.glb", 1.0)
	office_bin.position = Vector3(-1.45, 0.0, 5.35)
	add_child(office_bin)
	AssetFactory.add_mesh_bounds_collider(self, office_bin, 0.03)

	# Stockroom Poly Haven Metal Storage Rack, Plastic Crates & Cleaning Tools!
	var stock_rack := AssetFactory.spawn_f2f("props/ph_metal_rack.glb", 1.0)
	stock_rack.position = Vector3(4.35, 0.0, 4.85)
	stock_rack.rotation_degrees.y = -90.0
	add_child(stock_rack)
	AssetFactory.add_mesh_bounds_collider(self, stock_rack, 0.05)

	var back_crate := AssetFactory.spawn_f2f("props/ph_plastic_crate.glb", 1.05)
	back_crate.position = Vector3(1.82, 0.0, 5.35)
	back_crate.rotation_degrees.y = 14.0
	add_child(back_crate)
	AssetFactory.add_mesh_bounds_collider(self, back_crate, 0.04)
	var back_broom := AssetFactory.spawn_f2f("props/ph_wooden_broom.glb", 1.0)
	back_broom.position = Vector3(3.55, 0.0, 5.52)
	back_broom.rotation_degrees = Vector3(6.0, 20.0, 0.0)
	add_child(back_broom)
	var back_bleach := AssetFactory.spawn_f2f("props/ph_bleach_bottle.glb", 1.05)
	back_bleach.position = Vector3(1.94, 0.34, 5.35)
	add_child(back_bleach)

	office_report_node = AssetFactory.spawn_psx_detail("prop_envelope.glb", 1.25)
	office_report_node.position = Vector3(-2.62, 0.845, 5.22)
	office_report_node.rotation_degrees.y = 14.0
	add_child(office_report_node)

	spare_key_node = AssetFactory.spawn_psx_detail("prop_key.glb", 1.75)
	spare_key_node.position = Vector3(-2.12, 0.848, 5.22)
	spare_key_node.rotation_degrees.y = -28.0
	add_child(spare_key_node)

	coffee_mug_node = AssetFactory.spawn_f2f("props/f2f_coffee_mug.glb", 1.15)
	coffee_mug_node.position = Vector3(-1.85, 0.842, 5.05)
	add_child(coffee_mug_node)

	# Real Sculpted Poly Haven Restock Cardboard Boxes (NOT plain cubes!)
	restock_box_backroom = AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 1.05)
	restock_box_backroom.position = Vector3(0.25, 0.0, 4.65)
	restock_box_backroom.rotation_degrees.y = 12.0
	add_child(restock_box_backroom)
	var stack_b1 := AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 1.05)
	stack_b1.position = Vector3(-0.34, 0.0, 4.88)
	stack_b1.rotation_degrees.y = -8.0
	add_child(stack_b1)
	AssetFactory.add_mesh_bounds_collider(self, stack_b1, 0.04)
	var stack_b2 := AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 0.96)
	stack_b2.position = Vector3(-0.34, 0.39, 4.88)
	stack_b2.rotation_degrees.y = 15.0
	add_child(stack_b2)
	restock_box_fridge = AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 1.05)
	restock_box_fridge.position = Vector3(2.95, 0.0, 0.85)
	restock_box_fridge.rotation_degrees.y = -18.0
	restock_box_fridge.visible = false
	add_child(restock_box_fridge)

	# Breaker Panel flush on East Backroom wall (front facing -X into backroom, compensating PropRoot -0.177 offset!)
	var breaker := AssetFactory.spawn_f2f("props/ph_power_box_01.glb", 0.78)
	breaker.position = Vector3(4.70, 1.24, 3.15)
	breaker.rotation_degrees.y = -90.0
	add_child(breaker)

	for cam_cfg in [
		[Vector3(-4.65, 2.82, -5.55), 35.0],
		[Vector3(4.65, 2.82, 1.95), -140.0],
		[Vector3(-4.65, 2.82, 5.65), 145.0],
	]:
		var cam_prop := AssetFactory.spawn_f2f("props/ph_security_camera_01.glb", 1.0)
		cam_prop.position = cam_cfg[0]
		cam_prop.rotation_degrees.y = float(cam_cfg[1])
		add_child(cam_prop)

	var back_cage := AssetFactory.spawn_f2f("props/ph_caged_hanging_light.glb", 1.0)
	back_cage.position = Vector3(0.0, 2.72, 4.1)
	add_child(back_cage)

	var counter_cigs := AssetFactory.spawn_f2f("props/ph_cigarette_pack.glb", 1.15)
	counter_cigs.position = Vector3(-2.45, 1.025, -1.90)
	counter_cigs.rotation_degrees.y = 24.0
	add_child(counter_cigs)

	var trash_can_ext := AssetFactory.spawn_f2f("props/ph_metal_trash_can.glb", 1.0)
	trash_can_ext.position = Vector3(-4.55, 0.0, -6.55)
	add_child(trash_can_ext)
	AssetFactory.add_mesh_bounds_collider(self, trash_can_ext, 0.04)

	var sw_back := AssetFactory.spawn_f2f("props/f2f_light_switch.glb", 1.15)
	sw_back.position = Vector3(-0.92, 1.35, 2.09)
	add_child(sw_back)

	var store_cal := MeshInstance3D.new()
	var sc_q := QuadMesh.new()
	sc_q.size = Vector2(0.42, 0.56)
	store_cal.mesh = sc_q
	store_cal.position = Vector3(-4.87, 1.68, -2.55)
	store_cal.rotation_degrees.y = 90.0
	store_cal.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/indo_calendar_2026.png", Vector3.ONE, 0.78)
	add_child(store_cal)

	var back_gallon := AssetFactory.spawn_f2f("props/ph_plastic_bottle_gallon.glb", 1.05)
	back_gallon.position = Vector3(1.15, 0.0, 5.45)
	add_child(back_gallon)
	AssetFactory.add_mesh_bounds_collider(self, back_gallon, 0.04)
	var back_box := AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 1.1)
	back_box.position = Vector3(0.95, 0.0, 4.75)
	back_box.rotation_degrees.y = 28.0
	add_child(back_box)
	AssetFactory.add_mesh_bounds_collider(self, back_box, 0.04)
	var back_clean := AssetFactory.spawn_f2f("props/ph_all_purpose_cleaner.glb", 1.05)
	back_clean.position = Vector3(-2.22, 0.84, 5.42)
	add_child(back_clean)

	# REAL RigidBody3D Physical Paint Bucket propping rear door!
	rear_bucket_body = RigidBody3D.new()
	rear_bucket_body.mass = 2.4
	rear_bucket_body.linear_damp = 0.6
	rear_bucket_body.angular_damp = 0.8
	rear_bucket_body.position = Vector3(2.82, 0.02, 5.55)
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


func knock_rear_bucket_physically() -> void:
	if rear_bucket_body != null:
		rear_bucket_body.apply_impulse(Vector3(-2.6, 1.8, -5.8), Vector3(0.0, 0.25, 0.08))


func reset_rear_bucket() -> void:
	if rear_bucket_body != null:
		rear_bucket_body.linear_velocity = Vector3.ZERO
		rear_bucket_body.angular_velocity = Vector3.ZERO
		rear_bucket_body.position = Vector3(2.82, 0.02, 5.55)
		rear_bucket_body.rotation = Vector3.ZERO


func _build_real_world_exterior() -> void:
	var asphalt_mat := AssetFactory.make_pbr_material("wet_asphalt", Vector3(16.0, 14.0, 1.0), 0.32, 0.10)
	var fence_mat := AssetFactory.make_f2f_material("corrugated_metal.png", Vector3(4.0, 1.0, 1.0), 0.72, 0.35)
	var brick_mat := AssetFactory.make_f2f_material("brick_red.png", Vector3(6.0, 1.2, 1.0), 0.90)

	AssetFactory.make_box_collider(self, Vector3(115.0, 0.2, 95.0), Vector3(0.0, -0.14, -28.0), asphalt_mat, true, false)
	AssetFactory.make_box_collider(self, Vector3(40.0, 0.2, 26.0), Vector3(0.0, -0.14, 18.0), asphalt_mat, true, false)

	# Clean paved concrete/asphalt convenience-store parking pad (clean height separation — ZERO Z-fighting!)
	var lot_mat := AssetFactory.make_f2f_material("concrete.png", Vector3(8.5, 4.0, 1.0), 0.78)
	lot_mat.albedo_color = Color(0.42, 0.44, 0.48)
	AssetFactory.make_box_collider(self, Vector3(17.6, 0.04, 8.6), Vector3(0.0, -0.025, -9.8), lot_mat, false)
	var stripe_mat := AssetFactory.make_solid_material(Color(0.84, 0.82, 0.74), 0.85)
	for px_line in [-4.5, -1.5, 1.5, 4.5]:
		AssetFactory.make_box_collider(self, Vector3(0.11, 0.010, 3.2), Vector3(px_line, 0.008, -10.5), stripe_mat, false)

	# 360-DEGREE ENCLOSED PERIMETER FENCES & REAR ALLEY WALLS (ZERO empty void anywhere around Jaya Mart!)
	AssetFactory.make_box_collider(self, Vector3(0.22, 2.25, 10.6), Vector3(-8.8, 1.125, -9.0), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(0.22, 2.25, 10.6), Vector3(8.8, 1.125, -9.0), fence_mat)
	AssetFactory.make_box_collider(self, Vector3(18.0, 4.0, 0.4), Vector3(0.0, 2.0, -14.2), null, true, false)
	# Rear service alley enclosed on sides & back (Z = +6.0 to +13.2) so backdoor/Cam4 view is 100% solid gritty alley!
	AssetFactory.make_box_collider(self, Vector3(0.22, 2.5, 7.6), Vector3(-6.2, 1.25, 9.6), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(0.22, 2.5, 7.6), Vector3(6.2, 1.25, 9.6), brick_mat)
	AssetFactory.make_box_collider(self, Vector3(12.6, 2.6, 0.24), Vector3(0.0, 1.3, 13.4), brick_mat)

	# Gritty Exterior Storefront Details: Poly Haven Aircon Units, Chainlink Fence, Concrete Barriers, Utility Box!
	var store_ac1 := AssetFactory.spawn_f2f("city/ph_aircon_unit.glb", 1.0)
	store_ac1.position = Vector3(-5.45, 2.15, -7.2)
	store_ac1.rotation_degrees.y = -90.0
	add_child(store_ac1)
	var store_ac2 := AssetFactory.spawn_f2f("city/ph_aircon_unit.glb", 1.0)
	store_ac2.position = Vector3(1.25, 2.15, 6.45)
	add_child(store_ac2)
	var rear_sec_light := AssetFactory.spawn_f2f("city/ph_security_light.glb", 1.0)
	rear_sec_light.position = Vector3(2.8, 2.72, 6.22)
	add_child(rear_sec_light)
	var alley_cf := AssetFactory.spawn_f2f("city/ph_chainlink_fence.glb", 1.0)
	alley_cf.position = Vector3(-6.0, 0.0, 12.8)
	add_child(alley_cf)
	var road_bar := AssetFactory.spawn_f2f("city/ph_road_barrier.glb", 1.0)
	road_bar.position = Vector3(7.4, 0.0, -12.8)
	road_bar.rotation_degrees.y = 14.0
	add_child(road_bar)
	AssetFactory.add_mesh_bounds_collider(self, road_bar, 0.05)
	var ubox_ext := AssetFactory.spawn_f2f("city/ph_utility_box_01.glb", 1.0)
	ubox_ext.position = Vector3(-7.6, 0.0, -13.2)
	add_child(ubox_ext)
	AssetFactory.add_mesh_bounds_collider(self, ubox_ext, 0.05)

	# Storefront Canopy & Glowing Neon "JAYA MART 24 JAM" Sign
	var canopy_mat := AssetFactory.make_solid_material(Color(0.09, 0.11, 0.14), 0.72)
	AssetFactory.make_box_collider(self, Vector3(10.8, 0.16, 2.8), Vector3(0.0, 3.22, -7.3), canopy_mat, false)
	var sign_mesh := MeshInstance3D.new()
	var sm := QuadMesh.new()
	sm.size = Vector2(6.6, 1.15)
	sign_mesh.mesh = sm
	sign_mesh.material_override = AssetFactory.make_pbr_material("jaya_mart_sign", Vector3.ONE, 0.25, 0.08, Color(1.0, 0.98, 0.92), 1.45)
	sign_mesh.position = Vector3(0.0, 3.72, -8.72)
	sign_mesh.rotation_degrees.y = 180.0
	add_child(sign_mesh)
	AssetFactory.make_box_collider(self, Vector3(6.8, 1.25, 0.22), Vector3(0.0, 3.72, -8.58), canopy_mat, false)

	# RAISED CONCRETE SIDEWALKS (city_sidewalk) + 80m HIGHWAY (road_straight) + STREET PROPS!
	for sx in [-36.0, -28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0, 36.0]:
		var sw_near := AssetFactory.spawn_f2f("city/city_sidewalk.glb", 1.0)
		sw_near.position = Vector3(sx, 0.06, -14.2)
		add_child(sw_near)
		var sw_far := AssetFactory.spawn_f2f("city/city_sidewalk.glb", 1.0)
		sw_far.position = Vector3(sx, 0.06, -24.8)
		add_child(sw_far)
	for rx in [-35.0, -25.0, -15.0, -5.0, 5.0, 15.0, 25.0, 35.0]:
		var road := AssetFactory.spawn_psx_world("road_straight.glb", 1.0)
		road.position = Vector3(rx, -0.02, -19.5)
		road.rotation_degrees.y = 90.0
		add_child(road)

	# CONCRETE UTILITY POLES + TRANSFORMERS + REAL SAGGING OVERHEAD POWER CABLES!
	var pole_xs := [-30.0, -16.0, -2.0, 12.0, 26.0]
	for px in pole_xs:
		var pole := AssetFactory.spawn_f2f("city/pole_concrete.glb", 0.95)
		pole.position = Vector3(px, 0.0, -14.4)
		add_child(pole)
		if px == -16.0 or px == 12.0:
			var tf := AssetFactory.spawn_f2f("city/pole_transformer.glb", 0.95)
			tf.position = Vector3(px, 6.5, -13.9)
			add_child(tf)
	for i in range(pole_xs.size() - 1):
		for wy in [8.4, 9.0, 9.5]:
			AssetFactory.add_power_wire(self, Vector3(pole_xs[i], wy, -14.4), Vector3(pole_xs[i + 1], wy, -14.4), 0.58)

	# COBRA-HEAD STREETLIGHTS, STOP SIGN & FIRE HYDRANT along the curb!
	for slx in [-11.5, 9.5]:
		var cobra := AssetFactory.spawn_f2f("city/city_streetlight.glb", 0.85)
		cobra.position = Vector3(slx, 0.0, -14.1)
		cobra.rotation_degrees.y = 180.0
		add_child(cobra)
	var stop_s := AssetFactory.spawn_f2f("city/city_stopsign.glb", 0.9)
	stop_s.position = Vector3(7.6, 0.0, -13.6)
	stop_s.rotation_degrees.y = -20.0
	add_child(stop_s)
	var hyd := AssetFactory.spawn_f2f("city/city_hydrant.glb", 0.9)
	hyd.position = Vector3(-7.4, 0.0, -13.5)
	add_child(hyd)

	# DENSE ENCLOSED ACROSS-THE-STREET SKYLINE + BEHIND-STORE URBAN FACADES (ALL WITH SOLID COLLIDERS!)
	var rest := AssetFactory.spawn_f2f("city/city_restaurant.glb", 1.0)
	rest.position = Vector3(-1.5, 0.0, -31.8)
	rest.rotation_degrees.y = 90.0
	add_child(rest)
	AssetFactory.add_mesh_bounds_collider(self, rest, 0.15, 6.0)

	for hcfg in [
		[Vector3(-25.5, 0.0, -31.5), 0.0],
		[Vector3(-16.5, 0.0, -31.5), 180.0],
		[Vector3(13.5, 0.0, -31.5), 0.0],
		[Vector3(23.0, 0.0, -31.5), 180.0],
		[Vector3(-15.5, 0.0, -2.5), 90.0],
		[Vector3(15.5, 0.0, -2.0), -90.0],
	]:
		var house := AssetFactory.spawn_f2f("city/city_siding_house.glb", 1.0)
		house.position = hcfg[0]
		house.rotation_degrees.y = float(hcfg[1])
		add_child(house)
		AssetFactory.add_mesh_bounds_collider(self, house, 0.15, 6.0)

	# Solid Whole Buildings closing the rear alley & side skyline 360° (ZERO floating modular window panels!)
	for fcfg in [
		["city/city_restaurant.glb", Vector3(0.0, 0.0, 19.5), -90.0],
		["city/city_siding_house.glb", Vector3(-15.5, 0.0, 14.5), 180.0],
		["city/city_siding_house.glb", Vector3(15.5, 0.0, 14.5), 0.0],
		["city/city_siding_house.glb", Vector3(-33.0, 0.0, -31.5), 0.0],
		["city/city_siding_house.glb", Vector3(33.0, 0.0, -31.5), 180.0],
	]:
		var fac := AssetFactory.spawn_f2f(fcfg[0], 1.0)
		fac.position = fcfg[1]
		fac.rotation_degrees.y = float(fcfg[2])
		add_child(fac)
		AssetFactory.add_mesh_bounds_collider(self, fac, 0.2, 6.0)

	# Distant Utility Power Towers & Dense Double-Row Forest Closing EVERY Horizon Gap!
	for tw_pos in [Vector3(-28.0, 0.0, -54.0), Vector3(24.0, 0.0, -56.0)]:
		var tw := AssetFactory.spawn_psx_world("utility_tower.glb", 0.72)
		tw.position = tw_pos
		add_child(tw)

	for tx in [-34.0, -28.0, -22.0, -15.0, -8.0, 0.0, 8.0, 15.0, 22.0, 29.0, 35.0]:
		var t_back := AssetFactory.spawn_psx_prop("tree_pine.glb", 0.54, "A_LOD2")
		t_back.position = Vector3(tx, 0.0, -42.5)
		t_back.rotation_degrees.y = tx * 13.0
		add_child(t_back)
	for side_t in [
		[Vector3(-12.5, 0.0, -11.5), 0.44],
		[Vector3(12.2, 0.0, -11.5), 0.45],
		[Vector3(-11.0, 0.0, 8.5), 0.46],
		[Vector3(11.0, 0.0, 8.5), 0.46],
		[Vector3(0.0, 0.0, 15.5), 0.50],
	]:
		var tr := AssetFactory.spawn_psx_prop("tree_pine.glb", float(side_t[1]), "A_LOD2")
		tr.position = side_t[0]
		add_child(tr)

	# Outdoor Storefront Clutter: Canopy Lamps, Shopping Cart, REAL Commercial Metal Dumpster, Cigarette!
	for lx in [-2.6, 2.6]:
		var lamp := AssetFactory.spawn_psx_prop("lamp_street.glb", 0.9)
		lamp.position = Vector3(lx, 2.94, -7.45)
		add_child(lamp)

	# Storefront exterior terrace seating & delivery crates (replaces broken white psx_shopping_cart!)
	var front_chair := AssetFactory.spawn_f2f("props/ph_monobloc_chair.glb", 1.0)
	front_chair.position = Vector3(5.65, 0.0, -7.8)
	front_chair.rotation_degrees.y = -32.0
	add_child(front_chair)
	AssetFactory.add_mesh_bounds_collider(self, front_chair, 0.05)
	var front_crate := AssetFactory.spawn_f2f("props/ph_plastic_crate.glb", 1.1)
	front_crate.position = Vector3(5.45, 0.0, -6.95)
	front_crate.rotation_degrees.y = 14.0
	add_child(front_crate)
	AssetFactory.add_mesh_bounds_collider(self, front_crate, 0.04)

	# Outdoor Trash & Disposal Area: Cohesive Poly Haven Metal Trash Cans + Compost Bags + Plastic Crates (ZERO broken hollow dumpster!)
	dumpster_node = Node3D.new()
	dumpster_node.position = Vector3(-6.4, 0.0, -8.5)
	add_child(dumpster_node)
	var can1 := AssetFactory.spawn_f2f("props/ph_metal_trash_can.glb", 1.18)
	can1.position = Vector3(-0.35, 0.0, -0.25)
	dumpster_node.add_child(can1)
	var can2 := AssetFactory.spawn_f2f("props/ph_metal_trash_can.glb", 1.18)
	can2.position = Vector3(0.32, 0.0, 0.25)
	can2.rotation_degrees.y = 42.0
	dumpster_node.add_child(can2)
	var bags_ext := AssetFactory.spawn_f2f("props/ph_compost_bags.glb", 1.15)
	bags_ext.position = Vector3(0.55, 0.0, -0.45)
	bags_ext.rotation_degrees.y = -25.0
	dumpster_node.add_child(bags_ext)
	var crate_ext := AssetFactory.spawn_f2f("props/ph_plastic_crate.glb", 1.1)
	crate_ext.position = Vector3(-0.45, 0.0, 0.45)
	crate_ext.rotation_degrees.y = 18.0
	dumpster_node.add_child(crate_ext)
	AssetFactory.make_box_collider(self, Vector3(1.5, 1.1, 1.5), Vector3(-6.4, 0.55, -8.5), null, true, false)

	var tbag_out := AssetFactory.spawn_f2f("props/ph_trashbag.glb", 1.15)
	tbag_out.position = Vector3(-5.55, 0.0, -9.15)
	add_child(tbag_out)

	cigarette_clue_node = AssetFactory.spawn_psx_detail("prop_cigarette.glb", 1.35)
	cigarette_clue_node.position = Vector3(-5.1, 0.015, -7.2)
	cigarette_clue_node.rotation_degrees.y = 38.0
	var ember_l := OmniLight3D.new()
	ember_l.light_color = Color(1.0, 0.34, 0.08)
	ember_l.light_energy = 0.55
	ember_l.omni_range = 1.2
	ember_l.position = Vector3(0.08, 0.04, 0.0)
	cigarette_clue_node.add_child(ember_l)
	cigarette_clue_node.visible = false
	add_child(cigarette_clue_node)

	moon_light = DirectionalLight3D.new()
	moon_light.rotation_degrees = Vector3(-34.0, -18.0, 0.0)
	moon_light.light_color = Color(0.62, 0.72, 0.88)
	moon_light.light_energy = 0.22
	add_child(moon_light)

	# 100% COHESIVE VEHICLES + DETAILED POKI3D VESPA SCOOTER!
	scooter_node = AssetFactory.spawn_f2f("vehicles/vespa_scooter.glb", 1.0)
	scooter_node.position = Vector3(3.2, 0.0, -9.8)
	scooter_node.rotation_degrees.y = -32.0
	scooter_node.visible = false
	AssetFactory.add_contact_shadow(scooter_node, 1.2, 1.8)
	add_child(scooter_node)

	police_car_node = AssetFactory.spawn_f2f("vehicles/ggbot_police.glb", 1.0)
	police_car_node.position = Vector3(-1.8, 0.0, -10.6)
	police_car_node.rotation_degrees.y = 12.0
	police_car_node.visible = false
	AssetFactory.add_contact_shadow(police_car_node, 4.5, 2.0)
	add_child(police_car_node)

	# Parked FanZero commercial van across the street with solid collider!
	var parked_car := AssetFactory.spawn_f2f("vehicles/fz_van.glb", 1.0)
	parked_car.position = Vector3(-8.5, 0.0, -25.4)
	parked_car.rotation_degrees.y = 2.0
	add_child(parked_car)
	AssetFactory.add_mesh_bounds_collider(self, parked_car, 0.08)

	# LIVING HIGHWAY TRAFFIC (GGBot front grille is at local -X -> rotate 180 for +X travel, 0 for -X travel!)
	_traffic_cars.clear()
	for tc in [
		{"model": "vehicles/ggbot_sedan_blue.glb", "z": -17.4, "dir": 1.0, "speed": 11.5, "x": -38.0, "wait": 5.0},
		{"model": "vehicles/ggbot_taxi.glb", "z": -21.6, "dir": -1.0, "speed": 13.0, "x": 38.0, "wait": 14.0},
	]:
		var car := AssetFactory.spawn_f2f(tc["model"], 1.0)
		car.position = Vector3(tc["x"], 0.0, tc["z"])
		car.rotation_degrees.y = 180.0 if tc["dir"] > 0.0 else 0.0
		var hl := SpotLight3D.new()
		hl.light_color = Color(1.0, 0.94, 0.78)
		hl.light_energy = 5.8
		hl.spot_range = 20.0
		hl.spot_angle = 36.0
		hl.position = Vector3(-2.22, 0.65, 0.0)
		hl.rotation_degrees.y = 90.0
		car.add_child(hl)
		add_child(car)
		tc["node"] = car
		_traffic_cars.append(tc)

	# STRICTLY EXTERIOR-ONLY 3D Rain Particles (zero indoor penetration!)
	rain_emitters.clear()
	var rain_zones := [
		[Vector3(0.0, 6.4, -14.0), Vector3(11.5, 0.3, 4.4), 520],
		[Vector3(1.5, 6.4, 11.4), Vector3(6.8, 0.3, 2.6), 220],
	]
	for rz in rain_zones:
		var rp := GPUParticles3D.new()
		rp.amount = int(rz[2])
		rp.lifetime = 0.56
		rp.emitting = false
		rp.position = rz[0]
		var ext: Vector3 = rz[1]
		rp.visibility_aabb = AABB(Vector3(-ext.x - 1.0, -7.2, -ext.z - 1.0), Vector3((ext.x + 1.0) * 2.0, 8.2, (ext.z + 1.0) * 2.0))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = ext
		pm.direction = Vector3(0.0, -1.0, 0.0)
		pm.spread = 0.8
		pm.initial_velocity_min = 12.0
		pm.initial_velocity_max = 15.0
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


func _build_lighting() -> void:
	var light_positions := [
		Vector3(-2.4, 2.88, -2.5),
		Vector3(1.8, 2.88, -2.6),
		Vector3(1.8, 2.88, 0.5),
		Vector3(-2.4, 2.88, 0.5),
	]
	for p in light_positions:
		var fixture := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(1.35, 0.07, 0.22)
		fixture.mesh = fm
		var fmat := AssetFactory.make_solid_material(Color(0.86, 0.98, 0.92), 0.2, 0.0, 1.9)
		fixture.material_override = fmat
		fixture.position = Vector3(p.x, 3.06, p.z)
		add_child(fixture)
		ceiling_mats.append(fmat)

		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(0.84, 0.96, 0.90)
		l.light_energy = 1.60
		l.omni_range = 8.2
		l.shadow_enabled = (p == light_positions[0] or p == light_positions[1])
		add_child(l)
		ceiling_lights.append(l)

	backroom_light = OmniLight3D.new()
	backroom_light.position = Vector3(0.0, 2.82, 4.1)
	backroom_light.light_color = Color(0.95, 0.86, 0.68)
	backroom_light.light_energy = 1.15
	backroom_light.omni_range = 7.5
	add_child(backroom_light)

	office_lamp_light = OmniLight3D.new()
	office_lamp_light.position = Vector3(-2.85, 1.25, 5.2)
	office_lamp_light.light_color = Color(1.0, 0.82, 0.50)
	office_lamp_light.light_energy = 0.85
	office_lamp_light.omni_range = 3.6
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
	emergency_light.light_energy = 0.28
	emergency_light.omni_range = 6.5
	add_child(emergency_light)

	street_light = OmniLight3D.new()
	street_light.position = Vector3(2.8, 5.8, -10.8)
	street_light.light_color = Color(1.0, 0.74, 0.38)
	street_light.light_energy = 3.2
	street_light.omni_range = 19.0
	add_child(street_light)

	for slx in [-11.5, 9.5]:
		var sl := OmniLight3D.new()
		sl.position = Vector3(slx, 7.2, -16.5)
		sl.light_color = Color(1.0, 0.72, 0.36)
		sl.light_energy = 3.4
		sl.omni_range = 20.0
		add_child(sl)

	# Warm storefront glow on across-the-street restaurant!
	var rest_glow := OmniLight3D.new()
	rest_glow.position = Vector3(-1.5, 2.8, -26.5)
	rest_glow.light_color = Color(1.0, 0.76, 0.45)
	rest_glow.light_energy = 2.2
	rest_glow.omni_range = 14.0
	add_child(rest_glow)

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
			"enter_pos": Vector3(-3.25, 0.0, -2.45),
			"exit_pos": Vector3(-3.65, 0.0, -2.45),
			"look_yaw": -PI * 0.5,
			"look_pitch": -0.02,
			"eye_height": 0.72,
			"max_yaw": 0.65,
		},
		{
			"id": "spot_locker",
			"name": "Loker Karyawan Gudang",
			"interact_pos": Vector3(-4.0, 1.1, 4.75),
			"enter_pos": Vector3(-4.25, 0.0, 4.75),
			"exit_pos": Vector3(-3.45, 0.0, 4.75),
			"look_yaw": -PI * 0.5,
			"look_pitch": 0.0,
			"eye_height": 1.32,
			"max_yaw": 0.52,
		},
		{
			"id": "spot_fridge",
			"name": "Celah Pojok Kulkas",
			"interact_pos": Vector3(1.45, 0.8, 1.65),
			"enter_pos": Vector3(1.42, 0.0, 1.72),
			"exit_pos": Vector3(1.42, 0.0, 0.92),
			"look_yaw": 0.0,
			"look_pitch": -0.04,
			"eye_height": 0.88,
			"max_yaw": 0.62,
		},
		{
			"id": "spot_office",
			"name": "Kolong Meja Kantor Gudang",
			"interact_pos": Vector3(-2.45, 0.5, 4.85),
			"enter_pos": Vector3(-2.45, 0.0, 5.18),
			"exit_pos": Vector3(-2.45, 0.0, 4.25),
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
	front_lock_mesh.position.x = 1.38 if locked else 1.24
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
			glass_mat.set_shader_parameter("rain_amount", 0.0)
			if time_of_day == "night":
				moon_light.light_energy = 0.22
				_saved_env.background_energy_multiplier = 0.55
				_saved_env.fog_light_color = Color(0.025, 0.036, 0.052)
				_saved_env.fog_density = 0.015
				_saved_env.fog_sky_affect = 0.30
		"foggy_wind":
			for rp in rain_emitters:
				rp.emitting = false
			glass_mat.set_shader_parameter("rain_amount", 0.0)
			moon_light.light_energy = 0.14
			_saved_env.background_energy_multiplier = 0.38
			_saved_env.fog_light_color = Color(0.048, 0.060, 0.070)
			_saved_env.fog_density = 0.042
			_saved_env.fog_sky_affect = 0.65
		"drizzle":
			for rp in rain_emitters:
				rp.emitting = true
				rp.amount_ratio = 0.30
			glass_mat.set_shader_parameter("rain_amount", 0.42)
			moon_light.light_energy = 0.06
			_saved_env.background_energy_multiplier = 0.20
			_saved_env.fog_light_color = Color(0.032, 0.042, 0.054)
			_saved_env.fog_density = 0.040
			_saved_env.fog_sky_affect = 0.85
		"storm":
			for rp in rain_emitters:
				rp.emitting = true
				rp.amount_ratio = 1.0
			glass_mat.set_shader_parameter("rain_amount", 0.95)
			moon_light.light_energy = 0.0
			_saved_env.background_energy_multiplier = 0.10
			_saved_env.fog_light_color = Color(0.022, 0.028, 0.040)
			_saved_env.fog_density = 0.052
			_saved_env.fog_sky_affect = 0.95


func set_power_on(on: bool) -> void:
	for i in range(ceiling_lights.size()):
		ceiling_lights[i].light_energy = 1.60 if on else 0.0
		ceiling_mats[i].emission_energy_multiplier = 1.9 if on else 0.0
	backroom_light.light_energy = 1.15 if on else 0.0
	office_lamp_light.light_energy = 0.85 if on else 0.0
	fridge_light.light_energy = 1.15 if on else 0.28
	emergency_light.light_energy = 0.25 if on else 1.45
	if _saved_env != null:
		_saved_env.ambient_light_energy = 0.28 if on else 0.05
		if not on:
			_saved_env.fog_density = 0.070


func update_environment(delta: float, power_on: bool, flicker_active: bool, police_active: bool) -> void:
	front_door_pivot.rotation_degrees.y = lerpf(front_door_pivot.rotation_degrees.y, _front_target_deg, minf(1.0, delta * 6.5))
	backroom_door_pivot.rotation_degrees.y = lerpf(backroom_door_pivot.rotation_degrees.y, _backroom_target_deg, minf(1.0, delta * 6.5))
	rear_door_pivot.rotation_degrees.y = lerpf(rear_door_pivot.rotation_degrees.y, _rear_target_deg, minf(1.0, delta * 5.0))

	for tc in _traffic_cars:
		var car_node: Node3D = tc["node"]
		if float(tc["wait"]) > 0.0:
			tc["wait"] = float(tc["wait"]) - delta
			car_node.visible = false
			continue
		car_node.visible = true
		var dir: float = float(tc["dir"])
		tc["x"] = float(tc["x"]) + dir * float(tc["speed"]) * delta
		car_node.position.x = float(tc["x"])
		if (dir > 0.0 and float(tc["x"]) > 44.0) or (dir < 0.0 and float(tc["x"]) < -44.0):
			tc["x"] = -44.0 if dir > 0.0 else 44.0
			tc["wait"] = randf_range(12.0, 24.0) if time_of_day == "night" else randf_range(4.0, 9.0)

	if power_on and flicker_active:
		_flicker_timer -= delta
		if _flicker_timer <= 0.0:
			_flicker_timer = randf_range(0.05, 0.24)
			var dim := randf() < 0.38
			ceiling_lights[1].light_energy = 0.25 if dim else 1.60
			ceiling_mats[1].emission_energy_multiplier = 0.35 if dim else 1.9
	elif not power_on:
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
