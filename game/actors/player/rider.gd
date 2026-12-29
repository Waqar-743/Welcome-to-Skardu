extends Node3D

const BIKE_OFFSET = Vector3(0,0,0)
const JEEP_OFFSET = Vector3(0,0,0)
const DIR = "res://props/characters/"
const JOINTS = ["Pelvis","Spine","Head","LThigh","LShin","LArm","LForearm","RThigh","RShin","RArm","RForearm","LFoot","RFoot","LHand","RHand"]
const PARENTS = [-1,0,1,0,3,1,5,0,7,1,9,4,8,6,10]
const REST = [Vector3(0,.9,0),Vector3(0,1.04,0),Vector3(0,1.47,0),
	Vector3(-.1,.9,0),Vector3(-.11,.46,0),Vector3(-.194,1.37,0),Vector3(-.26,1.09,.015),
	Vector3(.1,.9,0),Vector3(.11,.46,0),Vector3(.194,1.37,0),Vector3(.26,1.09,.015),
	Vector3(-.114,.08,0),Vector3(.114,.08,0),Vector3(-.28,.786,-.051),Vector3(.28,.786,-.051)]
var rig := Skeleton3D.new()
var view := MeshInstance3D.new()
var near_mesh: ArrayMesh
var mid_mesh: ArrayMesh
var distant: ArrayMesh
var phase := .23
var time := 0.
var vertical := 0.
var landing := 0.
var airborne := false
var action := &"idle"
var gaze := 0.
var mouth := 0.
var cloth := ShaderMaterial.new()
var joints := PackedVector4Array()
# Speed (m/s), steps/min, stride (m), support fraction, forward lean,
# pelvic yaw amplitude and shoulder excursion (degrees). Stride = 120*v/c.
enum { SPEED, CADENCE, LENGTH, SUPPORT, LEAN, YAW, SWING }
const GAITS = {
	"stroll": [.96, 96., 1.20, .62, 2., 3., 11.],
	"walk": [1.70, 120., 1.70, .59, 4., 6., 20.],
	"jog": [3., 160., 2.25, .34, 8., 7., 29.],
	"sprint": [5.40, 180., 3.60, .26, 13., 9., 40.],
	"start": [.90, 100., 1.08, .63, 10., 4., 14.],
	"stop": [.80, 96., 1., .65, -3., 3., 10.],
	"turn": [.48, 120., .48, .60, 3., 7., 10.],
	"uphill": [1.45, 120., 1.45, .61, 11., 5., 22.],
	"downhill": [1.50, 125., 1.44, .61, 1., 5., 16.],
	"stairs": [.84, 112., .90, .65, 12., 4., 17.],
	"elder": [1.05, 105., 1.20, .64, 6., 3., 11.],
	"child": [1.35, 135., 1.20, .60, 4., 6., 23.]
}
var gait := PackedFloat32Array(GAITS.walk)
var style_id := 0
var stair_time := 0.
var grade := 0.
var turning := 0.
var effort := 0.
var previous_speed := 0.
var last_yaw := 0.
var step_motion := 0.
var shift_time := 0.
var last_origin := Vector3.INF

