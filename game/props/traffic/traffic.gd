class_name Traffic extends Node3D
## The baker resolves the actual road graph to directed left-lane splines.
## A 256 m tile table gives O(1) candidate lookup, even after a teleport.
const DIR := "res://props/traffic/"
const FLEET := ["lorry","sedan","commuter","mountain","van","suv","sedan","commuter",
	"van","mountain","suv","sedan","commuter","van"]
const COUNT := [6,10,14]
const STRIDE := 12
const INDEX_BYTES := 4097 * 4

class Car extends CharacterBody3D:
	var edge := -1
	var following := -1
	var a: Vector3
	var b: Vector3
	var c: Vector3
	var d: Vector3
	var heading: Vector3
	var deck := -999.0
	var t := 0.0
	var speed := 0.0
	var cruise := 0.0
	var spin := 0.0
	var steer := 0.0
	var radius: float
	var half_length: float
	var half_width: float
	var truck := false
	var id := ""
	var hubs := PackedVector3Array()
	var wheels := MultiMesh.new()
	var tyre_scale := 1.0
	var rider: Node3D
	var lamps := Node3D.new()
	var honked := false

var cars: Array[Car]
var tiles: PackedInt32Array
var data: PackedFloat32Array
var _rng := RandomNumberGenerator.new()
var _cursor := 0
var _horn := AudioStreamPlayer3D.new()
var _cooldown := 0.0
var _waiting: Array[Node3D] = []      ## drivers who lent their car
var _light := StandardMaterial3D.new()
const Lamps := preload("res://world/lamps.gd")
var _rear := StandardMaterial3D.new()
@onready var world := get_node("/root/World")

func _ready() -> void:
	add_to_group("traffic")
	_rng.seed = 4172
	var raw := FileAccess.get_file_as_bytes(DIR+"lanes.bin")
	tiles = raw.slice(0,INDEX_BYTES).to_int32_array()
	data = raw.slice(INDEX_BYTES).to_float32_array()
	_light.emission_enabled = true
	_light.emission = Color("ffe3ae")
	_light.emission_energy_multiplier = 3.2
	_rear.emission_enabled = true
	_rear.emission = Color("b1321d")
	_rear.emission_energy_multiplier = 1.7
	_rear.albedo_color = Color("982a1b")
	_horn.stream = _beep()
	_horn.unit_size = 5
	_horn.max_distance = 36
	add_child(_horn)
	for id: String in FLEET:
		var car := _build(id)
		cars.append(car)
		add_child(car)
		if car.rider: car.rider.pose(1.0,0,false,true,id!="commuter")   # the skeleton only bends inside the tree
		_retire(car)

func _beep() -> AudioStreamWAV:
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_8_BITS
	audio.mix_rate = 11025
	var buf := PackedByteArray()
	for i in 2100:
		var t := float(i)/audio.mix_rate
		var envelope := smoothstep(0,.012,t)*(1.0-smoothstep(.135,.19,t))
		var phase := TAU*t*(398.0+6.0*exp(-t*70.0))
		buf.append(int(26*envelope*(sin(phase)+sin(phase*1.26)+.42*sin(phase*2))) & 255)
	audio.data = buf
	return audio

func _mesh(id: String) -> Mesh:
	return load("res://actors/vehicles/joined/"+id+".res")

