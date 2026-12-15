class_name KostWorld
extends Node3D

var world_env: WorldEnvironment
var room_light: OmniLight3D
var desk_lamp: OmniLight3D
var bath_light: OmniLight3D
var corridor_light_1: OmniLight3D
var corridor_light_2: OmniLight3D
var balcony_street_light: OmniLight3D
var rescue_light: OmniLight3D

# Smooth doors
var room_door_pivot: Node3D
var bath_door_pivot: Node3D
var balcony_door_pivot: Node3D
var _room_door_deg := 0.0
var _bath_door_deg := 0.0
var _balcony_door_deg := 0.0

# Gameplay & mystery investigation props
var laptop_node: Node3D
var coffee_mug_node: Node3D
var food_hallway_node: Node3D
var food_desk_node: Node3D
var envelope_desk_node: Node3D
var under_door_note_node: Node3D
var chain_lock_mesh: MeshInstance3D
var vent_window_node: Node3D
var balcony_shadow_node: Node3D
var wardrobe_node: Node3D
var bed_node: Node3D
var ceiling_fan_node: Node3D
var moon_dir: DirectionalLight3D

# Live 3D Peephole SubViewport camera looking down the creepy corridor
var peephole_vp: SubViewport
var peephole_texture: ViewportTexture
var peephole_cam: Camera3D

var hiding_spots: Array[Dictionary] = []
var _flicker_timer := 0.0


func _ready() -> void:
	_build_environment()
	_build_architecture()
	_build_props()
	_build_lighting()
	_build_peephole()
	_setup_hiding_spots()


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = AssetFactory.make_psx_night_sky()
	env.background_energy_multiplier = 0.78
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.11, 0.12, 0.16)
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.10
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.85
	env.glow_bloom = 0.16
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.03, 0.038, 0.052)
	env.fog_density = 0.032
	env.fog_sky_affect = 0.25
	world_env.environment = env
	add_child(world_env)