func _profile(dt: float, speed: float) -> void:
	var heading := global_rotation.y
	var rate := wrapf(heading - last_yaw, -PI, PI) / maxf(dt, .001)
	if last_origin.distance_squared_to(global_position) > 1.:
		rate = 0.
		previous_speed = speed
		locks.fill(false)
	last_origin = global_position
	last_yaw = heading
	var ease := 1. if previous_pose.is_empty() else 1. - exp(-12. * dt)
	turning = lerpf(turning, clampf(rate, -4., 4.), ease)
	effort = lerpf(effort, clampf((speed - previous_speed) / maxf(dt * 4., .001), -1., 1.), ease)
	previous_speed = speed
	stair_time = maxf(0., stair_time - dt)
	var slow: Array = GAITS.stroll if speed < 1.7 else (GAITS.walk if speed < 3. else GAITS.jog)
	var fast: Array = GAITS.walk if speed < 1.7 else (GAITS.jog if speed < 3. else GAITS.sprint)
	var u := clampf(inverse_lerp(slow[SPEED], fast[SPEED], speed), 0., 1.)
	var special: Array = GAITS.start if effort > 0. else GAITS.stop
	var weight := absf(effort) * (1. - smoothstep(.9, 2.4, speed))
	if stair_time > 0.:
		special = GAITS.stairs
		weight = 1.
	elif absf(turning) > .5 and speed < 1.5:
		special = GAITS.turn
		weight = smoothstep(.5, 3., absf(turning))
	elif absf(grade) > .04:
		special = GAITS.uphill if grade > 0. else GAITS.downhill
		weight = smoothstep(.04, .26, absf(grade)) * (1. - smoothstep(1.7, 3., speed))
	elif style_id == 1 or scale.y < .9:
		special = GAITS.elder if style_id == 1 else GAITS.child
		weight = 1. - smoothstep(1.65, 2.6, speed)
	for k in gait.size():
		var target := lerpf(lerpf(slow[k], fast[k], u), special[k], weight)
		gait[k] = lerpf(gait[k], target, ease)
	# The controller owns actual displacement. Recompute stride under load.
	gait[LENGTH] = speed * 120. / gait[CADENCE]

# Local Euler limits in degrees (YXZ). Positive X lifts the thigh towards -Z.
# Wrist X is flexion, Z is deviation. Forearm roll accommodates the handlebar.
const HIP = [Vector3(-34,-50,-40), Vector3(89,50,40)]
const KNEE = [Vector3(-140,0,0), Vector3.ZERO]
const ANKLE = [Vector3(-55,-35,-30), Vector3(36,35,30)]
const ARM = [Vector3(-65,-90,-65), Vector3(88,90,65)]
const ELBOW = [Vector3(0,-85,-45), Vector3(88,85,45)]
const WRIST = [Vector3(-60,-80,-20), Vector3(65,80,20)]
const LIMITS = [
	[Vector3(-15,-20,-15), Vector3(15,20,15)],
	[Vector3(-40,-40,-25), Vector3(25,40,25)],
	[Vector3(-45,-65,-35), Vector3(50,65,35)],
	HIP,KNEE,ARM,ELBOW,HIP,KNEE,ARM,ELBOW,ANKLE,ANKLE,WRIST,WRIST
]
var previous_pose: Array[Quaternion] = []

func _constrain(dt: float) -> void:
	var first := previous_pose.is_empty()
	var threshold := cos(minf(1.57,8.25 * dt))
	for i in JOINTS.size():
		var q := rig.get_bone_pose_rotation(i)
		var e := q.get_euler() * (180. / PI)
		var bounded := e.clamp(LIMITS[i][0], LIMITS[i][1])
		if e != bounded:
			q = Quaternion.from_euler(bounded * (PI / 180.))
			rig.set_bone_pose_rotation(i, q)
		if first:
			previous_pose.append(q)
		elif absf(previous_pose[i].dot(q)) < threshold:
			q = previous_pose[i].slerp(q, 16.5 * dt / previous_pose[i].angle_to(q))
			# Recheck the Euler envelope after quaternion interpolation.
			var soft := q.get_euler() * (180. / PI)
			q = Quaternion.from_euler(soft.clamp(LIMITS[i][0], LIMITS[i][1]) * (PI / 180.))
			rig.set_bone_pose_rotation(i, q)
		previous_pose[i] = q

var locks: Array[bool] = [false, false]
var settling := [0., 0.]


func _ready():
	if not near_mesh:
		build(0,Color("e5d6bb"))

