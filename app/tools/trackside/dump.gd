extends SceneTree
## Headless Godot: writes every mesh the browser needs as raw arrays (dump/NAME.bin + NAME.json).
## export.py turns them into GLB. Run inside a throwaway project that holds copies of the .res files.

const NAMES := ["VERTEX", "NORMAL", "TANGENT", "COLOR", "UV", "UV2", "CUSTOM0", "CUSTOM1", "CUSTOM2", "CUSTOM3", "BONES", "WEIGHTS", "INDEX"]

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://dump")
	var list: Array[String] = []
	for style in range(1, 9):
		for lod in 3:
			list.append("props/characters/person%d%d.res" % [style, lod])
	for tree in ["poplar", "willow", "apricot", "buckthorn"]:
		list.append("props/nature/%s.res" % tree)
		list.append("props/nature/%s_far.res" % tree)
	list.append_array(["props/nature/rock_a.res", "props/nature/rock_b.res", "event/lorry.res", "event/commuter.res",
		"vehicles/jeep_lod.res", "vehicles/pickup_lod.res", "vehicles/tyre_lod.res"])
	for path in list:
		_dump(path)
	quit()

func _value(v: Variant) -> Variant:
	if v is Resource:
		return v.resource_path
	return str(v)

func _dump(path: String) -> void:
	var res: Resource = load("res://" + path)
	if not res is Mesh:
		print("skip ", path, " ", res)
		return
	var mesh: Mesh = res
	var name := path.get_file().get_basename()
	var out := FileAccess.open("res://dump/%s.bin" % name, FileAccess.WRITE)
	var head := {"surfaces": []}
	var at := 0
	var report := name
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var surface := {"arrays": {}, "material": "", "params": {}}
		for i in arrays.size():
			if arrays[i] == null or arrays[i].size() == 0:
				continue
			var bytes: PackedByteArray = arrays[i] if arrays[i] is PackedByteArray else arrays[i].to_byte_array()
			out.store_buffer(bytes)
			surface.arrays[NAMES[i]] = [at, bytes.size(), type_string(typeof(arrays[i])), arrays[i].size()]
			at += bytes.size()
		var mat := mesh.surface_get_material(s)
		if mat:
			surface.material = mat.get_class()
			if mat is BaseMaterial3D:
				for p in ["albedo_color", "albedo_texture", "normal_texture", "roughness", "metallic", "alpha_scissor_threshold", "vertex_color_use_as_albedo", "uv1_scale"]:
					surface.params[p] = _value(mat.get(p))
			elif mat is ShaderMaterial:
				surface.params["shader"] = mat.shader.resource_path
				for u in mat.shader.get_shader_uniform_list():
					surface.params[u.name] = _value(mat.get_shader_parameter(u.name))
		head.surfaces.append(surface)
		var verts: int = arrays[Mesh.ARRAY_VERTEX].size()
		var tris: int = arrays[Mesh.ARRAY_INDEX].size() / 3 if arrays[Mesh.ARRAY_INDEX] != null else verts / 3
		report += "  s%d: %d v %d t %s" % [s, verts, tris, surface.material]
	out.close()
	var json := FileAccess.open("res://dump/%s.json" % name, FileAccess.WRITE)
	json.store_string(JSON.stringify(head))
	print(report, "  aabb ", mesh.get_aabb())
