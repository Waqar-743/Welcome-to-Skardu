extends Node3D
## Keep one camera and the four visual assemblies, without engines or physics.
var brake_amount := 0.0
var gear := 0
var rpm := 0.0
var half := Vector2.ONE
var models := []
var panoramas := []
var eye := Camera3D.new()
var angle := 2.35
var selected := -1
var stand := MeshInstance3D.new()   ## the player beside the car

func speed_kmh():
	return 0.0

func prepare(catalog):
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform=Track.pose_at(12).translated_local(Vector3.UP*.64)
	add_to_group("vehicle")
	eye.far=40000
	eye.fov=42
	add_child(eye)
	if DisplayServer.get_name()!="headless":
		for m in Weather.MODES:
			var path="res://world/panorama_%s.webp"%m
			if ResourceLoader.exists(path): panoramas.append(load(path))
	for spec in catalog:
		var model=load("res://vehicles/model.gd").new()
		add_child(model)
		model.build(spec.id)
		model.cabin.mesh=model.interior
		model.driver.hide()
		model.hide()
		models.append(model)
	stand.mesh=load("res://vehicles/pilot_stand.res")
	stand.rotation.y=-.62
	add_child(stand)
	select(0)
	frame(0)

func select(i):
	if i==selected: return
	if selected>=0: models[selected].hide()
	selected=i
	models[i].show()
	half=Vector2(models[i].width+.16,models[i].axle+1)
	# At the front corner of the driver's door, with both boots on the ground.
	stand.position=Vector3(models[i].width+.83,0,-.62)
	var at:=stand.global_position
	stand.global_position.y=World.height_at(at.x,at.z)

func frame(dt):
	angle+=dt*.16
	if Weather.wetness>0:
		models[selected].paint.set_shader_parameter("sweep",.81-.81*cos(Time.get_ticks_msec()*.0057))
	var offset=Vector3(sin(angle),0,cos(angle))*(5.56+half.y*1.58)
	offset.y=1.34
	eye.position=offset
	eye.look_at(global_position+Vector3.UP*.155)
	# Move the optical centre into the space to the right of the stage card.
	eye.rotate_object_local(Vector3.UP,atan(.186*2*tan(deg_to_rad(eye.fov*.5))*16/9))