func _build_architecture() -> void:
	var wood_floor := AssetFactory.make_pbr_material("kost_floor_wood", Vector3(4.5, 4.5, 1.0), 0.48, 0.06)
	var tile_floor := AssetFactory.make_pbr_material("floor_tile", Vector3(3.5, 3.5, 1.0), 0.42, 0.08)
	var wall_mat := AssetFactory.make_pbr_material("kost_wall", Vector3(3.0, 1.0, 1.0), 0.90)
	var ceil_mat := AssetFactory.make_pbr_material("ceiling_grid", Vector3(4.0, 4.0, 1.0), 0.95)
	var door_mat := AssetFactory.make_pbr_material("kost_wood_door", Vector3.ONE, 0.58, 0.06)
	var dark_wood := AssetFactory.make_solid_material(Color(0.20, 0.14, 0.10), 0.65)
	# Clear dry glass door to balcony (zero rain!)
	var glass_mat := ShaderMaterial.new()
	glass_mat.shader = load("res://shaders/rain_glass.gdshader")
	glass_mat.set_shader_parameter("rain_amount", 0.0)

	# Room 304 floor (X in [-3..3], Z in [-2.5..2.5]) + Bathroom (X in [3..5.2], Z in [-0.2..2.5])
	AssetFactory.make_box_collider(self, Vector3(6.2, 0.2, 5.2), Vector3(0.0, -0.1, 0.0), wood_floor, true, false)
	AssetFactory.make_box_collider(self, Vector3(2.4, 0.2, 2.9), Vector3(4.1, -0.1, 1.15), tile_floor, true, false)
	# Corridor 301-304 outside room door (Z in [2.5..4.7], X in [-7.5..5.2])
	AssetFactory.make_box_collider(self, Vector3(13.0, 0.2, 2.4), Vector3(-1.1, -0.1, 3.6), tile_floor, true, false)
	# Outdoor Balcony (Z in [-4.5..-2.5], X in [-3..3])
	AssetFactory.make_box_collider(self, Vector3(6.2, 0.2, 2.2), Vector3(0.0, -0.12, -3.5), tile_floor, true, false)

	# Ceiling across Room + Bath + Corridor
	AssetFactory.make_box_collider(self, Vector3(13.2, 0.16, 7.6), Vector3(-1.0, 2.95, 1.1), ceil_mat, true, false)

	# Room 304 Walls
	# Left wall (X = -3.0)
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 5.1), Vector3(-3.0, 1.5, 0.0), wall_mat)
	# Right wall (X = +3.0) with bathroom doorway at Z in [0.55..1.55]
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 3.1), Vector3(3.0, 1.5, -1.0), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 1.05), Vector3(3.0, 1.5, 2.05), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(0.18, 0.82, 1.1), Vector3(3.0, 2.58, 1.05), wall_mat)
	# Bathroom outer walls
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 2.8), Vector3(5.2, 1.5, 1.15), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(2.3, 3.0, 0.18), Vector3(4.1, 1.5, -0.2), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(2.3, 3.0, 0.18), Vector3(4.1, 1.5, 2.5), wall_mat)

	# South wall separating Room 304 & Corridor at Z = +2.5 (Room Door at X in [0.6..1.7])
	AssetFactory.make_box_collider(self, Vector3(3.65, 3.0, 0.18), Vector3(-1.2, 1.5, 2.5), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(1.35, 3.0, 0.18), Vector3(2.35, 1.5, 2.5), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(1.2, 0.82, 0.18), Vector3(1.15, 2.58, 2.5), wall_mat)

	# Corridor outer walls
	AssetFactory.make_box_collider(self, Vector3(13.0, 3.0, 0.18), Vector3(-1.1, 1.5, 4.7), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 2.3), Vector3(-7.5, 1.5, 3.6), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(0.18, 3.0, 2.3), Vector3(5.2, 1.5, 3.6), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(4.6, 3.0, 0.18), Vector3(-5.25, 1.5, 2.5), wall_mat)

	# North Balcony glass wall at Z = -2.5 (door gap at X in [-0.55..0.55])
	AssetFactory.make_box_collider(self, Vector3(2.5, 3.0, 0.16), Vector3(-1.75, 1.5, -2.5), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(2.5, 3.0, 0.16), Vector3(1.75, 1.5, -2.5), wall_mat)
	AssetFactory.make_box_collider(self, Vector3(1.2, 0.8, 0.16), Vector3(0.0, 2.6, -2.5), wall_mat)
	# Open-slat realistic iron/wood Balcony Railing at Z = -4.45 (invisible solid collider + sleek posts & top rail!)
	var rail_metal := AssetFactory.make_solid_material(Color(0.14, 0.15, 0.17), 0.45, 0.62)
	AssetFactory.make_box_collider(self, Vector3(6.2, 1.15, 0.14), Vector3(0.0, 0.58, -4.45), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.14, 1.15, 2.0), Vector3(-3.0, 0.58, -3.5), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.14, 1.15, 2.0), Vector3(3.0, 0.58, -3.5), null, true, false)
	# Top & bottom horizontal rails
	AssetFactory.make_box_collider(self, Vector3(6.16, 0.06, 0.08), Vector3(0.0, 1.06, -4.45), dark_wood, false)
	AssetFactory.make_box_collider(self, Vector3(6.16, 0.05, 0.06), Vector3(0.0, 0.14, -4.45), rail_metal, false)
	AssetFactory.make_box_collider(self, Vector3(0.08, 0.06, 1.98), Vector3(-3.0, 1.06, -3.5), dark_wood, false)
	AssetFactory.make_box_collider(self, Vector3(0.08, 0.06, 1.98), Vector3(3.0, 1.06, -3.5), dark_wood, false)
	# Vertical balusters along front & sides
	for bx in [-2.95, -2.35, -1.75, -1.15, -0.55, 0.05, 0.65, 1.25, 1.85, 2.45, 2.95]:
		AssetFactory.make_box_collider(self, Vector3(0.035, 0.94, 0.035), Vector3(bx, 0.59, -4.45), rail_metal, false)
	for bz in [-4.05, -3.55, -3.05]:
		AssetFactory.make_box_collider(self, Vector3(0.035, 0.94, 0.035), Vector3(-3.0, 0.59, bz), rail_metal, false)
		AssetFactory.make_box_collider(self, Vector3(0.035, 0.94, 0.035), Vector3(3.0, 0.59, bz), rail_metal, false)

	# Architectural Trim & Thick Doorframes across Room 304 + Corridor!
	AssetFactory.add_room_trim(self, -3.0, 3.0, -2.5, 2.5, 2.90)
	AssetFactory.add_door_frame(self, Vector3(1.15, 0.0, 2.5), 1.10, 2.20, false)
	AssetFactory.add_door_frame(self, Vector3(3.0, 0.0, 1.05), 0.98, 2.15, true)
	AssetFactory.add_door_frame(self, Vector3(0.0, 0.0, -2.5), 1.08, 2.20, false)
	# Corridor ceiling fluorescent fixture housings
	var fluor_mat := AssetFactory.make_solid_material(Color(0.92, 0.96, 0.90), 0.3, 0.0, 1.1)
	for flx in [1.1, -4.8]:
		AssetFactory.make_box_collider(self, Vector3(1.15, 0.06, 0.18), Vector3(flx, 2.86, 3.6), fluor_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.65, 0.05, 0.16), Vector3(4.1, 2.86, 1.15), fluor_mat, false)

	# Smooth-pivoting Doors
	room_door_pivot = _make_door(Vector3(0.62, 0.0, 2.5), 1.06, 2.18, door_mat, dark_wood)
	chain_lock_mesh = MeshInstance3D.new()
	var clm := BoxMesh.new()
	clm.size = Vector3(0.22, 0.05, 0.06)
	chain_lock_mesh.mesh = clm
	chain_lock_mesh.position = Vector3(0.86, 1.32, -0.05)
	chain_lock_mesh.material_override = AssetFactory.make_solid_material(Color(0.65, 0.68, 0.70), 0.35, 0.7)
	room_door_pivot.add_child(chain_lock_mesh)
	bath_door_pivot = _make_door(Vector3(3.0, 0.0, 0.58), 0.94, 2.12, dark_wood, dark_wood, true)
	balcony_door_pivot = _make_door(Vector3(-0.52, 0.0, -2.5), 1.04, 2.18, glass_mat, dark_wood)


func _make_door(hinge_pos: Vector3, width: float, height: float, panel_mat: Material, frame_mat: Material, along_z := false) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = hinge_pos
	add_child(pivot)
	var body := StaticBody3D.new()
	if along_z:
		body.position = Vector3(0.0, height * 0.5, width * 0.5)
	else:
		body.position = Vector3(width * 0.5, height * 0.5, 0.0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, height, width) if along_z else Vector3(width, height, 0.06)
	mi.mesh = bm
	mi.material_override = panel_mat
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = bm.size
	col.shape = cs
	body.add_child(col)
	var handle := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.04
	handle.mesh = hm
	handle.material_override = frame_mat
	handle.position = Vector3(0.0, -0.08, width * 0.36) if along_z else Vector3(width * 0.36, -0.08, 0.0)
	body.add_child(handle)
	pivot.add_child(body)
	return pivot