func build(style:int,dye:Color):
	style_id = style
	if not rig.get_parent():
		add_child(rig)
		for i in JOINTS.size():
			rig.add_bone(JOINTS[i])
			var parent:int=PARENTS[i]
			if parent>=0:
				rig.set_bone_parent(i,parent)
			var pivot:Vector3=REST[i]-REST[parent] if parent>=0 else REST[i]
			rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,pivot))
		rig.reset_bone_poses()
		rig.add_child(view)
		view.custom_aabb=AABB(Vector3(-.9,-.3,-.95),Vector3(1.8,2.4,1.9))
		joints.resize(JOINTS.size()*3)
	var material=cloth
	material.shader=load(DIR+"wool.gdshader")
	material.set_shader_parameter("weave",load(DIR+"linen.webp"))
	material.set_shader_parameter("folds",load(DIR+"folds.webp"))
	material.set_shader_parameter("shade",load(DIR+"shade.webp"))
	material.set_shader_parameter("dye",dye)
	material.set_shader_parameter("eye_height",1.613 if style==7 else 1.604)
	material.set_shader_parameter("portrait",load(DIR+"portrait.webp"))
	material.set_shader_parameter("complexion",load(DIR+"complexion.webp"))
	view.material_override=material
	_send_joints()
	near_mesh=load(DIR+"person"+str(style)+"0.res")
	view.mesh=near_mesh
	if style:
		mid_mesh=load(DIR+"person"+str(style)+"1.res")
		distant=load(DIR+"person"+str(style)+"2.res")
		view.visibility_range_end=110

func set_mouth(amount:float):
	mouth=clampf(amount,0,1)
	cloth.set_shader_parameter("mouth",mouth)

# The shader bends the figure itself; see props/tools/bake_skin.gd.
func _send_joints() -> void:
	for i in JOINTS.size():
		var t := rig.get_bone_global_pose(i)
		var b := t.basis
		var o := t.origin - b * (REST[i] as Vector3)
		joints[i * 3] = Vector4(b.x.x, b.y.x, b.z.x, o.x)
		joints[i * 3 + 1] = Vector4(b.x.y, b.y.y, b.z.y, o.y)
		joints[i * 3 + 2] = Vector4(b.x.z, b.y.z, b.z.z, o.z)
	cloth.set_shader_parameter("joints", joints)

func turn(i: int, x: float, y: float, z: float, weight: float) -> void:
	var q := Quaternion.from_euler(Vector3(x, y, z))
	if weight < 1.:
		q = rig.get_bone_pose_rotation(i).slerp(q, weight)
	rig.set_bone_pose_rotation(i, q)

# Six local joint quaternions followed by pelvis and swing-foot channels.
const STRIDE := 29
const CLIPS = preload("res://props/characters/motion.res")
static var idle_track: PackedFloat32Array = CLIPS.get_meta("idle")
static var talk_track: PackedFloat32Array = CLIPS.get_meta("talk")
static var walk_track: PackedFloat32Array = CLIPS.get_meta("walk")
static var run_track: PackedFloat32Array = CLIPS.get_meta("run")
const TRACK_JOINTS = [1,2,5,6,9,10]

func _sample(data: PackedFloat32Array, f: float, channel: int) -> float:
	var n := data.size() / STRIDE
	var x := fposmod(f,1.) * n
	var frame := floori(x)
	return lerpf(data[frame*STRIDE+channel],data[((frame+1)%n)*STRIDE+channel],x-frame)

func _rotation(data: PackedFloat32Array, f: float, track: int) -> Quaternion:
	var n := data.size() / STRIDE
	var x := fposmod(f,1.) * n
	var frame := floori(x)
	var a := frame*STRIDE+track*4
	var b := ((frame+1)%n)*STRIDE+track*4
	return Quaternion(data[a],data[a+1],data[a+2],data[a+3]).slerp(
		Quaternion(data[b],data[b+1],data[b+2],data[b+3]),x-frame)

func _gait(f: float, channel: int, run: float) -> float:
	if run <= 0.:
		return _sample(walk_track,f,channel)
	if run >= 1.:
		return _sample(run_track,f,channel)
	return lerpf(_sample(walk_track,f,channel),_sample(run_track,f,channel),run)

func _limb(f: float, k: int, run: float) -> Quaternion:
	if run <= 0.:
		return _rotation(walk_track,f,k)
	if run >= 1.:
		return _rotation(run_track,f,k)
	return _rotation(walk_track,f,k).slerp(_rotation(run_track,f,k),run)