func _part(id: String, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _mesh(id)
	m.position = at
	m.visibility_range_end = 260
	parent.add_child(m)
	return m

func _build(id: String) -> Car:
	var car := Car.new()
	car.id = id
	var bike := id == "commuter"
	var jeep := id == "mountain"
	var suv := id == "suv"
	car.truck = id == "lorry"
	car.cruise = _rng.randf_range(.79,.99) if not car.truck else .64
	car.collision_mask = 0
	_part(id,car,Vector3.ZERO)
	var tire := "radial"
	var axles := [-1.23,1.23]
	var track := .732
	var light := Vector3(.53,.706,-2.056)
	car.radius = .31
	car.half_length = 2.04
	car.half_width = .84
	if suv:
		axles = [-1.394,1.394]
		track = .825
		car.radius = .346
		car.half_width = .94
		car.half_length = 2.31
		light *= Vector3(1.127,1.106,1.133)
	elif jeep:
		tire = "jeep_tire"
		axles = [-1.212,1.212]
		track = .814
		car.radius = .39
		car.half_width = .97
		light = Vector3(.559,.993,-1.943)
	elif car.truck:
		tire = "heavy_tire"
		axles = [-2.56,1.527,2.701]
		track = .995
		car.radius = .524
		car.half_length = 3.8
		car.half_width = 1.22
		light = Vector3(.84,1.18,-3.74)
	elif bike:
		tire = "bike_tire"
		axles = [-.68,.68]
		track = 0
		car.radius = .32
		car.half_width = .34
		car.half_length = 1.0
		light = Vector3(0,.919,-.726)
		var rider := preload("res://actors/player/rider.gd").new()
		rider.build(3 if cars.size()!=7 else 4,Color("84877a") if cars.size()!=7 else Color("bda381"))
		rider.view.visibility_range_end = 260
		rider.position = Vector3(0,-.015,.17)
		car.rider = rider
		car.add_child(rider)
	if not bike and not car.truck:
		# The cabins have clear glass, so somebody has to sit at the wheel.
		var driver := preload("res://actors/player/rider.gd").new()
		var look: Array = [[2,"c7bda9"],[4,"8195a2"],[3,"ae9984"],[1,"d5cfc3"]][cars.size()%4]
		driver.build(look[0],Color(look[1]))
		driver.view.visibility_range_end = 75
		driver.view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var seats: Dictionary = preload("res://actors/vehicles/drive.gd").SEATS
		driver.position = seats.get(id,Vector3(.4,.105,.18))
		car.rider = driver
		car.set_meta("style",look[0])
		car.add_child(driver)
	var sides := [1] if bike else [-1,1]
	for z: float in axles:
		for sign_: int in sides:
			car.hubs.append(Vector3(track*sign_,car.radius,z))
	car.wheels.transform_format = MultiMesh.TRANSFORM_3D
	car.wheels.mesh = _mesh(tire)
	car.wheels.instance_count = car.hubs.size()
	car.tyre_scale = 1.116 if suv else 1.0
	var tires := MultiMeshInstance3D.new()
	tires.multimesh = car.wheels
	tires.visibility_range_end = 260
	car.add_child(tires)
	car.add_child(car.lamps)
	for sign_: int in sides:
		var lamp := MeshInstance3D.new()
		var lens := BoxMesh.new()
		lens.size = Vector3(.15 if bike or jeep else .31,.115,.02)
		lens.material = _light
		lamp.mesh = lens
		lamp.position = light*Vector3(sign_,1,1)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		car.lamps.add_child(lamp)
		var tail := MeshInstance3D.new()
		var red := BoxMesh.new()
		red.size = Vector3(.105 if bike else .147,.072,.02)
		red.material = _rear
		tail.mesh = red
		var rear := Vector3(.568,.749,2.011)
		if bike: rear = Vector3(0,.771,.789)
		if jeep: rear = Vector3(.688,.864,1.913)
		if suv: rear *= Vector3(1.127,1.106,1.133)
		if car.truck: rear = Vector3(.868,1.019,3.75)
		tail.position = rear*Vector3(sign_,1,1)
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		car.lamps.add_child(tail)
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(car.half_width*2,2.97 if car.truck else 1.33,car.half_length*2)
	hit.position.y = box.size.y*.5+.14
	hit.shape = box
	car.add_child(hit)
	return car

func _retire(car: Car) -> void:
	car.hide()
	car.collision_layer = 0
	car.edge = -1

## The player drives this one now; the slot returns later as another car.
func hand_over(car: Car) -> void:
	# The driver steps out on the kerb side (traffic keeps left) and waits there for a chat.
	var man: Node3D = load("res://props/characters/villager.tscn").instantiate()
	var look := _rng.randi()
	man.setup(look,&"farmer")
	man.set_meta("role",&"farmer")
	man.set_meta("look",look)
	man.add_to_group("talkable")
	man.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var p := car.position-car.basis.x*(car.half_width+1.1)
	add_child(man)
	man.position = world.ground(p.x,p.z)
	man.rotation.y = car.rotation.y-PI*.5
	man.play(&"idle")
	_waiting.append(man)
	if _waiting.size()>3: _waiting.pop_front().queue_free()
	_retire(car)

func _lane(index: int) -> Vector3:
	return Vector3(data[index],0,data[index+1])

func _enter(car: Car, index: int) -> void:
	car.edge = index
	car.following = int(data[index+4])*STRIDE
	car.a = _lane(index)
	car.b = car.a + _lane(index+2)
	car.deck = data[index+7]
	var j := car.following
	if j < 0 or (car.truck and data[j+5]<6):
		car.following = -1
		car.speed = 0
		return
	car.d = _lane(j)
	car.c = car.d - _lane(j+2)
	car.heading = (car.b-car.a).normalized()
	car.t = 0

func _out_of_sight(at: Vector3, focus: Vector3, cam: Camera3D) -> bool:
	if cam == null: return at.distance_squared_to(focus)>14400
	var delta := at-cam.global_position
	return delta.length_squared()>14400 or delta.dot(cam.global_basis.z)>7

func _spawn(car: Car, focus: Vector3, cam: Camera3D) -> void:
	var tx := int((focus.x+8192)/256)
	var tz := int((focus.z+8192)/256)
	for trial in 12:
		var x := clampi(tx+_rng.randi_range(-1,1),0,63)
		var z := clampi(tz+_rng.randi_range(-1,1),0,63)
		var key := x+64*z
		if tiles[key]==tiles[key+1]: continue
		var j := _rng.randi_range(tiles[key],tiles[key+1]-1)*STRIDE
		if data[j+(9 if car.truck else 8)] < 148: continue
		var at := _lane(j)
		at.y = world.height_at(at.x,at.z)
		var to_focus := focus-at
		var d2 := to_focus.length_squared()
		if d2<625 or d2>42025 or not _out_of_sight(at,focus,cam): continue
		if to_focus.dot(_lane(j+2).normalized())<sqrt(d2)*.54: continue
		var clear := true
		for other in cars:
			if other.edge>=0 and other.position.distance_squared_to(at)<225:
				clear = false
				break
		if not clear: continue
		_enter(car,j)
		car.speed = data[j+6]*car.cruise
		car.honked = false
		car.steer = 0
		car.collision_layer = 2
		_pose(car,0,true)
		car.reset_physics_interpolation()
		car.show()
		return

func _pose(car: Car, dt: float, snap := false) -> void:
	var p := car.a.bezier_interpolate(car.b,car.c,car.d,car.t)
	var tangent := car.a.bezier_derivative(car.b,car.c,car.d,car.t).normalized()
	var change := car.heading.cross(tangent).y
	car.heading = tangent
	var y: float = world.height_at(p.x,p.z)
	var front := p+tangent*1.32
	var back := p-tangent*1.32
	var dy: float = world.height_at(front.x,front.z)-world.height_at(back.x,back.z)
	var next_deck := data[car.following+7]
	if car.deck>-900 or next_deck>-900:
		var h0 := car.deck if car.deck>-900 else float(world.height_at(car.a.x,car.a.z))
		var h1 := next_deck if next_deck>-900 else float(world.height_at(car.d.x,car.d.z))
		y = lerpf(h0,h1,car.t)-.08
		dy = (h1-h0)*2.64/maxf(1,car.a.distance_to(car.d))
	p.y = y + (.088 if data[car.edge+5]>=7 else .066)
	tangent.y = clampf(dy/2.64,-.35,.35)
	var facing := Basis.looking_at(tangent)
	if not snap:
		facing = car.basis.slerp(facing,minf(1,dt*13))
	car.transform = Transform3D(facing,p)
	car.spin = fmod(car.spin-car.speed*dt/car.radius,TAU)
	car.steer = lerpf(car.steer,clampf(change*2.5/maxf(.04,car.speed*dt),-.54,.54),minf(1,dt*9))
	var roll := Basis(Vector3.RIGHT,car.spin).scaled(Vector3.ONE*car.tyre_scale)
	var turn := Basis(Vector3.UP,car.steer)*roll
	for i in car.hubs.size():
		var hub := car.hubs[i]
		car.wheels.set_instance_transform(i,Transform3D(turn if hub.z<0 else roll,hub))

func _drive(car: Car, dt: float, focus: Vector3, mounted: bool) -> void:
	if car.following<0: return
	var speed := data[car.edge+6]*car.cruise
	var gap := 80.0
	var rel := focus-car.position
	var ahead := rel.dot(car.heading)
	var player_blocking := ahead>=0 and ahead<26 and absf(rel.y)<3 and absf(rel.cross(car.heading).y)<car.half_width+(.99 if mounted else .47)
	if player_blocking:
		gap = ahead-car.half_length-(2.7 if mounted else 1.31)
		if gap<4 and not car.honked and _cooldown<=0:
			_horn.position = car.position
			_horn.play()
			_cooldown = 2.5
			car.honked = true
	else:
		car.honked = false
	for other in cars:
		if other==car or other.edge<0: continue
		rel = other.position-car.position
		if rel.length_squared()>900 or absf(rel.y)>3: continue
		ahead = rel.dot(car.heading)
		if ahead<=0 or absf(rel.cross(car.heading).y)>car.half_width+other.half_width+.09: continue
		# At a crossing the earlier pool slot has priority.
		if absf(other.heading.dot(car.heading))<.72 and other.get_index()>car.get_index(): continue
		gap = minf(gap,ahead-car.half_length-other.half_length-1.3)
	var step := car.a.bezier_derivative(car.b,car.c,car.d,car.t).length()
	if data[car.following+4]<0 or (car.truck and data[car.following+9]<1):
		gap = minf(gap,car.position.distance_to(car.d)-.4)
	speed = minf(speed,sqrt(maxf(0,gap)*9.2))
	car.speed = move_toward(car.speed,speed,dt*(6.5 if speed<car.speed else 2.1))
	var travel := minf(car.speed*dt,maxf(0,gap))
	if travel<=.0001 or gap<.024:
		car.speed = 0
		return
	car.t += travel/maxf(.4,step)
	if car.t>=1:
		var over := (car.t-1)*step
		_enter(car,car.following)
		if car.following<0: return
		car.t = minf(.98,over/maxf(.4,3*car.a.distance_to(car.b)))
	_pose(car,dt)

func _physics_process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var target: Node3D = world.focus if is_instance_valid(world.focus) else cam
	if target==null: return
	var focus := target.global_position
	var mounted := target.is_in_group("vehicle")
	var count: int = COUNT[world.quality]
	var night: bool = world.time_of_day<6 or world.time_of_day>18
	_cooldown -= dt
	_cursor = (_cursor+1)%count
	var closest: Car
	var second: Car
	var near := 2025.0
	var far := 2025.0
	for i in cars.size():
		var car := cars[i]
		if car.edge<0:
			if i==_cursor: _spawn(car,focus,cam)
			else: continue
		if car.edge<0: continue
		if car.lamps.visible!=night: car.lamps.visible = night
		var d2 := car.position.distance_squared_to(focus)
		if car.rider:
			var mesh: Mesh = car.rider.distant if d2>=(1600 if car.id=="commuter" else 324) else (car.rider.near_mesh if car.id=="commuter" and d2<100 else car.rider.mid_mesh)
			if car.rider.view.mesh!=mesh: car.rider.view.mesh = mesh
		var finished := car.following<0 or (car.speed==0 and (d2>14400 or data[car.following+4]<0))
		if (i>=count or d2>47089 or finished) and _out_of_sight(car.position,focus,cam):
			_retire(car)
			continue
		_drive(car,dt,focus,mounted)
		if night and world.quality>0 and d2<far:
			if d2<near:
				second = closest
				far = near
				closest = car
				near = d2
			else:
				second = car
				far = d2
	for i in 2:
		var car := closest if i==0 else second
		if car:
			Lamps.put(i+1,car.global_transform.translated_local(Vector3(0,.89,-car.half_length-.1)).rotated_local(Vector3.RIGHT,-.17),26,31)
		else:
			Lamps.off(i+1)
