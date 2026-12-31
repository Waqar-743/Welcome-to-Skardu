extends SceneTree
## Run pilot.py, import the atlas with --headless --import, then run this script.

func _initialize() -> void:
	var suit := ShaderMaterial.new()
	suit.shader = load("res://vehicles/pilot.gdshader")
	suit.set_shader_parameter("fabric", load("res://vehicles/pilot.webp"))
	suit.set_shader_parameter("breath", Vector2(Settings.PILOT_BREATH, Settings.PILOT_RATE))
	for id in ["pilot", "pilot_stand"]:
		var file := FileAccess.open("/content/%s.dat" % id, FileAccess.READ)
		var data := file.get_buffer(file.get_length()).to_float32_array()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(suit)
		for k in range(0, data.size(), 15):
			st.set_normal(Vector3(data[k+3], data[k+4], data[k+5]))
			st.set_color(Color(data[k+6], data[k+7], data[k+8], data[k+9]))
			st.set_uv(Vector2(data[k+10], data[k+11]))
			st.set_tangent(Plane(data[k+12], data[k+13], data[k+14], 1.))
			st.add_vertex(Vector3(data[k], data[k+1], data[k+2]))
		st.index()
		# Godot picks a coarser version by the size on screen, also for the shadow.
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, suit, id)
		importer.generate_lods(60., 25., [])
		for k in importer.get_surface_lod_count(0):
			print(id, " lod ", k, " size ", importer.get_surface_lod_size(0, k), " triangles ", importer.get_surface_lod_indices(0, k).size()/3)
		var mesh := importer.get_mesh()
		assert(mesh.get_surface_count() == 1)
		assert(mesh.surface_get_array_index_len(0) == data.size() / 15)
		assert(data.size() / 45 <= (6500 if id == "pilot" else 9000))
		var path := "res://vehicles/%s.res" % id
		var error := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			push_error("Save failed for " + path)
			quit(1)
			return
		print(path, " surfaces ", mesh.get_surface_count(), " triangles ", mesh.surface_get_array_index_len(0)/3)
	quit()