func _capture(stride: float, run: float, blend: float, fixed_arms: bool):
	var rest := talk_track if action == &"talk" else idle_track
	var t := time * 20. / (rest.size() / STRIDE)
	var chest := Quaternion.IDENTITY
	var frequency := gait[CADENCE] / 120.
	for k in TRACK_JOINTS.size():
		var i: int = TRACK_JOINTS[k]
		if fixed_arms and k >= 2:
			continue
		var q := _rotation(rest,t,k) if stride < 1. else Quaternion.IDENTITY
		if stride > 0.:
			# Delay after the trunk in seconds, so the lag survives a pace change.
			var lag := .0 if k < 2 else (.018 if k % 2 == 0 else .042)
			var f := phase - lag * frequency
			var motion := _limb(f,k,run)
			if k >= 2:
				# The capture was retargeted onto hanging sleeves. Recenter its
				# forward bias and restore the small elbow bend at rest.
				var e := motion.get_euler()
				if k % 2 == 0:
					# Retain the shoulder's timing, but oppose the ipsilateral
					# leg in the running take (its raw right arm flares out).
					var ankle := _gait(f + (.5 if k == 4 else 0.),28,run)
					var arc := lerpf((e.x - .18) / .13, ankle / .38, smoothstep(.0,.55,run))
					e.x = clampf(arc,-1.1,1.1) * deg_to_rad(gait[SWING]) - .09 - run * .18
					var pump := clampf((_gait(f + (.5 if k == 4 else 0.),28,1.) - .07) / .29,-1.,1.)
					e.x = lerpf(e.x,pump * deg_to_rad(gait[SWING] + 11.) - .18,running)
					e.y = lerpf(e.y,0.,run * .78)
					e.z = lerpf(e.z,.035 * (-1. if k == 2 else 1.),run * .8)
				else:
					var bend := smoothstep(1.8,3.,previous_speed)
					var trail := _gait(f + (.5 if k == 5 else 0.),28,1.)
					var elbow := clampf(1.15 + e.x * .16 + .42 * (trail - .07),1.09,1.49)
					e.x = lerpf(clampf(.32 + e.x * .42,.18,.5),elbow,bend)
					e.y *= 1. - .88 * bend
					e.z *= 1. - .84 * bend
				motion = Quaternion.from_euler(e)
			q = q.slerp(motion,stride)
		if i == 1:
			var pitch := stride * (lerpf(.06,.165,run) - deg_to_rad(gait[LEAN]) + walking * .016)
			var bank := turning * (.012 + .028 * run)
			var opposition := Quaternion.IDENTITY.slerp(pelvis.inverse(),.48)
			chest = Quaternion.from_euler(Vector3(pitch,0.,bank)) * opposition * q
			q = pelvis.inverse() * chest
		elif i == 2:
			q = Quaternion(Vector3.UP,gaze) * q.slerp(chest.inverse(),stride * .68)
		rig.set_bone_pose_rotation(i,rig.get_bone_pose_rotation(i).slerp(q,blend))

