class_name AssetFactory
extends RefCounted

const TEX_DIR := "res://assets/textures/"
const MODEL_DIR := "res://assets/models/"

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func load_tex(filename: String) -> Texture2D:
	if _tex_cache.has(filename):
		return _tex_cache[filename]
	var path := TEX_DIR + filename
	var tex: Texture2D = load(path)
	if tex != null:
		_tex_cache[filename] = tex
	return tex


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
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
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


static func add_contact_shadow(parent: Node3D, width: float, depth: float, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width, depth)
	mi.mesh = quad
	mi.rotation_degrees.x = -90.0
	mi.position = Vector3(pos.x, 0.008 + pos.y, pos.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load_tex("contact_shadow.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func spawn_glb(filename: String) -> Node3D:
	var scene: PackedScene = load(MODEL_DIR + filename)
	if scene != null:
		return scene.instantiate() as Node3D
	return Node3D.new()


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
	# Rotate cylinder so tip sits at origin and cone extends along +Z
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
