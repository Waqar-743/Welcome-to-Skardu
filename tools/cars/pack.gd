extends SceneTree

func _initialize() -> void:
	for id in ["jeep","wagon","compact","pickup","tyre",
			"cabin_jeep","cabin_wagon","cabin_pickup","cabin_compact"]:
		var f := FileAccess.open("/content/"+id+".dat",FileAccess.READ)
		for level in 2:
			var mesh := ArrayMesh.new()
			for glass in 2:
				var data := f.get_buffer(f.get_32()).to_float32_array()
				if data.is_empty(): continue
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				for i in range(0,data.size(),12):
					st.set_normal(Vector3(data[i+3],data[i+4],data[i+5]))
					st.set_color(Color(data[i+6],data[i+7],data[i+8],data[i+9]))
					st.set_uv(Vector2(data[i+10],data[i+11]))
					st.add_vertex(Vector3(data[i],data[i+1],data[i+2]))
				st.index()
				st.commit(mesh)
			var suffix := "_lod" if level else ""
			var path: String = id + suffix
			if id.begins_with("cabin_"):
				path = "cabin" + suffix + id.trim_prefix("cabin")
			ResourceSaver.save(mesh,"res://vehicles/"+path+".res",ResourceSaver.FLAG_COMPRESS)
			if id=="cabin_jeep":
				ResourceSaver.save(mesh,"res://vehicles/cabin"+suffix+".res",ResourceSaver.FLAG_COMPRESS)
	quit()