func pose(dt: float, speed: float, air: bool, ride: bool, jeep: bool) -> void:
	# Traffic constructs its seated rider before attaching it to the tree.
	if ride:
		last_origin = Vector3.INF
		turning = 0.
		effort = 0.
	else:
		_profile(dt, speed)
	var motion := maxf(speed,absf(turning) * .19)
	walking = smoothstep(.42,1.38,speed) * (1. - smoothstep(1.72,2.68,speed))
	running = smoothstep(2.15,3.,speed)
	var stride := smoothstep(0.,.85,motion)
	var run := smoothstep(1.85,4.25,speed)
	phase = fposmod(phase + gait[CADENCE] / 120. * dt * smoothstep(0.,.24,motion),1.)
	step_motion = -.008 * cos(phase * TAU * 2.) * stride if not air else 0.
	time += dt
	cloth.set_shader_parameter("grip", 1. if ride else (.66 + .24*run))
	cloth.set_shader_parameter("wrist_turn", 0.)
	if view.mesh == near_mesh:
		var tick := fposmod(time + .37 * sin(time * .93), 4.73)
		var blink := smoothstep(.0, .074, tick) * (1. - smoothstep(.086, .211, tick))
		cloth.set_shader_parameter("blink", blink)
		cloth.set_shader_parameter("look", Vector2(-.048*gaze+.014*sin(floor(time*1.32)*7.), .009*cos(floor(time*.88)*3.)))

	if airborne and not air:
		landing = 1.
	airborne = air
	landing = maxf(0., landing - dt * 5.)
	var sit := action == &"sit"
	var shop := action == &"stand_shop"
	var blend := 1. - exp(-15. * dt)
	var breath := sin(time * 2.23)
	var rest := talk_track if action == &"talk" else idle_track
	var t := time * 20. / (rest.size() / STRIDE)
	var shift := sin(time * .77 + .66 * sin(time * 1.1))
	var sway := lerpf(_sample(rest,t,24),_gait(phase,24,run)*.44,stride)
	var offset := Vector3(sway,-.01-.052*landing+_sample(rest,t,25)*(1.-stride),0.)
	var lean := -.052 - .117 * run - .15 * landing
	if sit:
		offset = Vector3(.012 * shift, .45 / scale.y + .088 - .9, .012)
		lean = -.295 - .157 * shift
	elif ride:
		offset = JEEP_OFFSET if jeep else BIKE_OFFSET
		lean = -.23 if not jeep else 0.
	pelvis = Quaternion.IDENTITY
	if air or ride or sit:
		locks.fill(false)
	else:
		var twist := -cos(phase * TAU) * deg_to_rad(gait[YAW]) * stride
		pelvis = Quaternion(Vector3.UP,twist)
		offset.z -= .043 * effort
		offset.x += .021 * effort * cos(phase * TAU)
		offset.y += stride * (.76 * _gait(phase,25,run) - .035 - run * .034)
		for j in 2:
			settling[j] = minf(1.,settling[j] + dt * 6.)
		# The captured run's height channel peaks during flight. Restore
		# the excursion lost when retargeting to the shorter leg.
		offset.y = lerpf(offset.y, -.018 + 1.34 * _gait(phase,25,1.), running)
		var left := _support(0,stride,offset)
		var right := _support(1,stride,offset)
		var settle: float = compression[0] + compression[1]
		var correction := lerpf(minf(left,right),settle,running)
		var main := 0 if phase < .5 else 1
		correction = lerpf(correction,compression[main],walking * weights[main])
		offset.y += clampf(correction,-.18,.12)
	rig.set_bone_pose_rotation(0,pelvis)
	rig.set_bone_pose_position(0, REST[0] + offset)
	if air or ride or sit:
		turn(1, lean - (.0 if ride else .014 * breath), 0, 0, blend)
		turn(2, -.52 * lean, gaze, 0, blend)
	else:
		_capture(stride,run,blend,shop)
	for j in 2:
		var s := 2 * j - 1
		var i := 3 + j * 4
		var lag := phase - .074 * gait[CADENCE] / 120.
		var follow := _limb(lag,2 + j * 2,run)
		var flex := -.08 + stride * follow.x * .38
		if ride or sit or shop or air:
			flex = 0.
		turn(13+j,flex,1.33 * s if ride and not jeep else 0.,.055 * s,blend)
		var arm := 0.
		var elbow := 0.
		var twist := .09 * s
		var spread := -.039 * s
		var inward := 0.
		if air or ride:
			var thigh := 1.53 if jeep else .887
			var knee := -.95 if jeep else -1.803
			if air:
				thigh = (.82 if j else .26) if vertical > 0 else .28 * s
				knee = -.84 if vertical > 0 else -.43
				arm = -.48 * s
				elbow = .55
				spread = .31 * s
			else:
				arm = .77 if jeep else .817
				elbow = 1.08 if jeep else .791
				if not jeep:
					twist = -.075 * s
					spread = .029 * s
			turn(i, thigh, 0, s * (.14 if jeep else .204) if ride else 0., blend)
			turn(i + 1, knee, 0, 0, blend)
			turn(11 + j, .738 if ride and not jeep else 0., 0, 0, blend)
		else:
			_plant(j, i, s, stride, run, offset, sit)
			if sit:
				arm = .53 + .095 * shift + .05 * s
				elbow = .74 - .08 * s + .045 * breath
				twist = (.24 + .07 * shift) * s
				inward = (-.11 + .105 * shift) * s
			elif shop:
				arm = -.67 + .03 * breath
				twist = s * .34
				spread = -.095 * s
				elbow = .48 + .06 * s
				inward = -.70 * s
			else:
				continue
		turn(i + 2, arm, twist, spread, blend)
		turn(i + 3, elbow, 0, inward, blend)
	_constrain(dt)
	_send_joints()
	_soft_parts(dt,speed,stride,run,air or ride or sit)

