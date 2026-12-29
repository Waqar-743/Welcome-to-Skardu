extends RefCounted

var surface := SurfaceTool.new()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func part(color: String, x: float, y: float, z: float, w: float, h: float, d: float, sides := 0, tilt := 0.0) -> void:
	var mesh: PrimitiveMesh
	if sides == 0:
		var box := BoxMesh.new()
		box.size = Vector3(w,h,d)
		mesh = box
	else:
		var tube := CylinderMesh.new()
		tube.radial_segments = absi(sides)
		tube.rings = 0
		tube.top_radius = 0.5
		tube.bottom_radius = 0.5
		tube.height = 1
		mesh = tube
	var basis := Basis(Vector3.RIGHT, tilt)
	if sides:
		if sides < 0:
			basis *= Basis(Vector3.BACK, PI/2)
		basis = basis.scaled_local(Vector3(w,h,d))
	var arrays := mesh.get_mesh_arrays()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		surface.set_color(Color(color))
		surface.set_normal((basis.inverse().transposed() * arrays[Mesh.ARRAY_NORMAL][i]).normalized())
		surface.add_vertex(basis * arrays[Mesh.ARRAY_VERTEX][i] + Vector3(x,y,z))

func finish(parent: Node3D, offset := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_color = Color(0.84, 0.83, 0.81)
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	surface.set_material(material)
	node.mesh = surface.commit()
	parent.add_child(node)
	node.position = offset
	return node
