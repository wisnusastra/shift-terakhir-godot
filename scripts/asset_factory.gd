class_name AssetFactory
extends RefCounted

const TEX_DIR := "res://assets/textures/"
const PSX_TEX_DIR := "res://assets/psx/textures/"
const PSX_CHAR_DIR := "res://assets/psx/characters/"
const PSX_RIG_DIR := "res://assets/psx/rigged/"
const PSX_WORLD_DIR := "res://assets/psx/world/"
const PSX_DETAIL_DIR := "res://assets/psx/details/"
const PSX_PROP_DIR := "res://assets/psx/props/"
const F2F_DIR := "res://assets/f2f/"
const F2F_TEX_DIR := "res://assets/f2f/textures/"
const EP3_DIR := "res://assets/ep3/"
const EP3_TEX_DIR := "res://assets/ep3/textures/"
const PSX_SKY_HDR := "res://assets/psx/sky/psx_nightsky.hdr"
const PSX_DAYSKY_HDR := "res://assets/psx/sky/psx_daysky.hdr"
const MODEL_DIR := "res://assets/models/"

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _filtered_mat_cache: Dictionary = {}
static var _psx_char_mesh_cache: Dictionary = {}


static func clear_caches() -> void:
	_tex_cache.clear()
	_mat_cache.clear()
	_scene_cache.clear()
	_filtered_mat_cache.clear()
	_psx_char_mesh_cache.clear()


static func _load_scene_cached(full_path: String) -> PackedScene:
	if _scene_cache.has(full_path):
		return _scene_cache[full_path]
	if not ResourceLoader.exists(full_path):
		return null
	var sc: PackedScene = load(full_path)
	if sc != null:
		_scene_cache[full_path] = sc
	return sc


static func load_tex(filename: String) -> Texture2D:
	if _tex_cache.has(filename):
		return _tex_cache[filename]
	var path := filename if filename.begins_with("res://") else (TEX_DIR + filename)
	var tex: Texture2D = load(path)
	if tex != null:
		_tex_cache[filename] = tex
	return tex


static func make_psx_texture_material(
	res_path: String,
	uv_scale := Vector3.ONE,
	roughness := 0.84,
	metallic := 0.02,
	emission_energy := 0.0,
	emission_tint := Color(1, 1, 1)
) -> StandardMaterial3D:
	var key := "f2ftex_%s_%s_%.2f_%.2f" % [res_path, str(uv_scale), roughness, emission_energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	var tex := load_tex(res_path)
	if tex != null:
		mat.albedo_texture = tex
	# Smooth realistic anisotropic filtering (authentic Fears to Fathom realism, NOT crunchy PS1 pixels!)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = uv_scale
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.001:
		mat.emission_enabled = true
		mat.emission = emission_tint
		mat.emission_energy_multiplier = emission_energy
		if tex != null:
			mat.emission_texture = tex
			mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_mat_cache[key] = mat
	return mat


static func make_f2f_material(
	tex_filename: String,
	uv_scale := Vector3.ONE,
	roughness := 0.85,
	metallic := 0.04,
	triplanar := false
) -> StandardMaterial3D:
	var mat := make_psx_texture_material(F2F_TEX_DIR + tex_filename, uv_scale, roughness, metallic)
	mat.uv1_triplanar = triplanar
	return mat


static func make_ep3_material(
	tex_filename: String,
	uv_scale := Vector3.ONE,
	roughness := 0.86,
	metallic := 0.04,
	triplanar := false
) -> StandardMaterial3D:
	var mat := make_psx_texture_material(EP3_TEX_DIR + tex_filename, uv_scale, roughness, metallic)
	mat.uv1_triplanar = triplanar
	return mat


static func make_glass_material() -> StandardMaterial3D:
	if _mat_cache.has("__lookout_glass"):
		return _mat_cache["__lookout_glass"]
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.62, 0.76, 0.85, 0.07)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache["__lookout_glass"] = mat
	return mat


