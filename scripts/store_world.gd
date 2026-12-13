class_name StoreWorld
extends Node3D

var world_env: WorldEnvironment
var ceiling_lights: Array[OmniLight3D] = []
var ceiling_mats: Array[StandardMaterial3D] = []
var backroom_light: OmniLight3D
var fridge_light: OmniLight3D
var emergency_light: OmniLight3D
var street_light: OmniLight3D
var moon_light: DirectionalLight3D
var moon_mesh: MeshInstance3D
var rain_emitters: Array[GPUParticles3D] = []
var glass_mat: ShaderMaterial
var lightning_light: DirectionalLight3D
var police_blue: OmniLight3D
var police_red: OmniLight3D
var current_weather := "clear_night"

# Smooth spring-animated doors
var front_door_pivot: Node3D
var backroom_door_pivot: Node3D
var rear_door_pivot: Node3D
var _front_target_deg := 0.0
var _backroom_target_deg := 0.0
var _rear_target_deg := 0.0

# Key gameplay & investigation props
var logbook_node: Node3D
var office_report_node: Node3D
var cigarette_clue_node: Node3D
var spare_key_node: Node3D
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
var rear_bucket_node: Node3D
var front_lock_mesh: MeshInstance3D

# Live 4-channel CCTV SubViewports
var cctv_viewports: Array[SubViewport] = []
var cctv_textures: Array[ViewportTexture] = []

# Hiding spots metadata
var hiding_spots: Array[Dictionary] = []

var _flicker_timer := 0.0
var _lightning_timer := 8.0
var _lightning_flash := 0.0
var _police_phase := 0.0


func _ready() -> void:
	_build_environment()
	_build_architecture()
	_build_interior_props()
	_build_exterior_and_rain()
	_build_lighting()
	_build_cctv_cameras()
	_setup_hiding_spots()


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = AssetFactory.make_psx_night_sky()
	env.background_energy_multiplier = 0.72
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.11, 0.14, 0.19)
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.12
	# Fears-to-Fathom signature Bloom/Glow on neon signs, cooler, and flashlight!
	env.glow_enabled = true
	env.glow_intensity = 0.58
	env.glow_strength = 0.88
	env.glow_bloom = 0.18
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Moody night fog
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.032, 0.044, 0.064)
	env.fog_density = 0.024
	env.fog_sky_affect = 0.35
	world_env.environment = env
	add_child(world_env)