func _build_props() -> void:
	var wood_mat := AssetFactory.make_solid_material(Color(0.24, 0.16, 0.11), 0.68)
	var bed_sheet := AssetFactory.make_solid_material(Color(0.22, 0.28, 0.36), 0.90)
	var pillow_mat := AssetFactory.make_solid_material(Color(0.82, 0.80, 0.76), 0.92)
	var metal_mat := AssetFactory.make_solid_material(Color(0.18, 0.20, 0.22), 0.35, 0.6)

	# Realistic Indonesian Wooden Bed with Headboard Flush Against West Wall (ZERO overlap with drawer/TV!)
	bed_node = AssetFactory.spawn_f2f("props/f2f_real_bed.glb", 0.96)
	bed_node.position = Vector3(-1.86, 0.0, -1.68)
	bed_node.rotation_degrees.y = -90.0
	add_child(bed_node)
	AssetFactory.add_mesh_bounds_collider(self, bed_node, 0.06)

	# Lived-In Floor Rug (flush on floor, zero floating!), Entrance Mat, Photorealistic Wall Clock & Flush Fuse Box!
	var carpet := AssetFactory.spawn_f2f("interior/f2f_real_rug.glb", 1.12)
	carpet.position = Vector3(-0.1, 0.002, 0.15)
	add_child(carpet)

	var mat_in := AssetFactory.spawn_f2f("interior/f2f_real_doormat.glb", 1.05)
	mat_in.position = Vector3(1.15, 0.002, 1.98)
	add_child(mat_in)

	var clock := AssetFactory.spawn_f2f("props/ph_wall_clock.glb", 1.0)
	clock.position = Vector3(2.90, 1.98, -1.25)
	clock.rotation_degrees.y = -90.0
	add_child(clock)

	# Fuse box flush on South interior wall (front facing -Z into Room 304, compensating PropRoot -0.177 offset!)
	var kost_fuse := AssetFactory.spawn_f2f("props/ph_power_box_01.glb", 0.72)
	kost_fuse.position = Vector3(2.15, 1.24, 2.24)
	kost_fuse.rotation_degrees.y = 180.0
	add_child(kost_fuse)

	# Rotating Ceiling Fan centered cleanly on Room 304 ceiling (no hanging cage colliding with fan blades!)
	ceiling_fan_node = AssetFactory.spawn_f2f("props/ph_ceiling_fan.glb", 1.0)
	ceiling_fan_node.position = Vector3(0.0, 2.86, 0.0)
	add_child(ceiling_fan_node)

	var sw_room := AssetFactory.spawn_f2f("props/f2f_light_switch.glb", 1.15)
	sw_room.position = Vector3(0.32, 1.32, 2.40)
	add_child(sw_room)
	var sw_bath := AssetFactory.spawn_f2f("props/f2f_light_switch.glb", 1.15)
	sw_bath.position = Vector3(2.90, 1.32, 0.25)
	sw_bath.rotation_degrees.y = -90.0
	add_child(sw_bath)

	var kost_cal := MeshInstance3D.new()
	var kc_q := QuadMesh.new()
	kc_q.size = Vector2(0.40, 0.54)
	kost_cal.mesh = kc_q
	kost_cal.position = Vector3(2.89, 1.56, -0.55)
	kost_cal.rotation_degrees.y = -90.0
	kost_cal.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/indo_calendar_2026.png", Vector3.ONE, 0.78)
	add_child(kost_cal)

	var kost_poster := MeshInstance3D.new()
	var kp_q := QuadMesh.new()
	kp_q.size = Vector2(0.44, 0.58)
	kost_poster.mesh = kp_q
	kost_poster.position = Vector3(-0.35, 1.62, 2.39)
	kost_poster.rotation_degrees.y = 180.0
	kost_poster.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/kost_rules_poster.png", Vector3.ONE, 0.80)
	add_child(kost_poster)

	var kost_gallon := AssetFactory.spawn_f2f("props/ph_plastic_bottle_gallon.glb", 1.0)
	kost_gallon.position = Vector3(2.42, 0.0, 1.98)
	add_child(kost_gallon)
	AssetFactory.add_mesh_bounds_collider(self, kost_gallon, 0.04)
	var kost_cleaner := AssetFactory.spawn_f2f("props/ph_all_purpose_cleaner.glb", 1.0)
	kost_cleaner.position = Vector3(4.65, 0.0, 0.92)
	add_child(kost_cleaner)
	var kost_cbox := AssetFactory.spawn_f2f("props/ph_cardboard_box_01.glb", 0.95)
	kost_cbox.position = Vector3(-1.45, 0.0, 2.02)
	kost_cbox.rotation_degrees.y = -14.0
	add_child(kost_cbox)
	AssetFactory.add_mesh_bounds_collider(self, kost_cbox, 0.04)

	# Wooden Wardrobe with Double-Door Trim & Brass Handles (Spot A) + Real Poly Haven Drawer & CRT TV!
	var ward_wood := AssetFactory.make_pbr_material("kost_wood_door", Vector3.ONE, 0.58)
	var ward_trim := AssetFactory.make_solid_material(Color(0.16, 0.11, 0.075), 0.55)
	var brass_mat := AssetFactory.make_solid_material(Color(0.76, 0.62, 0.30), 0.28, 0.78)
	wardrobe_node = AssetFactory.make_box_collider(self, Vector3(0.76, 2.02, 1.15), Vector3(-2.48, 1.01, 1.48), ward_wood)
	AssetFactory.make_box_collider(self, Vector3(0.80, 0.08, 1.22), Vector3(-2.48, 2.04, 1.48), ward_trim, false)
	AssetFactory.make_box_collider(self, Vector3(0.03, 1.92, 0.03), Vector3(-2.09, 1.01, 1.48), ward_trim, false)
	for hz in [1.38, 1.58]:
		AssetFactory.make_box_collider(self, Vector3(0.04, 0.14, 0.025), Vector3(-2.08, 1.06, hz), brass_mat, false)
	AssetFactory.add_contact_shadow(self, 1.05, 1.45, Vector3(-2.48, 0.0, 1.48))
	var drawer_k := AssetFactory.spawn_f2f("props/ph_vintage_wooden_drawer_01.glb", 0.86)
	drawer_k.position = Vector3(-2.52, 0.0, 0.20)
	drawer_k.rotation_degrees.y = 90.0
	add_child(drawer_k)
	AssetFactory.add_mesh_bounds_collider(self, drawer_k, 0.04)
	var tv := AssetFactory.spawn_f2f("props/ph_television_02.glb", 0.92)
	tv.position = Vector3(-2.50, 0.99, 0.20)
	tv.rotation_degrees.y = 90.0
	add_child(tv)
	var kost_alarm := AssetFactory.spawn_f2f("props/ph_alarm_clock_01.glb", 1.05)
	kost_alarm.position = Vector3(2.60, 0.78, -0.62)
	kost_alarm.rotation_degrees.y = -75.0
	add_child(kost_alarm)
	var kost_kettle := AssetFactory.spawn_f2f("props/ph_vintage_electric_kettle.glb", 0.92)
	kost_kettle.position = Vector3(2.58, 0.78, -1.52)
	kost_kettle.rotation_degrees.y = -110.0
	add_child(kost_kettle)
	var kost_cigs := AssetFactory.spawn_f2f("props/ph_cigarette_pack.glb", 1.15)
	kost_cigs.position = Vector3(2.26, 0.78, -0.82)
	kost_cigs.rotation_degrees.y = 35.0
	add_child(kost_cigs)
	var kost_trash := AssetFactory.spawn_f2f("props/ph_trashbag.glb", 0.72)
	kost_trash.position = Vector3(1.62, 0.0, -2.14)
	add_child(kost_trash)
	AssetFactory.add_mesh_bounds_collider(self, kost_trash, 0.03)

	# Realistic Multi-Part Wooden Study Desk (Textured tabletop + 4 legs + side drawer cabinet — NOT a solid brown cube!)
	var desk_wood := AssetFactory.make_pbr_material("kost_floor_wood", Vector3(2.0, 2.0, 1.0), 0.50, 0.05)
	AssetFactory.make_box_collider(self, Vector3(0.75, 0.78, 1.45), Vector3(2.45, 0.39, -1.25), null, true, false)
	AssetFactory.make_box_collider(self, Vector3(0.76, 0.055, 1.46), Vector3(2.45, 0.752, -1.25), desk_wood, false)
	AssetFactory.make_box_collider(self, Vector3(0.70, 0.72, 0.44), Vector3(2.45, 0.36, -1.73), ward_wood, false)
	for dy in [0.58, 0.38, 0.18]:
		AssetFactory.make_box_collider(self, Vector3(0.03, 0.02, 0.12), Vector3(2.09, dy, -1.73), brass_mat, false)
	for lx in [2.12, 2.78]:
		AssetFactory.make_box_collider(self, Vector3(0.055, 0.73, 0.055), Vector3(lx, 0.365, -0.56), ward_trim, false)
	AssetFactory.add_contact_shadow(self, 1.0, 1.7, Vector3(2.45, 0.0, -1.25))

	laptop_node = AssetFactory.make_box_collider(self, Vector3(0.32, 0.026, 0.44), Vector3(2.42, 0.793, -1.15), metal_mat, false)
	# Keyboard top plate
	var kb_quad := MeshInstance3D.new()
	var kb_qm := QuadMesh.new()
	kb_qm.size = Vector2(0.40, 0.28)
	kb_quad.mesh = kb_qm
	kb_quad.rotation_degrees = Vector3(-90.0, -90.0, 0.0)
	kb_quad.position = Vector3(-0.005, 0.015, 0.0)
	kb_quad.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/laptop_keyboard.png", Vector3.ONE, 0.68)
	laptop_node.add_child(kb_quad)

	# Dark lid bezel angled nicely toward the room (-X)
	var lid_pivot := Node3D.new()
	lid_pivot.position = Vector3(0.15, 0.012, 0.0)
	lid_pivot.rotation_degrees.z = -15.0
	laptop_node.add_child(lid_pivot)

	var bezel := MeshInstance3D.new()
	var bzm := BoxMesh.new()
	bzm.size = Vector3(0.018, 0.28, 0.44)
	bezel.mesh = bzm
	bezel.position = Vector3(0.0, 0.14, 0.0)
	bezel.material_override = AssetFactory.make_solid_material(Color(0.08, 0.09, 0.11), 0.38, 0.45)
	lid_pivot.add_child(bezel)

	# Crisp Indonesian Thesis + WhatsApp Web Screen Quad facing -X (into Room 304!)
	var screen_quad := MeshInstance3D.new()
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.405, 0.245)
	screen_quad.mesh = sqm
	screen_quad.position = Vector3(-0.011, 0.142, 0.0)
	screen_quad.rotation_degrees.y = -90.0
	screen_quad.material_override = AssetFactory.make_psx_texture_material(
		"res://assets/textures/laptop_screen_ui.png",
		Vector3.ONE, 0.22, 0.04, 0.82, Color(0.92, 0.96, 1.0)
	)
	lid_pivot.add_child(screen_quad)

	# Lived-In Desk Clutter: Study Chair, Glowing Banker Lamp, Leaning Books, Backpack & Wastebasket!
	var chair := AssetFactory.spawn_f2f("interior/od_chair.glb", 1.0)
	chair.position = Vector3(1.80, 0.0, -1.12)
	chair.rotation_degrees.y = 96.0
	add_child(chair)
	AssetFactory.add_mesh_bounds_collider(self, chair, 0.04)

	var desk_blamp := AssetFactory.spawn_f2f("interior/od_banker_lamp.glb", 1.0)
	desk_blamp.position = Vector3(2.48, 0.78, -0.74)
	desk_blamp.rotation_degrees.y = -55.0
	add_child(desk_blamp)

	var desk_books := AssetFactory.spawn_f2f("interior/od_books.glb", 1.0)
	desk_books.position = Vector3(2.60, 0.78, -1.86)
	desk_books.rotation_degrees.y = 22.0
	add_child(desk_books)

	var bag_prop := AssetFactory.spawn_psx_prop("backpack.glb", 1.1)
	bag_prop.position = Vector3(2.38, 0.0, -2.18)
	bag_prop.rotation_degrees.y = 35.0
	add_child(bag_prop)
	AssetFactory.add_mesh_bounds_collider(self, bag_prop, 0.03)
	AssetFactory.add_contact_shadow(self, 0.50, 0.50, Vector3(2.38, 0.0, -2.18))

	var room_trash := AssetFactory.spawn_f2f("interior/od_wastebasket.glb", 1.0)
	room_trash.position = Vector3(2.28, 0.0, -0.34)
	add_child(room_trash)
	AssetFactory.add_mesh_bounds_collider(self, room_trash, 0.03)
	AssetFactory.add_contact_shadow(self, 0.45, 0.45, Vector3(2.28, 0.0, -0.34))

	# Realistic Stoneware Mug, Food Delivery Bundle (Real 3D Bag + Cup Noodle — NOT plain brown box!), & Manila Envelope!
	coffee_mug_node = AssetFactory.spawn_f2f("props/f2f_coffee_mug.glb", 1.15)
	coffee_mug_node.position = Vector3(2.24, 0.78, -1.52)
	add_child(coffee_mug_node)

	food_desk_node = _make_food_delivery_bundle(Vector3(2.26, 0.78, -1.82), -22.0)
	food_desk_node.visible = false
	envelope_desk_node = AssetFactory.spawn_psx_detail("prop_envelope.glb", 1.2)
	envelope_desk_node.position = Vector3(2.26, 0.785, -0.64)
	envelope_desk_node.rotation_degrees.y = -15.0
	envelope_desk_node.visible = false
	add_child(envelope_desk_node)

	# Glossy Porcelain Bathroom Fixtures PROPERLY FACING INTO THE BATHROOM (-X, backs flush against East wall X=5.1!)
	var porcelain_mat := AssetFactory.make_solid_material(Color(0.86, 0.87, 0.85), 0.16, 0.04)
	var toilet := AssetFactory.spawn_psx_world("psx_toilet.glb", 0.95)
	toilet.position = Vector3(4.78, 0.0, 0.42)
	toilet.rotation_degrees.y = 90.0
	_tint_meshes(toilet, porcelain_mat)
	add_child(toilet)
	AssetFactory.add_mesh_bounds_collider(self, toilet, 0.04)
	var sink := AssetFactory.spawn_psx_world("psx_sink.glb", 0.95)
	sink.position = Vector3(4.82, 0.0, 1.88)
	sink.rotation_degrees.y = 90.0
	_tint_meshes(sink, porcelain_mat)
	add_child(sink)
	AssetFactory.add_mesh_bounds_collider(self, sink, 0.04)
	# Bathroom Mirror centered squarely above sink (zero overlap with upper vent window!)
	AssetFactory.make_box_collider(self, Vector3(0.04, 0.64, 0.50), Vector3(5.07, 1.48, 1.88), ward_trim, false)
	AssetFactory.make_box_collider(self, Vector3(0.02, 0.56, 0.42), Vector3(5.05, 1.48, 1.88), AssetFactory.make_solid_material(Color(0.62, 0.70, 0.74), 0.08, 0.88), false)

	# Second eerie paper note slipped under Room 304 door in Act 3 (resting cleanly ON TOP of doormat!)
	under_door_note_node = Node3D.new()
	under_door_note_node.position = Vector3(1.15, 0.024, 1.98)
	under_door_note_node.rotation_degrees.y = 188.0
	var note_mi := MeshInstance3D.new()
	var note_q := QuadMesh.new()
	note_q.size = Vector2(0.28, 0.20)
	note_mi.mesh = note_q
	note_mi.rotation_degrees.x = -90.0
	note_mi.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/under_door_note.png", Vector3.ONE, 0.85, 0.0, 0.16)
	under_door_note_node.add_child(note_mi)
	under_door_note_node.visible = false
	add_child(under_door_note_node)

	# Detailed Framed Frosted-Glass Louver Bathroom Ventilation Window (NOT a plain dark box!)
	vent_window_node = Node3D.new()
	vent_window_node.position = Vector3(5.06, 2.08, 1.15)
	add_child(vent_window_node)
	var vent_glass := AssetFactory.make_solid_material(Color(0.22, 0.28, 0.36), 0.22, 0.10, 0.35)
	AssetFactory.make_box_collider(vent_window_node, Vector3(0.10, 0.05, 0.84), Vector3(0.0, 0.21, 0.0), ward_trim, false)
	AssetFactory.make_box_collider(vent_window_node, Vector3(0.10, 0.05, 0.84), Vector3(0.0, -0.21, 0.0), ward_trim, false)
	AssetFactory.make_box_collider(vent_window_node, Vector3(0.10, 0.46, 0.05), Vector3(0.0, 0.0, -0.40), ward_trim, false)
	AssetFactory.make_box_collider(vent_window_node, Vector3(0.10, 0.46, 0.05), Vector3(0.0, 0.0, 0.40), ward_trim, false)
	for ly in [-0.12, 0.0, 0.12]:
		var slat := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.02, 0.10, 0.74)
		slat.mesh = sm
		slat.position = Vector3(0.0, ly, 0.0)
		slat.rotation_degrees.z = 26.0
		slat.material_override = vent_glass
		vent_window_node.add_child(slat)

	# REAL Kost Lantai 2 Stairwell Exit Door + Illuminated Green "KELUAR / TANGGA LT. 1" Sign at West End of Corridor (X = -7.38)!
	var exit_door_mat := AssetFactory.make_solid_material(Color(0.22, 0.24, 0.26), 0.48, 0.55)
	var exit_glass_mat := AssetFactory.make_solid_material(Color(0.28, 0.34, 0.40), 0.16, 0.20, 0.22)
	var push_bar_mat := AssetFactory.make_solid_material(Color(0.76, 0.78, 0.80), 0.28, 0.82)
	AssetFactory.add_door_frame(self, Vector3(-7.38, 0.0, 3.60), 1.32, 2.22, true)
	AssetFactory.make_box_collider(self, Vector3(0.08, 2.18, 1.26), Vector3(-7.38, 1.09, 3.60), exit_door_mat, false)
	# Frosted stairwell vision glass panes + metal crash/push bar
	AssetFactory.make_box_collider(self, Vector3(0.10, 0.72, 0.38), Vector3(-7.37, 1.62, 3.30), exit_glass_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.10, 0.72, 0.38), Vector3(-7.37, 1.62, 3.90), exit_glass_mat, false)
	AssetFactory.make_box_collider(self, Vector3(0.04, 2.16, 0.03), Vector3(-7.34, 1.09, 3.60), ward_trim, false)
	AssetFactory.make_box_collider(self, Vector3(0.06, 0.06, 0.92), Vector3(-7.32, 1.02, 3.60), push_bar_mat, false)
	# Glowing green "KELUAR EXIT — TANGGA TURUN LANTAI 1" illuminated exit box above door!
	AssetFactory.make_box_collider(self, Vector3(0.08, 0.24, 0.68), Vector3(-7.36, 2.46, 3.60), ward_trim, false)
	var exit_sign := MeshInstance3D.new()
	var es_q := QuadMesh.new()
	es_q.size = Vector2(0.64, 0.20)
	exit_sign.mesh = es_q
	exit_sign.position = Vector3(-7.31, 2.46, 3.60)
	exit_sign.rotation_degrees.y = 90.0
	exit_sign.material_override = AssetFactory.make_psx_texture_material("res://assets/textures/kost_exit_sign.png", Vector3.ONE, 0.3, 0.0, 1.25, Color(0.85, 1.0, 0.88))
	add_child(exit_sign)
	var exit_glow := OmniLight3D.new()
	exit_glow.position = Vector3(-6.95, 2.45, 3.60)
	exit_glow.light_color = Color(0.32, 0.95, 0.52)
	exit_glow.light_energy = 0.65
	exit_glow.omni_range = 3.8
	add_child(exit_glow)

	# Corridor delivery table tucked cleanly along North corridor wall beside Exit Door (NOT blocking the exit!)
	var hall_table := AssetFactory.spawn_f2f("props/ph_coffee_table_01.glb", 0.92)
	hall_table.position = Vector3(-6.15, 0.0, 2.95)
	hall_table.rotation_degrees.y = 0.0
	add_child(hall_table)
	AssetFactory.add_mesh_bounds_collider(self, hall_table, 0.04)
	food_hallway_node = _make_food_delivery_bundle(Vector3(-6.15, 0.42, 2.95), 18.0)
	food_hallway_node.visible = false

	# Corridor Doors + Frames + Brass Handles for neighboring rooms 301, 302, 303
	var door_mat := AssetFactory.make_pbr_material("kost_wood_door", Vector3.ONE, 0.62)
	for rx in [-5.4, -3.2, -1.1]:
		AssetFactory.make_box_collider(self, Vector3(1.0, 2.15, 0.08), Vector3(rx, 1.075, 4.60), door_mat, false)
		AssetFactory.add_door_frame(self, Vector3(rx, 0.0, 4.60), 1.02, 2.16, false)
		AssetFactory.make_box_collider(self, Vector3(0.035, 0.10, 0.05), Vector3(rx + 0.36, 1.04, 4.55), brass_mat, false)

	# 100% DRY MOONLIT SUMMER NIGHT / EVENING REAL NEIGHBORHOOD OUTSIDE BALCONY!
	moon_dir = DirectionalLight3D.new()
	moon_dir.rotation_degrees = Vector3(-28.0, 16.0, 0.0)
	moon_dir.light_color = Color(0.64, 0.74, 0.92)
	moon_dir.light_energy = 0.28
	add_child(moon_dir)

	# DENSE ENCLOSED COURTYARD & NEIGHBORHOOD BELOW 2ND-FLOOR BALCONY (Y = -3.2m)!
	var yard_asphalt := AssetFactory.make_pbr_material("wet_asphalt", Vector3(14.0, 12.0, 1.0), 0.72, 0.04)
	var brick_wall := AssetFactory.make_f2f_material("brick_red.png", Vector3(8.0, 1.5, 1.0), 0.90)
	AssetFactory.make_box_collider(self, Vector3(95.0, 0.2, 75.0), Vector3(0.0, -3.3, -24.0), yard_asphalt, false, false)

	# Kost compound perimeter brick wall with iron gate opening!
	AssetFactory.make_box_collider(self, Vector3(9.5, 2.2, 0.25), Vector3(-7.2, -2.1, -12.6), brick_wall, false)
	AssetFactory.make_box_collider(self, Vector3(9.5, 2.2, 0.25), Vector3(7.2, -2.1, -12.6), brick_wall, false)

	# Raised Sidewalks + Alley Road + Concrete Utility Poles + Real Sagging Overhead Power Wires!
	for sx in [-28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0]:
		var sw1 := AssetFactory.spawn_f2f("city/city_sidewalk.glb", 1.0)
		sw1.position = Vector3(sx, -3.14, -13.6)
		add_child(sw1)
		var sw2 := AssetFactory.spawn_f2f("city/city_sidewalk.glb", 1.0)
		sw2.position = Vector3(sx, -3.14, -22.2)
		add_child(sw2)
	for rx in [-25.0, -15.0, -5.0, 5.0, 15.0, 25.0]:
		var rd := AssetFactory.spawn_psx_world("road_straight.glb", 1.0)
		rd.position = Vector3(rx, -3.22, -17.9)
		rd.rotation_degrees.y = 90.0
		add_child(rd)

	var pole_xs := [-22.0, -8.0, 6.0, 20.0]
	for px in pole_xs:
		var pole := AssetFactory.spawn_f2f("city/pole_concrete.glb", 0.95)
		pole.position = Vector3(px, -3.2, -13.8)
		add_child(pole)
		if px == 6.0:
			var tf := AssetFactory.spawn_f2f("city/pole_transformer.glb", 0.92)
			tf.position = Vector3(px, 3.2, -13.3)
			add_child(tf)
	for i in range(pole_xs.size() - 1):
		for wy in [5.2, 5.8]:
			AssetFactory.add_power_wire(self, Vector3(pole_xs[i], wy, -13.8), Vector3(pole_xs[i + 1], wy, -13.8), 0.52)

	var cobra := AssetFactory.spawn_f2f("city/city_streetlight.glb", 0.85)
	cobra.position = Vector3(-4.5, -3.2, -13.8)
	cobra.rotation_degrees.y = 180.0
	add_child(cobra)

	var street_glow := OmniLight3D.new()
	street_glow.position = Vector3(-3.2, 3.0, -12.6)
	street_glow.light_color = Color(1.0, 0.84, 0.56)
	street_glow.light_energy = 1.6
	street_glow.omni_range = 14.5
	add_child(street_glow)

	# Warm lit neighbor windows across the street for atmospheric night depth
	var win_glow_mat := AssetFactory.make_solid_material(Color(1.0, 0.82, 0.52), 0.25, 0.0, 1.4)
	for wpos in [Vector3(-12.0, 0.8, -24.1), Vector3(8.5, 0.8, -24.1)]:
		AssetFactory.make_box_collider(self, Vector3(0.95, 1.15, 0.06), wpos, win_glow_mat, false)

	# DENSE Neighboring Suburban Houses (city_siding_house) + Commercial Building across the alley!
	for hcfg in [
		[Vector3(-22.0, -3.2, -29.0), 0.0],
		[Vector3(-12.0, -3.2, -29.2), 180.0],
		[Vector3(-2.0, -3.2, -29.0), 0.0],
		[Vector3(8.5, -3.2, -29.2), 180.0],
		[Vector3(18.5, -3.2, -29.0), 0.0],
		[Vector3(-14.5, -3.2, -7.5), 90.0],
		[Vector3(14.5, -3.2, -7.5), -90.0],
	]:
		var house := AssetFactory.spawn_f2f("city/city_siding_house.glb", 1.0)
		house.position = hcfg[0]
		house.rotation_degrees.y = float(hcfg[1])
		add_child(house)

	# Cohesive Parked GGBot Cars & Resident Scooter below!
	var yard_car := AssetFactory.spawn_f2f("vehicles/ggbot_sedan_black.glb", 1.0)
	yard_car.position = Vector3(5.6, -3.2, -10.4)
	yard_car.rotation_degrees.y = 14.0
	add_child(yard_car)
	var street_car := AssetFactory.spawn_f2f("vehicles/ggbot_sedan_blue.glb", 1.0)
	street_car.position = Vector3(-9.5, -3.2, -20.5)
	street_car.rotation_degrees.y = 180.0
	add_child(street_car)
	var yard_moto := AssetFactory.spawn_f2f("vehicles/vespa_scooter.glb", 1.0)
	yard_moto.position = Vector3(-4.2, -3.2, -9.2)
	yard_moto.rotation_degrees.y = -40.0
	add_child(yard_moto)

	var dist_tower := AssetFactory.spawn_psx_world("utility_tower.glb", 0.65)
	dist_tower.position = Vector3(22.0, -3.2, -48.0)
	add_child(dist_tower)

	# Dense Background Pine Treeline closing the entire horizon!
	for tx in [-28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0]:
		var tr := AssetFactory.spawn_psx_prop("tree_pine.glb", 0.52, "A_LOD2")
		tr.position = Vector3(tx, -3.2, -38.5)
		tr.rotation_degrees.y = tx * 14.0
		add_child(tr)
	for side_t in [Vector3(-9.5, -3.2, -11.5), Vector3(9.8, -3.2, -11.2)]:
		var st := AssetFactory.spawn_psx_prop("tree_pine.glb", 0.42, "A_LOD2")
		st.position = side_t
		add_child(st)

	# Distant courtyard dark silhouette seen from balcony in Act 2 (Cohesive Custom Foto-3 Khaki-Cap Intruder!)
	balcony_shadow_node = AssetFactory.spawn_f2f("mixamo/mixamo_stranger.glb", 1.0)
	balcony_shadow_node.position = Vector3(-2.4, -3.2, -11.2)
	balcony_shadow_node.rotation_degrees.y = 18.0
	balcony_shadow_node.visible = false
	add_child(balcony_shadow_node)
	var b_anim := balcony_shadow_node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if b_anim != null:
		var idle_name := "Breathing_Idle" if b_anim.has_animation("Breathing_Idle") else ("Idle" if b_anim.has_animation("Idle") else "")
		if idle_name != "":
			b_anim.get_animation(idle_name).loop_mode = Animation.LOOP_LINEAR
			b_anim.play(idle_name)


