extends Node3D
var controls_enabled = false
var autopilot = false
var rpm = 900
var redline = 6000
var gear = 1
var manual = false
var speed = 0.0
var s = 0.0
var side = 0.0

static func list():
	return [{"id":"prototype","name":"Stage prototype"}]

func setup(_id):
	var box = MeshInstance3D.new()
	box.mesh=BoxMesh.new()
	box.mesh.size=Vector3(1.7,1.3,3.7)
	box.position.y=.75
	add_child(box)

func speed_kmh():
	return abs(speed)*3.6

func place(t):
	transform=t
	s=Track.locate(position).s
	speed=0
	side=0

func _physics_process(dt):
	if controls_enabled:
		speed=move_toward(speed,35 if autopilot else 35*Input.get_axis("ui_down","ui_up"),10*dt)
		s+=speed*dt
		side+=Input.get_axis("ui_left","ui_right")*dt*7
		transform=Track.pose_at(s,side)
		rpm=900+abs(speed)*130

func ghost_state():
	var q=transform.basis.get_rotation_quaternion()
	return PackedFloat32Array([position.x,position.y,position.z,q.x,q.y,q.z,q.w,0,0])

func show_state(a):
	transform=Transform3D(Basis(Quaternion(a[3],a[4],a[5],a[6])),Vector3(a[0],a[1],a[2]))