func _build_architecture() -> void:
	var floor_mat := AssetFactory.make_pbr_material("floor_tile", Vector3(7.0, 8.5, 1.0), 0.45, 0.08)
	var ceil_mat := AssetFactory.make_pbr_material("ceiling_grid", Vector3(5.0, 6.0, 1.0), 0.94, 0.02)
	var wall_mat := AssetFactory.make_pbr_material("wall_minimarket", Vector3(3.5, 1.0, 1.0), 0.88, 0.02)
	var back_mat := AssetFactory.make_pbr_material("backroom_wall", Vector3(2.5, 1.0, 1.0), 0.92, 0.02)
	var frame_mat := AssetFactory.make_solid_material(Color(0.14, 0.16, 0.18), 0.55, 0.45)

	# Storefront glass shader (starts completely dry in clear_night!)
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = load("res://shaders/rain_glass.gdshader")
	glass_mat.set_shader_parameter("rain_amount", 0.0)

	# Main floor (10m wide x 12m deep: X in [-5..5], Z in [-6..6])
	AssetFactory.make_box_collider(self, Vector3(10.4, 0.2, 12.4), Vector3(0, -0.1, 0), floor_mat, true, false)
	# Ceiling at Y = 3.1m
	AssetFactory.make_box_collider(self, Vector3(10.4, 0.15, 12.4), Vector3(0, 3.18, 0), ceil_mat, true, false)

	# Left wall (X = -5) & Right wall (X = +5)
	AssetFactory.make_box_collider(self, Vector3(0.22, 3.2, 12.2), Vector3(-5.0, 1.6, 0.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(0.22, 3.2, 12.2), Vector3(5.0, 1.6, 0.0), wall_mat)

	# Back exterior wall (Z = +6) with rear broken door gap at X in [2.2..3.4]
	AssetFactory.make_box_collider(self, Vector3(7.3, 3.2, 0.22), Vector3(-1.45, 1.6, 6.0), back_mat)
	AssetFactory.make_box_collider(self, Vector3(1.7, 3.2, 0.22), Vector3(4.25, 1.6, 6.0), back_mat)
	AssetFactory.make_box_collider(self, Vector3(1.4, 0.9, 0.22), Vector3(2.8, 2.75, 6.0), back_mat)

	# Partition wall separating store & backroom at Z = +2.2 (doorway at X in [-0.7..0.7])
	AssetFactory.make_box_collider(self, Vector3(4.4, 3.2, 0.18), Vector3(-2.85, 1.6, 2.2), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(4.4, 3.2, 0.18), Vector3(2.85, 1.6, 2.2), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(1.5, 0.9, 0.18), Vector3(0.0, 2.75, 2.2), wall_mat)

	# Front storefront glass wall at Z = -6.0 (doorway at X in [-0.75..0.75])
	AssetFactory.make_box_collider(self, Vector3(4.25, 0.65, 0.16), Vector3(-2.875, 0.325, -6.0), frame_mat)
	AssetFactory.make_box_collider(self, Vector3(4.25, 0.65, 0.16), Vector3(2.875, 0.325, -6.0), frame_mat)
	AssetFactory.make_box_collider(self, Vector3(4.25, 2.15, 0.06), Vector3(-2.875, 1.72, -6.0), glass_mat, true, false)
	AssetFactory.make_box_collider(self, Vector3(4.25, 2.15, 0.06), Vector3(2.875, 1.72, -6.0), glass_mat, true, false)
	AssetFactory.make_box_collider(self, Vector3(10.2, 0.42, 0.22), Vector3(0.0, 2.98, -6.0), frame_mat)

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
	var locker_mat := AssetFactory.make_pbr_material("locker_metal", Vector3.ONE, 0.55, 0.40)

	# Cashier Counter (L-shape on left side: X in [-4.5..-2.2], Z in [-3.8..-1.0])
	AssetFactory.make_box_collider(self, Vector3(0.75, 1.02, 2.9), Vector3(-2.55, 0.51, -2.4), counter_mat)
	AssetFactory.make_box_collider(self, Vector3(1.85, 1.02, 0.65), Vector3(-3.85, 0.51, -1.25), counter_mat)
	AssetFactory.add_contact_shadow(self, 1.2, 3.2, Vector3(-2.55, 0.0, -2.4))

	# POS Register (textured with real PSX cash register!), Logbook & Live CCTV Monitor on Counter
	var cash_mat := AssetFactory.make_psx_texture_material(AssetFactory.PSX_TEX_DIR + "Cash_register.png", Vector3.ONE, 0.45, 0.2)
	AssetFactory.make_box_collider(self, Vector3(0.42, 0.34, 0.36), Vector3(-2.52, 1.19, -2.15), cash_mat, false)
	logbook_node = AssetFactory.make_box_collider(self, Vector3(0.28, 0.03, 0.36), Vector3(-2.58, 1.035, -1.62), AssetFactory.make_solid_material(Color(0.58, 0.20, 0.18), 0.78), false)
	cctv_monitor_node = AssetFactory.make_box_collider(self, Vector3(0.38, 0.32, 0.24), Vector3(-2.52, 1.20, -3.15), dark_metal, false)
	var cctv_glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.22)
	cctv_glow.mesh = qm
	cctv_glow.rotation_degrees.y = -90.0
	cctv_glow.position = Vector3(-0.13, 0.02, 0.0)
	cctv_glow.material_override = AssetFactory.make_solid_material(Color(0.28, 0.62, 0.38), 0.2, 0.1, 0.95)
	cctv_monitor_node.add_child(cctv_glow)

	# Real PSX Props inside store & backroom (fire extinguisher, cooler icebox, cardboard supplies)
	var ext_prop := AssetFactory.spawn_psx_prop("fire_extinguisher.glb", 1.0)
	ext_prop.position = Vector3(1.12, 0.0, 1.92)
	ext_prop.rotation_degrees.y = -35.0
	add_child(ext_prop)
	AssetFactory.add_contact_shadow(self, 0.45, 0.45, Vector3(1.12, 0.0, 1.92))

	var icebox_prop := AssetFactory.spawn_psx_prop("icebox.glb", 1.15)
	icebox_prop.position = Vector3(3.85, 0.0, 3.25)
	icebox_prop.rotation_degrees.y = -90.0
	add_child(icebox_prop)
	AssetFactory.add_contact_shadow(self, 0.72, 0.55, Vector3(3.85, 0.0, 3.25))

	# Scan items on counter (hidden until customer arrives)
	counter_item_1 = AssetFactory.make_box_collider(self, Vector3(0.11, 0.22, 0.11), Vector3(-2.35, 1.13, -2.55), AssetFactory.make_solid_material(Color(0.22, 0.52, 0.78), 0.25), false)
	counter_item_2 = AssetFactory.make_box_collider(self, Vector3(0.14, 0.16, 0.14), Vector3(-2.35, 1.10, -2.75), AssetFactory.make_solid_material(Color(0.84, 0.24, 0.22), 0.55), false)
	counter_item_1.visible = false
	counter_item_2.visible = false

	# 3 Stocked Gondola Shelves (photorealistic Indonesian snacks/noodles/drinks!)
	for sx in [0.65, 2.85]:
		AssetFactory.make_box_collider(self, Vector3(0.78, 1.72, 3.6), Vector3(sx, 0.86, -2.1), shelf_mat)
		AssetFactory.add_contact_shadow(self, 1.15, 3.9, Vector3(sx, 0.0, -2.1))
	# Back shelf along right wall
	AssetFactory.make_box_collider(self, Vector3(0.52, 1.78, 3.2), Vector3(4.62, 0.89, -3.4), shelf_mat)
	AssetFactory.add_contact_shadow(self, 0.85, 3.4, Vector3(4.62, 0.0, -3.4))

	# Glowing Glass Beverage Cooler Fridge along back-right wall (Z = +1.65)
	fridge_node = AssetFactory.make_box_collider(self, Vector3(2.8, 2.25, 0.75), Vector3(3.15, 1.125, 1.68), fridge_mat)
	AssetFactory.add_contact_shadow(self, 3.1, 1.1, Vector3(3.15, 0.0, 1.68))

	# Promo poster & CCTV Warning Sign on walls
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

	# Indoor Trash Bag beside counter (Act 1 outdoor task)
	trash_bag_indoor = AssetFactory.make_box_collider(self, Vector3(0.42, 0.52, 0.42), Vector3(-4.25, 0.26, 0.95), AssetFactory.make_solid_material(Color(0.08, 0.09, 0.11), 0.32, 0.12), true)
	AssetFactory.add_contact_shadow(self, 0.65, 0.65, Vector3(-4.25, 0.0, 0.95))

	# Backroom Props: Locker (Spot B), Office Desk (Spot D), MCB Breaker Panel, Restock Box, Rear Paint Bucket
	AssetFactory.make_box_collider(self, Vector3(0.78, 2.05, 0.68), Vector3(-4.35, 1.025, 4.75), locker_mat)
	AssetFactory.add_contact_shadow(self, 1.05, 0.95, Vector3(-4.35, 0.0, 4.75))

	# Backroom office desk (Spot D) + Investigation folder & spare key
	AssetFactory.make_box_collider(self, Vector3(1.45, 0.84, 0.78), Vector3(-2.45, 0.42, 5.25), counter_mat)
	AssetFactory.add_contact_shadow(self, 1.75, 1.05, Vector3(-2.45, 0.0, 5.25))
	office_report_node = AssetFactory.make_box_collider(self, Vector3(0.34, 0.03, 0.26), Vector3(-2.65, 0.855, 5.22), AssetFactory.make_solid_material(Color(0.84, 0.76, 0.56), 0.82), false)
	spare_key_node = AssetFactory.make_box_collider(self, Vector3(0.12, 0.02, 0.06), Vector3(-2.12, 0.855, 5.22), AssetFactory.make_solid_material(Color(0.82, 0.72, 0.32), 0.3, 0.8), false)

	# Restock cardboard boxes
	restock_box_backroom = AssetFactory.make_box_collider(self, Vector3(0.48, 0.38, 0.42), Vector3(0.25, 0.19, 4.65), cardboard_mat)
	AssetFactory.make_box_collider(self, Vector3(0.48, 0.38, 0.42), Vector3(-0.32, 0.19, 4.85), cardboard_mat)
	restock_box_fridge = AssetFactory.make_box_collider(self, Vector3(0.48, 0.38, 0.42), Vector3(2.95, 0.19, 0.85), cardboard_mat, false)
	restock_box_fridge.visible = false

	# Breaker Panel (MCB) on backroom right wall
	var breaker := MeshInstance3D.new()
	var brm := BoxMesh.new()
	brm.size = Vector3(0.12, 0.62, 0.48)
	breaker.mesh = brm
	breaker.material_override = AssetFactory.make_pbr_material("breaker_panel", Vector3.ONE, 0.5, 0.35)
	breaker.position = Vector3(4.84, 1.65, 4.4)
	add_child(breaker)

	# Paint bucket propping the broken rear door
	rear_bucket_node = AssetFactory.make_box_collider(self, Vector3(0.32, 0.38, 0.32), Vector3(2.85, 0.19, 5.62), AssetFactory.make_solid_material(Color(0.75, 0.74, 0.70), 0.5), false)


