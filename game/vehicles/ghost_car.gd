extends Node3D
var model := preload("model.gd").new()

func setup(id: StringName) -> void:
	add_child(model)
	model.build(id,true)
	add_child(preload("effects.gd").new())

func show_state(a: PackedFloat32Array) -> void:
	if a.size() < 9: return
	global_transform = Transform3D(Basis(Quaternion(a[3],a[4],a[5],a[6]).normalized()),Vector3(a[0],a[1],a[2]))
	model.animate(a[7],a[8],PackedFloat32Array([0,0,0,0]))
