extends Node3D
## Keep one camera and the four visual assemblies, without engines or physics.
var brake_amount := 0.0
var gear := 0
var rpm := 0.0
var half := Vector2.ONE
var models := []
var panoramas := []
var eye := Camera3D.new()
var phase := 0.
var reveal := 0.
var settle := 0.
var travel := PackedFloat32Array([0.,0.,0.,0.])
var locked := false
var selected := -1
var stand := MeshInstance3D.new()   ## the player beside the car

func speed_kmh():
	return 0.0

func prepare(catalog):
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform=Track.pose_at(12).translated_local(Vector3.UP*.64)
	add_to_group("vehicle")
	eye.far=40000
	eye.fov=Settings.MENU_FOV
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

# Counter the body travel at the axles so all four tyres stay planted.
func suspension(rise: float):
	models[selected].position.y=rise
	travel.fill(-rise)
	models[selected].animate(0.,0.,travel)

func select(i):
	if i==selected: return
	if selected>=0:
		suspension(0.)
		models[selected].hide()
		settle=Settings.MENU_SETTLE
	selected=i
	models[i].show()
	half=Vector2(models[i].width+.16,models[i].axle+1)
	# At the front corner of the driver's door, with both boots on the ground.
	stand.position=Vector3(models[i].width+.83,0,-.62)
	var at:=stand.global_position
	stand.global_position.y=World.height_at(at.x,at.z)

func frame(dt):
	if locked: dt=0.
	phase=fmod(phase+dt*Settings.MENU_DRIFT,TAU)
	var angle:=Settings.MENU_ANGLE+Settings.MENU_ARC*sin(phase)
	if settle>0.:
		settle=maxf(0.,settle-dt)
		var f:=settle/Settings.MENU_SETTLE
		suspension(-Settings.MENU_COMPRESSION*f*f*cos((1.-f)*TAU))
	if Weather.wetness>0:
		models[selected].paint.set_shader_parameter("sweep",.81-.81*cos(Time.get_ticks_msec()*.0057))
	# Keep the same lens and eye when the wheelbase changes.
	var size_px:=get_viewport().get_visible_rect().size
	var aspect:=size_px.x/maxf(size_px.y,1.)
	# Centred cover of a 7:3 negative: projected height is max(H,3W/7),
	# so tan(vertical FOV/2) scales by H/max(H,3W/7). Yaw is invariant.
	var lens:=tan(deg_to_rad(Settings.MENU_FOV*.5))
	reveal=minf(1.,reveal+dt/maxf(.001,Settings.MENU_PULLBACK))
	var fit:=minf(1.,(7./3.)/aspect)
	# Only after the photograph is gone, give the pickup room on tall windows.
	fit*=lerpf(1.,maxf(1.,(16./9.)/aspect),smoothstep(0.,1.,reveal))
	eye.fov=rad_to_deg(2.*atan(lens*fit))
	var offset=Vector3(sin(angle),0,cos(angle))*Settings.MENU_DISTANCE
	offset.y=1.34
	eye.position=offset
	eye.look_at(global_position+Vector3.UP*.155)
	# Move the optical centre into the space to the right of the stage card.
	eye.rotate_object_local(Vector3.UP,atan(Settings.MENU_FRAME*2.*lens*16./9.))

func opening(i: int):
	select(i)
	phase=0.
	reveal=0.
	settle=0.
	suspension(0.)
	frame(0.)