func _build_exterior_and_rain() -> void:
	var asphalt_mat := AssetFactory.make_pbr_material("wet_asphalt", Vector3(6.0, 5.0, 1.0), 0.25, 0.15)
	# Wet exterior road & parking lot (Z = -6 to -26) + back alley (Z = +6 to +15)
	AssetFactory.make_box_collider(self, Vector3(34.0, 0.2, 22.0), Vector3(0.0, -0.14, -17.0), asphalt_mat, true, false)
	AssetFactory.make_box_collider(self, Vector3(14.0, 0.2, 10.0), Vector3(1.5, -0.14, 11.0), asphalt_mat, true, false)
	# Invisible outdoor boundary walls so player stays in parking lot
	AssetFactory.make_box_collider(self, Vector3(18.0, 4.0, 0.4), Vector3(0.0, 2.0, -14.8), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.4, 4.0, 10.0), Vector3(-8.5, 2.0, -10.5), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.4, 4.0, 10.0), Vector3(8.5, 2.0, -10.5), null, true, false)

	# Storefront Canopy & Glowing Neon "JAYA MART 24 JAM" Sign facing outward (-Z)!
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
	# Dark backing box behind neon sign
	AssetFactory.make_box_collider(self, Vector3(6.8, 1.25, 0.22), Vector3(0.0, 3.72, -8.58), canopy_mat, false)

	# Outdoor PSX Props: Canopy Hanging Lamps, Trash Can, Dumpster & Bags, Roadside Pine Trees
	for lx in [-2.6, 2.6]:
		var lamp := AssetFactory.spawn_psx_prop("lamp_street.glb", 0.9)
		lamp.position = Vector3(lx, 2.94, -7.45)
		add_child(lamp)

	var front_trash := AssetFactory.spawn_psx_prop("trash_can.glb", 1.15)
	front_trash.position = Vector3(-4.55, 0.0, -6.75)
	add_child(front_trash)
	AssetFactory.add_contact_shadow(self, 0.72, 0.72, Vector3(-4.55, 0.0, -6.75))

	dumpster_node = AssetFactory.make_box_collider(self, Vector3(1.25, 1.05, 0.88), Vector3(-6.2, 0.525, -8.4), AssetFactory.make_psx_texture_material(AssetFactory.PSX_TEX_DIR + "Trash_01.jpg", Vector3.ONE, 0.78))
	AssetFactory.add_contact_shadow(self, 1.5, 1.1, Vector3(-6.2, 0.0, -8.4))
	var psx_tbag := AssetFactory.spawn_psx_prop("trash_bag.glb", 1.05)
	psx_tbag.position = Vector3(-5.35, 0.49, -8.45)
	add_child(psx_tbag)
	var psx_tbox := AssetFactory.spawn_psx_prop("trash_box.glb", 0.95)
	psx_tbox.position = Vector3(3.95, 0.0, 7.65)
	psx_tbox.rotation_degrees.y = 22.0
	add_child(psx_tbox)

	# Roadside dark PSX pine tree silhouettes around Jaya Mart (lightweight A_LOD2)
	for tree_cfg in [
		[Vector3(-12.2, 0.0, -13.5), 0.42, 15.0],
		[Vector3(-10.8, 0.0, -4.2), 0.38, 120.0],
		[Vector3(11.6, 0.0, -12.8), 0.45, -45.0],
		[Vector3(12.4, 0.0, -3.5), 0.40, 80.0],
		[Vector3(-7.8, 0.0, 12.2), 0.42, 200.0],
		[Vector3(7.6, 0.0, 12.6), 0.44, -110.0],
	]:
		var tree := AssetFactory.spawn_psx_prop("tree_pine.glb", float(tree_cfg[1]), "A_LOD2")
		tree.position = tree_cfg[0]
		tree.rotation_degrees.y = float(tree_cfg[2])
		add_child(tree)

	cigarette_clue_node = AssetFactory.make_box_collider(self, Vector3(0.14, 0.03, 0.08), Vector3(-5.1, 0.02, -7.2), AssetFactory.make_solid_material(Color(0.96, 0.36, 0.12), 0.3, 0.0, 2.2), false)
	cigarette_clue_node.visible = false

	# Pale full moon directional moonlight (sky dome already renders starry PSX_NIGHTSKY.hdr!)
	moon_mesh = MeshInstance3D.new()
	moon_mesh.visible = false
	add_child(moon_mesh)

	moon_light = DirectionalLight3D.new()
	moon_light.rotation_degrees = Vector3(-34.0, -18.0, 0.0)
	moon_light.light_color = Color(0.62, 0.72, 0.88)
	moon_light.light_energy = 0.24
	add_child(moon_light)

	# Intruder's dark matic scooter parked ominously outside (hidden until Act 2!)
	scooter_node = AssetFactory.spawn_glb("scooter.glb")
	scooter_node.position = Vector3(3.2, 0.0, -9.8)
	scooter_node.rotation_degrees.y = -32.0
	scooter_node.visible = false
	AssetFactory.add_contact_shadow(scooter_node, 1.2, 1.8)
	add_child(scooter_node)

	# Police Patrol Car (arrives at end of Act 5!)
	police_car_node = AssetFactory.spawn_glb("police_car.glb")
	police_car_node.position = Vector3(-1.4, 0.0, -13.2)
	police_car_node.rotation_degrees.y = 74.0
	police_car_node.visible = false
	AssetFactory.add_contact_shadow(police_car_node, 2.2, 4.5)
	add_child(police_car_node)

	# STRICTLY EXTERIOR-ONLY 3D Rain Particles (front parking lot z<-9.4 & rear alley z>8.4).
	# Zero overlap with the building roof (z in [-6..6]) or front canopy (z in [-8.7..-6]) so rain NEVER penetrates indoors!
	rain_emitters.clear()
	var rain_zones := [
		[Vector3(0.0, 6.4, -14.0), Vector3(11.5, 0.3, 4.4), 520],  # Front lot strictly outside canopy!
		[Vector3(1.5, 6.4, 11.4), Vector3(6.8, 0.3, 2.6), 220],    # Rear alley strictly behind back wall!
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
		# Pure vertical downward fall -> zero lateral drift through walls or windows!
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
	# Cool greenish fluorescent ceiling lights inside store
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
		l.light_energy = 1.65
		l.omni_range = 8.2
		l.shadow_enabled = (p == light_positions[0] or p == light_positions[1])
		add_child(l)
		ceiling_lights.append(l)

	# Dimmer warm backroom bulb
	backroom_light = OmniLight3D.new()
	backroom_light.position = Vector3(0.0, 2.82, 4.1)
	backroom_light.light_color = Color(0.95, 0.86, 0.68)
	backroom_light.light_energy = 1.25
	backroom_light.omni_range = 7.5
	add_child(backroom_light)

	# Glowing fridge interior light (stays faintly flickering during blackout!)
	fridge_light = OmniLight3D.new()
	fridge_light.position = Vector3(3.15, 1.45, 0.92)
	fridge_light.light_color = Color(0.72, 0.90, 1.0)
	fridge_light.light_energy = 1.15
	fridge_light.omni_range = 5.4
	add_child(fridge_light)

	# Red emergency exit glow above front door (active during blackout!)
	emergency_light = OmniLight3D.new()
	emergency_light.position = Vector3(0.0, 2.65, -5.55)
	emergency_light.light_color = Color(0.98, 0.16, 0.14)
	emergency_light.light_energy = 0.28
	emergency_light.omni_range = 6.5
	add_child(emergency_light)

	# Warm amber Indonesian sodium streetlamp outside parking lot
	street_light = OmniLight3D.new()
	street_light.position = Vector3(2.8, 5.2, -10.8)
	street_light.light_color = Color(1.0, 0.74, 0.38)
	street_light.light_energy = 3.2
	street_light.omni_range = 16.5
	add_child(street_light)

	# Occasional stormy midnight lightning flash
	lightning_light = DirectionalLight3D.new()
	lightning_light.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	lightning_light.light_color = Color(0.78, 0.88, 1.0)
	lightning_light.light_energy = 0.0
	add_child(lightning_light)

	# Police patrol flashing red & blue lights
	police_blue = OmniLight3D.new()
	police_blue.position = Vector3(-0.9, 1.75, -12.6)
	police_blue.light_color = Color(0.12, 0.42, 1.0)
	police_blue.light_energy = 0.0
	police_blue.omni_range = 24.0
	add_child(police_blue)

	police_red = OmniLight3D.new()
	police_red.position = Vector3(-1.9, 1.75, -12.6)
	police_red.light_color = Color(1.0, 0.12, 0.14)
	police_red.light_energy = 0.0
	police_red.omni_range = 24.0
	add_child(police_red)


func _build_cctv_cameras() -> void:
	# 4 live 3D SubViewport CCTV feeds!
	var configs := [
		[Vector3(-3.8, 2.85, -6.4), Vector3(2.5, 0.5, -10.2)],   # CAM 1: Parking Lot & Scooter
		[Vector3(-0.8, 2.85, -0.4), Vector3(-3.2, 1.1, -2.5)],   # CAM 2: Cashier Counter
		[Vector3(4.5, 2.85, -5.2), Vector3(1.2, 1.0, 0.8)],      # CAM 3: Store Aisles
		[Vector3(1.4, 2.75, 9.2), Vector3(2.8, 1.45, 6.2)],      # CAM 4: Dark Rear Alley
	]
	for cfg in configs:
		var vp := SubViewport.new()
		vp.size = Vector2i(320, 200)
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 72.0
		vp.add_child(cam)
		cam.global_position = cfg[0]
		cam.look_at(cfg[1], Vector3.UP)
		cctv_viewports.append(vp)
		cctv_textures.append(vp.get_texture())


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
	match weather:
		"clear_night":
			for rp in rain_emitters:
				rp.emitting = false
			glass_mat.set_shader_parameter("rain_amount", 0.0)
			moon_light.light_energy = 0.24
			world_env.environment.background_energy_multiplier = 0.72
			world_env.environment.fog_light_color = Color(0.030, 0.044, 0.066)
			world_env.environment.fog_density = 0.022
			world_env.environment.fog_sky_affect = 0.25
		"foggy_wind":
			for rp in rain_emitters:
				rp.emitting = false
			glass_mat.set_shader_parameter("rain_amount", 0.0)
			moon_light.light_energy = 0.14
			world_env.environment.background_energy_multiplier = 0.45
			world_env.environment.fog_light_color = Color(0.056, 0.068, 0.076)
			world_env.environment.fog_density = 0.058
			world_env.environment.fog_sky_affect = 0.65
		"drizzle":
			for rp in rain_emitters:
				rp.emitting = true
				rp.amount_ratio = 0.30
			glass_mat.set_shader_parameter("rain_amount", 0.42)
			moon_light.light_energy = 0.06
			world_env.environment.background_energy_multiplier = 0.22
			world_env.environment.fog_light_color = Color(0.036, 0.046, 0.058)
			world_env.environment.fog_density = 0.048
			world_env.environment.fog_sky_affect = 0.85
		"storm":
			for rp in rain_emitters:
				rp.emitting = true
				rp.amount_ratio = 1.0
			glass_mat.set_shader_parameter("rain_amount", 0.95)
			moon_light.light_energy = 0.0
			world_env.environment.background_energy_multiplier = 0.10
			world_env.environment.fog_light_color = Color(0.024, 0.032, 0.044)
			world_env.environment.fog_density = 0.064
			world_env.environment.fog_sky_affect = 0.95


func set_power_on(on: bool) -> void:
	for i in range(ceiling_lights.size()):
		ceiling_lights[i].light_energy = 1.65 if on else 0.0
		ceiling_mats[i].emission_energy_multiplier = 1.9 if on else 0.0
	backroom_light.light_energy = 1.25 if on else 0.0
	fridge_light.light_energy = 1.15 if on else 0.28
	emergency_light.light_energy = 0.25 if on else 1.45
	world_env.environment.ambient_light_energy = 0.36 if on else 0.06
	if not on:
		world_env.environment.fog_density = 0.088


func update_environment(delta: float, power_on: bool, flicker_active: bool, police_active: bool) -> void:
	# Smooth spring-damped door swings (zero instant snap!)
	front_door_pivot.rotation_degrees.y = lerpf(front_door_pivot.rotation_degrees.y, _front_target_deg, minf(1.0, delta * 6.5))
	backroom_door_pivot.rotation_degrees.y = lerpf(backroom_door_pivot.rotation_degrees.y, _backroom_target_deg, minf(1.0, delta * 6.5))
	rear_door_pivot.rotation_degrees.y = lerpf(rear_door_pivot.rotation_degrees.y, _rear_target_deg, minf(1.0, delta * 5.0))

	# Creepy fluorescent flicker on aisle 2
	if power_on and flicker_active:
		_flicker_timer -= delta
		if _flicker_timer <= 0.0:
			_flicker_timer = randf_range(0.05, 0.24)
			var dim := randf() < 0.38
			ceiling_lights[1].light_energy = 0.25 if dim else 1.65
			ceiling_mats[1].emission_energy_multiplier = 0.35 if dim else 1.9
	elif not power_on:
		fridge_light.light_energy = 0.24 + sin(Time.get_ticks_msec() * 0.014) * 0.08

	# Storm lightning ONLY during storm weather (never in clear night!)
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

	# Police red/blue rotator sweep
	if police_active:
		_police_phase += delta * 11.0
		var blue_on := sin(_police_phase) > 0.0
		police_blue.light_energy = 8.5 if blue_on else 0.4
		police_red.light_energy = 0.4 if blue_on else 8.5
	else:
		police_blue.light_energy = 0.0
		police_red.light_energy = 0.0
