extends RefCounted
## Joins the solid surfaces of vehicle models into one, so a whole car is one draw instead of eleven.
## Roughness and metal move from the materials into the vertices (CUSTOM0). See-through surfaces stay separate.

static var _materials := {}


## parts: [[Mesh, Transform3D], ...]. With `one_texture`, every solid part uses the first part's texture.
static func join(parts: Array, one_texture := false) -> ArrayMesh:
	var groups := {}
	var glass := []
	var first: Texture2D
	for part: Array in parts:
		var mesh: Mesh = part[0]
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s) as BaseMaterial3D
			var a := mesh.surface_get_arrays(s)
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				glass.append([a, mat])
				continue
			if first == null:
				first = mat.albedo_texture
			var tex := first if one_texture else mat.albedo_texture
			if not groups.has(tex):
				groups[tex] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedByteArray(), PackedInt32Array()]
			var g: Array = groups[tex]
			var n: int = a[Mesh.ARRAY_VERTEX].size()
			var base: int = g[0].size()
			g[0].append_array((part[1] as Transform3D) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			g[1].append_array(Transform3D((part[1] as Transform3D).basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			g[2].append_array(a[Mesh.ARRAY_COLOR])
			g[3].append_array(a[Mesh.ARRAY_TEX_UV])
			var props := PackedByteArray()
			props.resize(n * 4)
			props.encode_u32(0, int(mat.roughness * 255.0) | int(mat.metallic * 255.0) << 8)
			for i in range(1, n):
				props.encode_u32(i * 4, props.decode_u32(0))
			g[4].append_array(props)
			for i: int in a[Mesh.ARRAY_INDEX]:
				g[5].append(base + i)
	var out := ArrayMesh.new()
	for tex: Texture2D in groups:
		var g: Array = groups[tex]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g[0]
		arr[Mesh.ARRAY_NORMAL] = g[1]
		arr[Mesh.ARRAY_COLOR] = g[2]
		arr[Mesh.ARRAY_TEX_UV] = g[3]
		arr[Mesh.ARRAY_CUSTOM0] = g[4]
		arr[Mesh.ARRAY_INDEX] = g[5]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.surface_set_material(out.get_surface_count() - 1, _material(tex))
	for g: Array in glass:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g[0])
		out.surface_set_material(out.get_surface_count() - 1, g[1])
	return out


static func _material(tex: Texture2D) -> ShaderMaterial:
	if not _materials.has(tex):
		var m := ShaderMaterial.new()
		m.shader = preload("res://world/joined.gdshader")
		m.set_shader_parameter("albedo_tex", tex)
		_materials[tex] = m
	return _materials[tex]