## Shoe soles and the hem follow the body; the shader does the bending.
func _soft_parts(dt: float, speed: float, stride: float, run: float, still: bool) -> void:
	var want := Vector2.ZERO if still else Vector2(bends[0],bends[1])
	toes = toes.lerp(want,1. - exp(-30. * dt))
	cloth.set_shader_parameter("toes",toes)
	# A damped pendulum (about 1.4 Hz) pushed by speed, turning and each step.
	var step := minf(dt,.05)
	var pull := Vector2.ZERO
	if not still:
		pull = Vector2(.030 * sin(phase * TAU) * stride - .012 * turning,
			.012 * speed + (.022 + .020 * run) * stride * sin(phase * TAU * 2.) - .05 * effort)
	hem_speed += ((pull - hem) * 78. - hem_speed * 7.) * step
	hem = (hem + hem_speed * step).clamp(Vector2(-.10,-.09),Vector2(.10,.16))
	cloth.set_shader_parameter("sway",Vector3(hem.x,hem.y,.004 * stride + .010 * run))

# Each foot retains a world-space ankle and ground normal until push-off.
# Probe only in late swing and at touchdown. Reuse the plane during support.
var anchors: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var normals: Array[Vector3] = [Vector3.UP, Vector3.UP]
var targets := [Vector3.ZERO, Vector3.ZERO]
var weights := [0., 0.]
var support_end := [.4, .4]
var walking := 0.
var running := 0.
var pitches := [0.,0.]
var rolls := [0., 0.]
var bends := [0., 0.]
var toes := Vector2.ZERO
var hem := Vector2.ZERO
var hem_speed := Vector2.ZERO
var compression: Array[float] = [0., 0.]
var probe := PhysicsRayQueryParameters3D.new()
var pelvis := Quaternion.IDENTITY

func _touch(j: int, point: Vector3) -> void:
	var origin := to_global(point)
	var up := Vector3.UP
	probe.from = origin + up * .46
	probe.to = origin - up * .58
	probe.collision_mask = 3
	var hit := get_world_3d().direct_space_state.intersect_ray(probe)
	if not hit.is_empty() and hit.normal.y > .62:
		origin.y = hit.position.y
		up = hit.normal
	anchors[j] = origin + up * (.08 * scale.y)
	normals[j] = up

