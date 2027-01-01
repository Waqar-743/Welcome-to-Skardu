extends Node3D
## Plays a recorded lap back on the full model, with the engine sound and dust worked out from the motion.
signal gear_changed(gear: int)
signal landed(strength: float)
signal hit(strength: float)

const RATIOS := preload("res://vehicles/rally_car.gd").RATIOS
var model := preload("res://vehicles/model.gd").new()
var half := Vector2.ONE
var speed := 0.
var rpm := 950.
var gear := 1
var throttle := 0.
var brake_amount := 0.
var slip := 0.
var sand := 0.
var mud := false
var on_ground := true
var wading := false
var travel := PackedFloat32Array([0,0,0,0])
var pull := 0.
var splash := preload("res://vehicles/splash.gd").new()

func setup(id: StringName) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(model)
	model.build(id)
	half = Vector2(model.width+.16,model.axle+1.)
	add_child(preload("res://vehicles/effects.gd").new())
	add_child(preload("res://vehicles/car_audio.gd").new())
	add_child(splash)
	add_to_group("vehicle")

func speed_kmh() -> float:
	return speed*3.6

func place_at(run,i: int) -> Vector3:
	var o: int = clampi(i,0,run.frames.size()/run.STRIDE-1)*run.STRIDE
	return Vector3(run.frames.decode_s32(o),run.frames.decode_s32(o+4),run.frames.decode_s32(o+8))*.01

func pose(run,t: float,dt: float) -> void:
	var i := floori(t*15.)
	var f := t*15.-i
	var a := place_at(run,i-1)
	var b := place_at(run,i)
	var c := place_at(run,i+1)
	var d := place_at(run,i+2)
	var state: PackedFloat32Array = run.sample(t)
	if World.deosai:
		var offset: int=clampi(i,0,run.frames.size()/run.STRIDE-1)*run.STRIDE
		var station: float=run.frames.decode_float(offset+24)
		mud = Track.peat[Track.index(station)]!=0 and absf(Track.lateral_at(b.x,b.z))<=Track.half_width+Settings.MAP_RUNOFF
	# Recovery moves the car in one frame, so the curve must not swing across the jump.
	if a.distance_to(b)>4.: a = b
	if c.distance_to(d)>4.: d = c
	var at := c if b.distance_to(c)>4. else b.cubic_interpolate(c,a,d,f)
	global_transform = Transform3D(Basis(Quaternion(state[3],state[4],state[5],state[6]).normalized()),at)
	var v := (c-b).length()*15. if b.distance_to(c)<4. else 0.
	var was := speed
	speed = lerpf(speed,v,1.-exp(-dt*9.))
	pull = lerpf(pull,(speed-was)/maxf(dt,.001),1.-exp(-dt*6.))
	throttle = clampf(.42+pull*.24,0.,1.) if pull>-1.2 else 0.
	brake_amount = 1. if pull<-3. else 0.
	var turning: float = speed*RATIOS[gear]*145.
	if turning>4750. and gear<5:
		gear += 1
		gear_changed.emit(gear)
	elif turning<2700. and gear>1: gear -= 1
	rpm = lerpf(rpm,clampf(speed*RATIOS[gear]*145.,1000.,5500.),1.-exp(-dt*12.))
	var side := global_basis.x.dot((c-b).normalized()) if v>3. else 0.
	slip = lerpf(slip,smoothstep(.12,.45,absf(side)),1.-exp(-dt*8.))
	on_ground = false
	for k in 4:
		var p := global_transform*Vector3(model.width if k%2 else -model.width,-.64,-model.axle if k<2 else model.axle)
		travel[k] = clampf(World.height_at(p.x,p.z)-p.y,-.25,.32)
		if travel[k]>-.24: on_ground = true
	model.animate(state[7],state[8],travel)
	# Dirt follows the point in the lap, also after a skip.
	model.set_grime(t*15.*run.STRIDE/maxf(1.,run.frames.size()))