static func spawn_ep3(rel_path: String, uniform_scale := 1.0) -> Node3D:
	var sc := _load_scene_cached(EP3_DIR + rel_path)
	if sc != null:
		var inst := sc.instantiate() as Node3D
		if inst != null:
			inst.scale = Vector3.ONE * uniform_scale
			return inst
	return Node3D.new()


static func make_pbr_material(
	base_name: String,
	uv_scale := Vector3(1.0, 1.0, 1.0),
	roughness_fallback := 0.82,
	metallic := 0.04,
	emission_color := Color(0, 0, 0),
	emission_energy := 0.0,
	triplanar := false
) -> StandardMaterial3D:
	var key := "%s_%s_%.2f_%.2f_%.2f_%s" % [base_name, str(uv_scale), roughness_fallback, metallic, emission_energy, str(triplanar)]
	if _mat_cache.has(key):
		return _mat_cache[key]

	var mat := StandardMaterial3D.new()
	var albedo := load_tex(base_name + ".png")
	if albedo != null:
		mat.albedo_texture = albedo
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.metallic = metallic
	mat.roughness = roughness_fallback

	var normal_path := TEX_DIR + base_name + "_normal.png"
	if ResourceLoader.exists(normal_path):
		var n_tex := load_tex(base_name + "_normal.png")
		if n_tex != null:
			mat.normal_enabled = true
			mat.normal_texture = n_tex
			mat.normal_scale = 0.85

	var rough_path := TEX_DIR + base_name + "_roughness.png"
	if ResourceLoader.exists(rough_path):
		var r_tex := load_tex(base_name + "_roughness.png")
		if r_tex != null:
			mat.roughness_texture = r_tex
			mat.roughness = 1.0

	if emission_energy > 0.001:
		mat.emission_enabled = true
		mat.emission = emission_color
		mat.emission_energy_multiplier = emission_energy
		if albedo != null:
			mat.emission_texture = albedo
			mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY

	_mat_cache[key] = mat
	return mat