func _support(j: int, stride: float, offset: Vector3) -> float:
	var f := fposmod(phase + .5 * j, 1.)
	var side := 2 * j - 1
	var length := gait[LENGTH]
	# Foot-flat occupies the middle of the physical support interval. During
	# terminal stance raise the heel about the toe, then give the limb to FK.
	var flat := minf(gait[SUPPORT] * .65, .56 / maxf(length,.1))
	var forward := lerpf(.5 * flat * length,minf(.389,.229 * length),walking)
	flat = lerpf(flat,.35,walking)
	var idle := stride < .02
	if idle and rolls[j] > 0.:
		locks[j] = false
	var begin: bool = not locks[j] and (f < flat or idle)
	if begin:
		support_end[j] = flat
		var z := f * length - forward if not idle else .053 * side
		_touch(j, Vector3(.114 * side, 0., z))
		locks[j] = true
		settling[j] = 0. if idle and not previous_pose.is_empty() else 1.
	var contact_end: float = support_end[j]
	var release := contact_end + .208 * walking
	var off := release + lerpf(.14,.065,walking)
	var late := smoothstep(release, off, f) if not idle else 0.
	if f >= off and not idle:
		locks[j] = false
	var w: float = (1. - late) * settling[j] if locks[j] else 0.
	# Match the *next* ground plane before accepting load. Ease the ankle
	# down over the last sixth of swing, including on a change of grade.
	var approaching: bool = not locks[j] and f >= .82
	if approaching:
		w = smoothstep(.82, 1., f)
		var reach_z := -forward - minf(.016,(1. - f) * length)
		_touch(j, Vector3(.114 * side, 0., reach_z))
	var local: Vector3 = to_local(anchors[j])
	var rocker := smoothstep(contact_end, contact_end + .16, f) * stride * .88 if not approaching and not idle else 0.
	# Rotate the shoe about a fixed heel, then the forefoot. The ankle
	# moves on a circle during both rockers. Flat-sole anchors stay put.
	# A quicker rollover keeps the ankle inside its dorsiflexion limit
	# as the running shin passes over the ball of the foot.
	if not approaching and not idle:
		var push := clampf((f - contact_end)/.095,0.,1.)
		rocker += .21 * running * sin(PI * push)
	var toe := 1.18 * pow(clampf((f - .35)/.24,0.,1.),1.8)
	var heel := .349 * (1. - smoothstep(.0,.085,f))
	if approaching:
		heel = .349
		toe = 0.
	rocker = lerpf(rocker,toe - heel,walking) if not idle else 0.
	var pivot := -.075 if rocker < 0. else lerpf(.16,.19,walking + running)
	local.y += pivot * sin(rocker) + .08 * (cos(rocker) - 1.)
	local.z -= .08 * sin(rocker) + pivot * (1. - cos(rocker))
	# Overextended supports can occur after an abrupt change of direction.
	# Roll out of them rather than dragging the ankle or stretching the leg.
	var hip: Vector3 = REST[0] + offset + pelvis * (Vector3.RIGHT * .1 * side)
	var d := local - hip
	var radius := sqrt(d.x*d.x + d.z*d.z)
	w *= 1. - smoothstep(.39 + .052 * walking,.53,radius)
	if w == 0. and radius >= .53:
		locks[j] = false
	targets[j] = local
	weights[j] = w
	rolls[j] = absf(rocker)
	pitches[j] = -rocker
	bends[j] = clampf(rocker * .45,0.,.5) * w
	# With flight between supports, use knee compression to drive the
	# pelvis along the slope. A fixed root height straightens the knee
	# abruptly as the support passes behind the hip at running speed.
	var leg := .772 + .023 * minf(1.,radius * radius / .0784)
	var desired := local.y + sqrt(maxf(0.,leg * leg - radius * radius))
	if walking > 0. and w > 0.:
		# Prescribe soft-knee shortening on the stance leg. Near extension,
		# solving height from cos(knee) avoids the inverse-cosine singularity.
		var flex := .09 + .22 * smoothstep(0.,.12,f) * (1. - smoothstep(.12,.31,f))
		var support_y := local.y + sqrt(maxf(.01,.338 + .3344 * cos(flex) - radius * radius))
		# As the heel rises, hand the pelvis over to the incoming leg.
		var transfer := .846 + .053 * pow(sin(TAU * f),2.)
		desired = lerpf(desired,lerpf(support_y,minf(support_y,transfer),smoothstep(.34,.46,f)),walking)
	compression[j] = (desired - hip.y) * w
	var reach := local.y + sqrt(maxf(0., .813 * .813 - radius * radius)) - hip.y
	return minf(0., reach) * w

