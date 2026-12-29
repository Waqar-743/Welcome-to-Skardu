extends Node3D

var wheels: Array[Node3D]
const Lamps := preload("res://world/lamps.gd")
var lamp := Node3D.new()            ## the beam itself is drawn by lamps.gdshaderinc
var brake := Node3D.new()
var dust := CPUParticles3D.new()
var _driven: Array[Node3D]
var _still := MeshInstance3D.new()          ## body and wheels in one piece, shown while nobody drives

func _driving_mesh(id: String) -> Mesh:
	var path := "res://actors/vehicles/joined/" + id
	return load(path + "_driven.res" if ResourceLoader.exists(path + "_driven.res") else path + ".res")

func build(jeep: bool, points: Array[Vector3]) -> void:
	var dir := "res://actors/vehicles/joined/"
	var tire := _driving_mesh("jeep_tire" if jeep else "bike_tire")
	var shell := MeshInstance3D.new()
	shell.mesh = _driving_mesh("mountain" if jeep else "commuter")
	add_child(shell)
	_driven.append(shell)
	for p in points:
		var wheel := MeshInstance3D.new()
		wheel.mesh = tire
		add_child(wheel)
		wheel.position = p
		wheels.append(wheel)
		_driven.append(wheel)
	_still.mesh = load(dir + ("jeep_still.res" if jeep else "bike_still.res"))
	add_child(_still)
	rest(false)
	add_child(brake)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("ff2715")
	red.emission_enabled = true
	red.emission = red.albedo_color
	red.emission_energy_multiplier = 2.0
	for side in [-1,1]:
		var lens := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(.13,.127,.016) if jeep else Vector3(.075,.056,.013)
		box.material = red
		lens.mesh = box
		lens.position = Vector3(side*.688,.864,1.907) if jeep else Vector3(side*.038,.771,.781)
		brake.add_child(lens)
	brake.hide()
	lamp.hide()
	add_child(lamp)
	lamp.position = Vector3(0,1,-2 if jeep else -.83)
	lamp.rotation.x = -.14
	add_child(dust)
	dust.position = Vector3(0,.26,1.49 if jeep else .7)
	dust.amount = 16
	dust.lifetime = .72
	dust.gravity = Vector3.UP*.48
	dust.initial_velocity_max = 1.7
	dust.direction = Vector3.BACK
	dust.scale_amount_min = .08
	dust.scale_amount_max = .31
	var grain := SphereMesh.new()
	grain.radial_segments = 5
	grain.rings = 2
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grain.material = mat
	dust.mesh = grain
	dust.emitting = false

func rest(on: bool) -> void:
	if _still.visible == on and _driven[0].visible != on: return
	_still.visible = on
	for m in _driven: m.visible = not on

func effects(surface: StringName, night: bool, braking: bool, moving: bool) -> void:
	if night:
		Lamps.put(0, lamp.global_transform, 38, 29)
	elif lamp.visible:
		Lamps.off(0)
	lamp.visible = night
	brake.visible = braking
	dust.emitting = moving and surface not in [&"road",&"water"]
	dust.color = Color("dcc59d73") if surface == &"sand" else Color("a5917970")
