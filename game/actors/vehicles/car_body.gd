extends "body.gd"
## Body for the ordinary cars found on the street (sedan, suv, van). Same parts as traffic uses.

func build_car(id: String, points: Array[Vector3], tyre_scale: float) -> void:
	build(true, points)                       # lamps, brake lights and dust, then swap the meshes
	var dir := "res://actors/vehicles/joined/"
	(_driven[0] as MeshInstance3D).mesh = _best(dir + id)
	for w in wheels:
		(w as MeshInstance3D).mesh = _best(dir + "radial")
		w.set_meta("scale", tyre_scale)
	_still.mesh = null
	for i in brake.get_child_count():
		var at := Vector3(.568, .749, 2.011) * (Vector3(1.127, 1.106, 1.133) if id == "suv" else Vector3.ONE)
		brake.get_child(i).position = at * Vector3(1 if i else -1, 1, 1)
	rest(false)


func rest(_on: bool) -> void:                 # no joined parked copy: body and wheels are always shown
	for m in _driven: m.visible = true


func _best(path: String) -> Mesh:             # a detailed version for the one car being driven, if there is one
	return load(path + "_driven.res" if ResourceLoader.exists(path + "_driven.res") else path + ".res")