func _plant(j: int, i: int, s: int, stride: float, run: float, offset: Vector3, sit: bool) -> void:
	var f := fposmod(phase + j * .5, 1.)
	var hip: Vector3 = REST[0] + offset + pelvis * (Vector3.RIGHT * .1 * s)
	var d: Vector3 = targets[j] - hip
	var w: float = weights[j]
	if sit:
		d = Vector3(.062 * s, -.82 - offset.y, -.454 + s * .084)
		w = 1.
	# Project out the two small lateral offsets in the rest bones. Solve in
	# a sagittal plane, then undo the parent's twist in local joint space.
	var lateral := .014 * s
	var height := sqrt(maxf(.001, d.y*d.y + d.x*d.x - lateral*lateral))
	var roll := atan2(d.x,-d.y) - atan2(lateral,height)
	var length := clampf(sqrt(height*height + d.z*d.z), .30, .8196)
	var thigh := atan2(-d.z,height) + acos(clampf((length*length + .0492)/(.88*length),-1.,1.))
	var knee := -acos(clampf((length*length - .338)/.3344,-1.,1.))
	var ground := Quaternion.IDENTITY
	if not sit:
		ground = Quaternion(Vector3.UP, global_basis.orthonormalized().transposed() * normals[j])
		ground *= Quaternion(Vector3.RIGHT, pitches[j])
	if w < 1.:
		# Retarget the recorded ankle channels into hip flexion and knee
		# shortening. In recovery the thigh leads and the shin follows it,
		# independent of the world anchor left behind by the runner.
		var u := clampf((f - support_end[j]) / (1. - support_end[j]),0.,1.)
		var arc := sin(PI * u)
		var lift := maxf(0.,_gait(f,26,run)) * (1. + .8 * run)
		var toe := clampf(_gait(f,27,run),-1.04,.32)
		var knee_fk := -.25 - sqrt(lift) * (2.4 - .19 * walking + .65 * run) * arc
		var hip_fk := atan2(-_gait(f,28,run), .78) - .46 * knee_fk
		var reach := minf(.36,.325 * gait[SUPPORT] * gait[LENGTH])
		var advance := atan2(reach,.75)
		var transition := smoothstep(.0,.32,u) * (1. - smoothstep(.67,1.,u))
		var swing := lerpf(-advance,advance,smoothstep(.15,.82,u)) - .46 * knee_fk
		var drive := lerpf(swing,hip_fk,transition * .84)
		# Retarget the recorded lift and fore-aft excursion. Straighten the
		# lower leg before heel strike and fold it behind the running thigh.
		# Keep the forefoot clear as the shin swings past vertical.
		var push := smoothstep(.48,.60,f) * (1. - smoothstep(.61,.715,f))
		drive -= walking * push * .102
		toe *= 1. - walking * .76 * smoothstep(.665,.805,f) * (1. - smoothstep(.83,.91,f))
		var finish := smoothstep(.76,.98,f)
		knee_fk = lerpf(knee_fk,-.09,walking * finish)
		if running > 0.:
			var fold := clampf(_gait(f,26,1.) / .16,0.,1.)
			var advance_knee := smoothstep(.29,.71,f)
			var swing_knee := -.41 - lerpf(1.34,1.69,run) * fold
			var drive_hip := lerpf(-.29,lerpf(.81,1.10,run),advance_knee)
			drive_hip += .23 * (-_gait(f,28,1.) + .05)
			drive_hip = lerpf(drive_hip,.52,smoothstep(.715,.925,f))
			knee_fk = lerpf(knee_fk,swing_knee,running)
			drive = lerpf(drive,drive_hip,running)
		var extra := .32 if stair_time > 0. else 0.
		thigh = lerpf(.12 + stride * (drive - .12 + extra * arc), thigh, w)
		knee = lerpf(lerpf(-.25,knee_fk - extra * arc,stride),knee,w)
		roll *= w
		var swing_pitch := lerpf(toe * stride * arc,thigh + knee - .30,push * walking)
		ground = Quaternion(Vector3.RIGHT,swing_pitch).slerp(ground,w)
		# Blending rotations can briefly lower the sole below both input
		# poses. Preserve its fore-aft arc while shortening the swing leg.
		var up := global_basis.orthonormalized().transposed() * normals[j]
		var shoe := ground.inverse() * up
		var sole := .08 * shoe.y + maxf(.19 * shoe.z,-.075 * shoe.z)
		var z := -.44 * sin(thigh) - .38 * sin(thigh + knee)
		var plane := to_local(anchors[j]) if w > 0. else up * .08
		var tangent := up.x * (.114 * s - plane.x) + up.z * (z + hip.z - plane.z)
		var available := hip.y - plane.y + (tangent + .08 - sole) / maxf(.60,up.y)
		available -= running * .017 * (1. - w)
		if .44 * cos(thigh) + .38 * cos(thigh + knee) > available:
			var squared := available * available + z * z
			knee = -acos(clampf((squared - .338)/.3344,-1.,1.))
			thigh = atan2(-z,available) + atan2(-.38 * sin(knee),.44 + .38 * cos(knee))
	var femur := Quaternion(Vector3.BACK,roll) * Quaternion(Vector3.RIGHT,thigh)
	var shin := Quaternion(Vector3.RIGHT,knee)
	rig.set_bone_pose_rotation(i,pelvis.inverse() * femur)
	rig.set_bone_pose_rotation(i+1,shin)
	rig.set_bone_pose_rotation(11+j,(femur * shin).inverse() * ground)