static func make_solid_material(
	color: Color,
	roughness := 0.78,
	metallic := 0.05,
	emission_energy := 0.0
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.001:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_energy
	return mat


static func make_psx_night_sky() -> Sky:
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	var hdr: Texture2D = load_tex(PSX_SKY_HDR)
	if hdr != null:
		sky_mat.panorama = hdr
		sky_mat.energy_multiplier = 0.55
	sky.sky_material = sky_mat
	return sky


static func make_psx_day_sky(energy := 0.85) -> Sky:
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	var hdr: Texture2D = load_tex(PSX_DAYSKY_HDR)
	if hdr != null:
		sky_mat.panorama = hdr
		sky_mat.energy_multiplier = energy
	sky.sky_material = sky_mat
	return sky


static func _apply_smooth_filter_recursive(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var m := mi.mesh.surface_get_material(s)
					if m is StandardMaterial3D:
						var mid := m.get_instance_id()
						var cached: StandardMaterial3D = _filtered_mat_cache.get(mid, null)
						if cached == null:
							cached = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
							cached.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
							cached.roughness = maxf(cached.roughness, 0.52)
							_filtered_mat_cache[mid] = cached
						mi.set_surface_override_material(s, cached)
		for child in cur.get_children():
			stack.append(child)


static func spawn_f2f(subpath: String, uniform_scale := 1.0) -> Node3D:
	var sc := _load_scene_cached(F2F_DIR + subpath)
	if sc == null:
		return Node3D.new()
	var root := sc.instantiate() as Node3D
	root.scale = Vector3.ONE * uniform_scale
	_apply_smooth_filter_recursive(root)
	return root


static func spawn_psx_rigged(filename: String) -> Node3D:
	var sc := _load_scene_cached(PSX_RIG_DIR + filename)
	if sc == null:
		return Node3D.new()
	var root := sc.instantiate() as Node3D
	_apply_smooth_filter_recursive(root)
	return root


static func spawn_psx_world(filename: String, uniform_scale := 1.0) -> Node3D:
	var sc := _load_scene_cached(PSX_WORLD_DIR + filename)
	if sc == null:
		return Node3D.new()
	var root := sc.instantiate() as Node3D
	root.scale = Vector3.ONE * uniform_scale
	_apply_smooth_filter_recursive(root)
	return root


static func spawn_psx_detail(filename: String, uniform_scale := 1.0) -> Node3D:
	var sc := _load_scene_cached(PSX_DETAIL_DIR + filename)
	if sc == null:
		return Node3D.new()
	var root := sc.instantiate() as Node3D
	root.scale = Vector3.ONE * uniform_scale
	_apply_smooth_filter_recursive(root)
	return root


static func add_contact_shadow(parent: Node3D, width: float, depth: float, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width, depth)
	mi.mesh = quad
	mi.rotation_degrees.x = -90.0
	mi.position = Vector3(pos.x, 0.015 + pos.y, pos.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load_tex("contact_shadow.png")
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = -1
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func add_mesh_bounds_collider(parent: Node3D, target_node: Node3D, shrink_xz := 0.12, max_height := 4.5) -> StaticBody3D:
	# Automatically generates an accurate solid BoxShape3D from a spawned GLB's actual mesh bounds!
	var min_v := Vector3(1e9, 1e9, 1e9)
	var max_v := Vector3(-1e9, -1e9, -1e9)
	var found := false
	var stack: Array[Node] = [target_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var aabb: AABB = mi.mesh.get_aabb()
				# Accumulate transform relative to target_node
				var xform := Transform3D.IDENTITY
				var walk: Node = mi
				while walk != null and walk != target_node:
					if walk is Node3D:
						xform = (walk as Node3D).transform * xform
					walk = walk.get_parent()
				xform = target_node.transform * xform
				for i in range(8):
					var p: Vector3 = xform * aabb.get_endpoint(i)
					min_v = min_v.min(p)
					max_v = max_v.max(p)
					found = true
		for c in cur.get_children():
			stack.append(c)
	if not found:
		return null
	var sz := max_v - min_v
	sz.x = maxf(0.20, sz.x - shrink_xz * 2.0)
	sz.z = maxf(0.20, sz.z - shrink_xz * 2.0)
	sz.y = clampf(sz.y, 0.35, max_height)
	var center := Vector3((min_v.x + max_v.x) * 0.5, min_v.y + sz.y * 0.5, (min_v.z + max_v.z) * 0.5)
	return make_box_collider(parent, sz, center, null, true, false)


static func add_room_trim(parent: Node3D, min_x: float, max_x: float, min_z: float, max_z: float, ceil_y := 2.95, col := Color(0.15, 0.11, 0.09)) -> void:
	# Non-overlapping crown molding only (baseboards omitted across doorways to eliminate Z-fighting flicker!)
	var trim_mat := make_solid_material(col, 0.72, 0.04)
	var w := maxf(0.2, (max_x - min_x) - 0.24)
	var d := maxf(0.2, (max_z - min_z) - 0.34)
	var cx := (min_x + max_x) * 0.5
	var cz := (min_z + max_z) * 0.5
	var y_top := ceil_y - 0.045
	make_box_collider(parent, Vector3(w, 0.07, 0.04), Vector3(cx, y_top, min_z + 0.125), trim_mat, false, false)
	make_box_collider(parent, Vector3(w, 0.07, 0.04), Vector3(cx, y_top, max_z - 0.125), trim_mat, false, false)
	make_box_collider(parent, Vector3(0.04, 0.07, d), Vector3(min_x + 0.125, y_top, cz), trim_mat, false, false)
	make_box_collider(parent, Vector3(0.04, 0.07, d), Vector3(max_x - 0.125, y_top, cz), trim_mat, false, false)


static func add_door_frame(parent: Node3D, center_pos: Vector3, width: float, height: float, along_z := false, col := Color(0.16, 0.11, 0.08)) -> void:
	var fmat := make_solid_material(col, 0.62, 0.05)
	var thick := 0.10
	var depth := 0.24
	if along_z:
		make_box_collider(parent, Vector3(depth, height, thick), center_pos + Vector3(0, height * 0.5, -width * 0.5), fmat, false, false)
		make_box_collider(parent, Vector3(depth, height, thick), center_pos + Vector3(0, height * 0.5, width * 0.5), fmat, false, false)
		make_box_collider(parent, Vector3(depth, thick, width + thick * 2.0), center_pos + Vector3(0, height + thick * 0.5, 0), fmat, false, false)
	else:
		make_box_collider(parent, Vector3(thick, height, depth), center_pos + Vector3(-width * 0.5, height * 0.5, 0), fmat, false, false)
		make_box_collider(parent, Vector3(thick, height, depth), center_pos + Vector3(width * 0.5, height * 0.5, 0), fmat, false, false)
		make_box_collider(parent, Vector3(width + thick * 2.0, thick, depth), center_pos + Vector3(0, height + thick * 0.5, 0), fmat, false, false)


static func add_power_wire(parent: Node3D, p1: Vector3, p2: Vector3, sag := 0.55) -> void:
	# Realistic sagging overhead utility cable between concrete power poles!
	var wire_mat := make_solid_material(Color(0.04, 0.04, 0.05), 0.9, 0.1)
	var segs := 6
	var prev := p1
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var cur := p1.lerp(p2, t)
		cur.y -= sin(t * PI) * sag
		var mid := (prev + cur) * 0.5
		var diff := cur - prev
		var length := diff.length()
		if length > 0.01:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.025, 0.025, length)
			mi.mesh = bm
			mi.material_override = wire_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
			mi.global_position = mid
			mi.look_at(cur, Vector3.UP)
		prev = cur


static func spawn_glb(filename: String) -> Node3D:
	var scene: PackedScene = load(MODEL_DIR + filename)
	if scene != null:
		var root := scene.instantiate() as Node3D
		_apply_smooth_filter_recursive(root)
		return root
	return Node3D.new()


static func spawn_psx_prop(filename: String, uniform_scale := 1.0, keep_lod_name := "") -> Node3D:
	var scene: PackedScene = load(PSX_PROP_DIR + filename)
	if scene == null:
		return Node3D.new()
	var root := scene.instantiate() as Node3D
	root.scale = Vector3.ONE * uniform_scale

	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if keep_lod_name != "" and mi.name.contains("LOD"):
				if mi.name != keep_lod_name:
					mi.visible = false
					continue
				else:
					mi.position = Vector3.ZERO
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var m := mi.mesh.surface_get_material(s)
					if m is StandardMaterial3D:
						var dup := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
						dup.roughness = maxf(dup.roughness, 0.72)
						mi.set_surface_override_material(s, dup)
		for child in cur.get_children():
			stack.append(child)
	return root


static func spawn_psx_character(char_node_name: String, target_height := 1.74, face_flip_y := false) -> Node3D:
	var root := Node3D.new()
	root.name = char_node_name
	var cache_key := "%s_%.2f_%s" % [char_node_name, target_height, str(face_flip_y)]
	var relaxed_mesh: ArrayMesh = _psx_char_mesh_cache.get(cache_key, null)

	if relaxed_mesh == null:
		var fbx: PackedScene = load(PSX_CHAR_DIR + "psx_characters.fbx")
		if fbx != null:
			var pack := fbx.instantiate()
			var src_mi := pack.get_node_or_null(char_node_name) as MeshInstance3D
			if src_mi != null and src_mi.mesh != null:
				var aabb: AABB = src_mi.mesh.get_aabb()
				var min_v := Vector3(1e9, 1e9, 1e9)
				var max_v := Vector3(-1e9, -1e9, -1e9)
				for i in range(8):
					var wp: Vector3 = src_mi.transform * aabb.get_endpoint(i)
					min_v = min_v.min(wp)
					max_v = max_v.max(wp)
				var center_xz := Vector2((min_v.x + max_v.x) * 0.5, (min_v.z + max_v.z) * 0.5)
				var raw_h := maxf(0.01, max_v.y - min_v.y)
				var sc := target_height / raw_h

				var mdt := MeshDataTool.new()
				if mdt.create_from_surface(src_mi.mesh, 0) == OK:
					var sh_y := target_height * 0.79
					var sh_x := 0.175
					for vi in range(mdt.get_vertex_count()):
						var wp: Vector3 = src_mi.transform * mdt.get_vertex(vi)
						var p := Vector3((wp.x - center_xz.x) * sc, (wp.y - min_v.y) * sc, (wp.z - center_xz.y) * sc)
						var nrm: Vector3 = (src_mi.transform.basis * mdt.get_vertex_normal(vi)).normalized()
						if face_flip_y:
							p.x = -p.x
							p.z = -p.z
							nrm.x = -nrm.x
							nrm.z = -nrm.z
						var ax := absf(p.x)
						if ax > 0.145 and p.y > target_height * 0.56 and p.y < target_height * 0.90:
							var side := 1.0 if p.x >= 0.0 else -1.0
							var w := clampf((ax - 0.145) / 0.11, 0.0, 1.0)
							w = w * w * (3.0 - 2.0 * w)
							var ang := -side * deg_to_rad(76.0) * w
							var piv := Vector3(side * sh_x, sh_y, 0.0)
							var rel := p - piv
							var ca := cos(ang)
							var sa := sin(ang)
							p = piv + Vector3(rel.x * ca - rel.y * sa, rel.x * sa + rel.y * ca, rel.z + 0.035 * w)
							nrm = Vector3(nrm.x * ca - nrm.y * sa, nrm.x * sa + nrm.y * ca, nrm.z).normalized()
						mdt.set_vertex(vi, p)
						mdt.set_vertex_normal(vi, nrm)

					relaxed_mesh = ArrayMesh.new()
					mdt.commit_to_surface(relaxed_mesh)
					_psx_char_mesh_cache[cache_key] = relaxed_mesh
			pack.free()

	if relaxed_mesh != null:
		var mi := MeshInstance3D.new()
		mi.name = "BodyMesh"
		mi.mesh = relaxed_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mat := StandardMaterial3D.new()
		var tex := load_tex(PSX_CHAR_DIR + char_node_name + ".jpg")
		if tex != null:
			mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = 0.85
		mat.metallic = 0.0
		mi.material_override = mat
		root.add_child(mi)
	return root


static func apply_character_textures(root: Node, face_tex_name: String, jacket_tex_name := "") -> void:
	var face_mat := make_pbr_material(face_tex_name, Vector3.ONE, 0.74, 0.02)
	var jacket_mat: StandardMaterial3D = null
	if jacket_tex_name != "":
		jacket_mat = make_pbr_material(jacket_tex_name, Vector3(2.0, 2.0, 1.0), 0.36, 0.14)

	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var orig := mi.mesh.surface_get_material(s)
					if orig == null:
						continue
					var mname := orig.resource_name
					if mname == "FaceMat":
						mi.set_surface_override_material(s, face_mat)
					elif mname == "JacketMat" and jacket_mat != null:
						mi.set_surface_override_material(s, jacket_mat)
		for child in cur.get_children():
			stack.append(child)


static func create_volumetric_beam(length := 6.5, radius := 1.45, color := Color(1.0, 0.94, 0.78, 1.0), intensity := 0.22) -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.035
	cone.bottom_radius = radius
	cone.height = length
	cone.radial_segments = 18
	cone.rings = 4
	cone.cap_top = false
	cone.cap_bottom = false

	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.rotation_degrees.x = -90.0
	mi.position.z = length * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh: Shader = load("res://shaders/volumetric_beam.gdshader")
	var smat := ShaderMaterial.new()
	smat.shader = sh
	smat.set_shader_parameter("beam_color", color)
	smat.set_shader_parameter("intensity", intensity)
	mi.material_override = smat
	return mi


static func make_box_collider(parent: Node3D, size: Vector3, pos: Vector3, mat: Material = null, with_collision := true, cast_shadow := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	if mat != null:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		mi.mesh = box
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)
	if with_collision:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
	parent.add_child(body)
	return body