func _tint_meshes(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_tint_meshes(c, mat)


func _make_food_delivery_bundle(pos: Vector3, yaw_deg: float) -> Node3D:
	var grp := Node3D.new()
	grp.position = pos
	grp.rotation_degrees.y = yaw_deg
	add_child(grp)
	var bag := AssetFactory.spawn_f2f("props/retro_bag.glb", 0.85)
	bag.position = Vector3(0.0, 0.0, 0.0)
	grp.add_child(bag)
	var noodle := AssetFactory.spawn_f2f("props/sig_noodle.glb", 1.05)
	noodle.position = Vector3(0.16, 0.0, 0.06)
	grp.add_child(noodle)
	var chips := AssetFactory.spawn_f2f("props/sig_chips.glb", 0.85)
	chips.position = Vector3(-0.14, 0.0, 0.08)
	chips.rotation_degrees.y = 28.0
	grp.add_child(chips)
	return grp


func set_time_of_day(tod: String) -> void:
	if tod == "evening":
		world_env.environment.sky = AssetFactory.make_psx_day_sky(0.55)
		world_env.environment.background_energy_multiplier = 0.55
		world_env.environment.ambient_light_color = Color(0.45, 0.34, 0.28)
		world_env.environment.ambient_light_energy = 0.48
		world_env.environment.fog_light_color = Color(0.32, 0.24, 0.22)
		world_env.environment.fog_density = 0.012
		moon_dir.light_color = Color(1.0, 0.72, 0.48)
		moon_dir.light_energy = 0.85
	else:
		world_env.environment.sky = AssetFactory.make_psx_night_sky()
		world_env.environment.background_energy_multiplier = 0.78
		world_env.environment.ambient_light_color = Color(0.11, 0.12, 0.16)
		world_env.environment.ambient_light_energy = 0.32
		world_env.environment.fog_light_color = Color(0.03, 0.038, 0.052)
		world_env.environment.fog_density = 0.022
		moon_dir.light_color = Color(0.64, 0.74, 0.92)
		moon_dir.light_energy = 0.28


func _build_lighting() -> void:
	room_light = OmniLight3D.new()
	room_light.position = Vector3(0.0, 2.75, 0.0)
	room_light.light_color = Color(1.0, 0.91, 0.78)
	room_light.light_energy = 1.45
	room_light.omni_range = 7.5
	room_light.shadow_enabled = true
	add_child(room_light)

	desk_lamp = OmniLight3D.new()
	desk_lamp.position = Vector3(2.35, 1.25, -1.15)
	desk_lamp.light_color = Color(1.0, 0.82, 0.56)
	desk_lamp.light_energy = 0.95
	desk_lamp.omni_range = 4.2
	add_child(desk_lamp)

	bath_light = OmniLight3D.new()
	bath_light.position = Vector3(4.1, 2.65, 1.15)
	bath_light.light_color = Color(0.84, 0.94, 0.98)
	bath_light.light_energy = 1.05
	bath_light.omni_range = 5.0
	add_child(bath_light)

	corridor_light_1 = OmniLight3D.new()
	corridor_light_1.position = Vector3(1.1, 2.72, 3.6)
	corridor_light_1.light_color = Color(0.86, 0.95, 0.86)
	corridor_light_1.light_energy = 1.15
	corridor_light_1.omni_range = 6.5
	add_child(corridor_light_1)

	corridor_light_2 = OmniLight3D.new()
	corridor_light_2.position = Vector3(-4.8, 2.72, 3.6)
	corridor_light_2.light_color = Color(0.86, 0.95, 0.86)
	corridor_light_2.light_energy = 0.95
	corridor_light_2.omni_range = 6.8
	add_child(corridor_light_2)

	balcony_street_light = OmniLight3D.new()
	balcony_street_light.position = Vector3(-2.5, 4.2, -7.2)
	balcony_street_light.light_color = Color(1.0, 0.72, 0.36)
	balcony_street_light.light_energy = 2.6
	balcony_street_light.omni_range = 14.0
	add_child(balcony_street_light)

	rescue_light = OmniLight3D.new()
	rescue_light.position = Vector3(1.15, 2.0, 3.85)
	rescue_light.light_color = Color(0.95, 0.92, 0.78)
	rescue_light.light_energy = 0.0
	rescue_light.omni_range = 8.0
	add_child(rescue_light)


func _build_peephole() -> void:
	peephole_vp = SubViewport.new()
	peephole_vp.size = Vector2i(360, 360)
	peephole_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(peephole_vp)
	peephole_cam = Camera3D.new()
	peephole_cam.fov = 96.0  # Fisheye peephole wide angle!
	peephole_vp.add_child(peephole_cam)
	peephole_cam.global_position = Vector3(1.15, 1.56, 2.64)
	peephole_cam.look_at(Vector3(1.15, 1.48, 4.6), Vector3.UP)
	peephole_texture = peephole_vp.get_texture()


func set_peephole_active(active: bool) -> void:
	if peephole_vp != null:
		peephole_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED


func _setup_hiding_spots() -> void:
	hiding_spots = [
		{
			"id": "kost_wardrobe",
			"name": "Lemari Pakaian Kamar 304",
			"interact_pos": Vector3(-2.0, 1.1, 1.45),
			"enter_pos": Vector3(-2.36, 0.0, 1.48),
			"exit_pos": Vector3(-1.55, 0.0, 1.48),
			"look_yaw": -PI * 0.5,
			"look_pitch": 0.0,
			"eye_height": 1.30,
			"max_yaw": 0.55,
		},
		{
			"id": "kost_underbed",
			"name": "Kolong Kasur",
			"interact_pos": Vector3(-1.55, 0.45, -0.85),
			"enter_pos": Vector3(-1.86, 0.0, -1.68),
			"exit_pos": Vector3(-1.45, 0.0, -0.58),
			"look_yaw": PI,
			"look_pitch": -0.02,
			"eye_height": 0.44,
			"max_yaw": 0.60,
		},
		{
			"id": "kost_bathroom",
			"name": "Pojok Kamar Mandi",
			"interact_pos": Vector3(4.3, 0.9, 1.9),
			"enter_pos": Vector3(4.32, 0.0, 1.85),
			"exit_pos": Vector3(3.85, 0.0, 1.35),
			"look_yaw": PI * 0.5,
			"look_pitch": -0.02,
			"eye_height": 0.92,
			"max_yaw": 0.58,
		},
	]


func set_room_door_open(open: bool) -> void:
	_room_door_deg = -84.0 if open else 0.0


func set_chain_locked(locked: bool) -> void:
	chain_lock_mesh.material_override = AssetFactory.make_solid_material(
		Color(0.88, 0.25, 0.22) if locked else Color(0.65, 0.68, 0.70), 0.35, 0.7
	)


func set_bath_door_open(open: bool) -> void:
	_bath_door_deg = 84.0 if open else 0.0


func set_balcony_door_open(open: bool) -> void:
	_balcony_door_deg = 82.0 if open else 0.0


func set_power_on(on: bool) -> void:
	room_light.light_energy = 1.45 if on else 0.0
	desk_lamp.light_energy = 0.95 if on else 0.14
	bath_light.light_energy = 1.05 if on else 0.0
	corridor_light_1.light_energy = 1.15 if on else 0.0
	corridor_light_2.light_energy = 0.95 if on else 0.0
	world_env.environment.ambient_light_energy = 0.30 if on else 0.05


func update_environment(delta: float, power_on: bool, flicker_active: bool, rescue_active: bool) -> void:
	room_door_pivot.rotation_degrees.y = lerpf(room_door_pivot.rotation_degrees.y, _room_door_deg, minf(1.0, delta * 6.5))
	bath_door_pivot.rotation_degrees.y = lerpf(bath_door_pivot.rotation_degrees.y, _bath_door_deg, minf(1.0, delta * 6.5))
	balcony_door_pivot.rotation_degrees.y = lerpf(balcony_door_pivot.rotation_degrees.y, _balcony_door_deg, minf(1.0, delta * 6.5))

	if power_on and flicker_active:
		_flicker_timer -= delta
		if _flicker_timer <= 0.0:
			_flicker_timer = randf_range(0.06, 0.25)
			corridor_light_1.light_energy = 0.15 if randf() < 0.45 else 1.15
	if ceiling_fan_node != null and power_on:
		ceiling_fan_node.rotation.y += delta * 2.4
	rescue_light.light_energy = 3.2 if rescue_active else 0.0
