extends Node3D

var wheels := MultiMesh.new()
var shell := MeshInstance3D.new()
var ghost_materials: Array[ShaderMaterial] = []
var ghost_masks: Array[ShaderMaterial] = []
var show := 1.0                ## ghost only: 0 while it overlaps the player's car
var paint: Material
var driver: MeshInstance3D
var cabin: MeshInstance3D
var interior: Mesh
var exterior: Mesh
var axle := 1.18
var width := .78

func finish(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	if DisplayServer.get_name()!="headless":
		m.set_shader_parameter("grain",load("res://vehicles/wear.jpg"))
		Weather.bind_panorama(m)
	return m

func build(id: StringName, ghost := false) -> void:
	var dims: Vector2 = {jeep=Vector2(.78,1.18),wagon=Vector2(.82,1.43),pickup=Vector2(.81,1.54),compact=Vector2(.69,1.08)}.get(id,Vector2(.78,1.18))
	width = dims.x
	axle = dims.y
	add_child(shell)
	shell.position.y = -.64
	var tyres := MultiMeshInstance3D.new()
	add_child(tyres)
	var suffix := "_lod.res" if ghost else ".res"
	shell.mesh = load("res://vehicles/"+String(id)+suffix)
	wheels.mesh = load("res://vehicles/tyre"+suffix)
	wheels.transform_format = MultiMesh.TRANSFORM_3D
	wheels.instance_count = 4
	tyres.multimesh = wheels
	if ghost:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://vehicles/ghost.gdshader")
		for node: GeometryInstance3D in [shell,tyres]:
			if node==tyres:
				mat=mat.duplicate()
				mat.set_shader_parameter("tyre",true)
			ghost_materials.append(mat)
			mat.render_priority = 13
			var mask := ShaderMaterial.new()
			mask.shader = preload("res://vehicles/ghost_mask.gdshader")
			mask.render_priority = 12
			mask.next_pass = mat
			ghost_masks.append(mask)
			node.material_override = mask
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		paint = finish(preload("res://vehicles/finish.gdshader"))
		shell.set_surface_override_material(0,paint)
		shell.set_surface_override_material(1,finish(preload("res://vehicles/glass.gdshader")))
		driver = MeshInstance3D.new()
		cabin = MeshInstance3D.new()
		for part in [driver,cabin]:
			add_child(part)
			part.position.y = -.64
			part.material_override = paint
		driver.mesh = load("res://vehicles/driver.res")
		interior = load("res://vehicles/cabin.res")
		exterior = load("res://vehicles/cabin_lod.res")
		cabin.mesh = exterior
		paint.set_shader_parameter("sloped",id!=&"jeep")
		paint.set_shader_parameter("axle",axle)
		paint.set_shader_parameter("rake",{"jeep":.15,"wagon":.255,"pickup":.349,"compact":.52}[id])
		var rubber := finish(preload("res://vehicles/finish.gdshader"))
		rubber.set_shader_parameter("rubber",true)
		tyres.material_override = rubber
	animate(0,0,PackedFloat32Array([0,0,0,0]))

func animate(angle: float,spin: float,travel: PackedFloat32Array) -> void:
	for i in 4:
		var p := Vector3(width if i%2 else -width,-.25+travel[i],-axle if i<2 else axle)
		var b := Basis(Vector3.UP,-angle if i<2 else 0.)*Basis(Vector3.RIGHT,spin)
		# Keep the larger tyres on the contact plane as the suspension moves.
		if axle>1.4:
			b=b.scaled(Vector3.ONE*1.106)
			p.y+=.041
		wheels.set_instance_transform(i,Transform3D(b,p))
	for mat in ghost_materials+ghost_masks:
		if is_inside_tree():
			mat.set_shader_parameter("centre",global_position)
			mat.set_shader_parameter("show",show)
	if paint:
		var car = get_parent()
		paint.set_shader_parameter("brakes",1.7 if car.brake_amount>.1 else 0.)
		paint.set_shader_parameter("instruments",Vector4(angle*4.2,car.rpm/8000.,car.speed_kmh()/160.,car.gear))
		paint.set_shader_parameter("sweep",Weather.wetness*(.81-.81*cos(Time.get_ticks_msec()*.0057)))
