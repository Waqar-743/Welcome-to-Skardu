extends Node3D
## All layers share one world-space MultiMesh. Each has a separate ring so
## a burst under braking cannot evict the much older, wind-borne silt.
enum { JET, BODY, VEIL, GRIT, IMPACT }
const COUNTS := [18,40,26,24,12]
const GHOST_COUNTS := [6,13,8,8,0]
const TRACK_SEGMENTS := 35

var car
var ghost := false
var live := false
var clouds := MultiMesh.new()
var aerosol := ShaderMaterial.new()
var dirt := ShaderMaterial.new()
var marks := ArrayMesh.new()
var elapsed := 10.
var cursors := PackedInt32Array([0,0,0,0,0])
var starts := PackedInt32Array([0,0,0,0,0])
var due := PackedFloat32Array([0,0,0,0])
var last_pose := Vector3.ZERO
var previous := PackedVector3Array()
var contact := PackedVector3Array()
var impact := 0.
var seed_index := 0
var rng := RandomNumberGenerator.new()
var sand := 0.
var last_mark := Vector3.ZERO
var metres := 0.
var last_edges := PackedVector3Array()
var last_stamp := Vector4.ZERO
var distances := PackedFloat32Array()
var segment := 0
var gap := true
var warm := 3
var sun := Vector3(-.815,.33,.48)

func _ready() -> void:
	car = get_parent()
	top_level = true
	global_transform = Transform3D.IDENTITY
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	# Replays have their own speed and slip estimates. Only the translucent
	# ghost lacks suspension, ruts and a landing signal.
	live = car is RigidBody3D
	ghost = not car.has_signal("landed")
	process_priority = 45 # after broadcast pose, before the driving camera
	previous.resize(4)
	contact.resize(4)
	rng.seed = 3759 if ghost else 4103
	if not ghost:
		car.landed.connect(_landed)
		last_edges.resize(4)
		distances.resize(TRACK_SEGMENTS)
		_prepare_marks()
		var strip := MeshInstance3D.new()
		strip.mesh = marks
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dirt.shader = preload("res://vehicles/ruts.gdshader")
		dirt.render_priority = -1
		strip.material_override = dirt
		add_child(strip)
	var plume := MultiMeshInstance3D.new()
	clouds.transform_format = MultiMesh.TRANSFORM_3D
	clouds.use_custom_data = true
	clouds.use_colors = true
	clouds.mesh = QuadMesh.new()
	var total := 0
	for i in COUNTS.size():
		starts[i] = total
		total += GHOST_COUNTS[i] if ghost else COUNTS[i]
	clouds.instance_count = total
	plume.multimesh = clouds
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.extra_cull_margin = 20
	plume.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	aerosol.shader = preload("res://vehicles/dust.gdshader")
	aerosol.set_shader_parameter("smoke",preload("res://vehicles/smoke.webp"))
	aerosol.set_shader_parameter("ground",World.fine_texture())
	plume.material_override = aerosol
	add_child(plume)

func _landed(strength: float) -> void:
	impact = maxf(impact,clampf(strength*.24,.35,1.6))

func _emit(layer: int,point: Vector3,velocity: Vector3,energy: float,lag: float) -> void:
	var index := starts[layer]+cursors[layer]
	var count: int = GHOST_COUNTS[layer] if ghost else COUNTS[layer]
	cursors[layer] = (cursors[layer]+1)%count
	seed_index = (seed_index+rng.randi_range(1,7))%8
	clouds.set_instance_transform(index,Transform3D(Basis.IDENTITY,point))
	clouds.set_instance_color(index,Color(minf(1.,energy/1.65),sand,seed_index/7.,1.))
	clouds.set_instance_custom_data(index,Color(elapsed-lag,layer+rng.randf()*.999,velocity.x,velocity.z))

func _warm(p: Vector3) -> void:
	if warm==3:
		var lights := get_tree().root.find_children("*","DirectionalLight3D",true,false)
		if lights: sun = lights[0].global_basis.z
		aerosol.set_shader_parameter("sun_dir",sun)
		clouds.set_instance_transform(0,Transform3D(Basis.IDENTITY,p))
	if not ghost: marks.custom_aabb=AABB(p-Vector3.ONE*60.,Vector3.ONE*120.)
	warm-=1

func _process(dt: float) -> void:
	if not car.is_visible_in_tree():
		last_pose=Vector3.ZERO # reset the trail when the car reappears
		return
	elapsed += dt
	var t: Transform3D = car.get_global_transform_interpolated()
	var p := t.origin
	var movement := p-last_pose
	var reset := movement.length_squared()>64.
	last_pose=p
	if warm>0: _warm(p)
	if reset:
		# Age everything out in the shader, including the long-lived veil.
		elapsed+=8.
		distances.fill(0.)
		metres=0.
		due.fill(0.)
		gap=true
		impact=0.
		last_mark=p
	aerosol.set_shader_parameter("clock",elapsed)
	aerosol.set_shader_parameter("car_pos",p)
	if not ghost: dirt.set_shader_parameter("clock",elapsed)
	var grounded: bool = p.y-World.height_at(p.x,p.z)<.93 and not World.is_water(p.x,p.z) if ghost else car.on_ground and not car.wading
	if not grounded:
		gap=true
		impact=0.
		due.fill(0.)
		return
	var speed: float = movement.length()/maxf(dt,.001) if ghost else car.speed_kmh()/3.6
	var throttle: float = 0. if ghost else car.throttle
	if reset or (speed<.45 and throttle<.2 and impact==0.): return
	var right := t.basis.x
	var back := t.basis.z
	var lateral := right.dot(movement.normalized())
	var slide: float = absf(lateral) if ghost else car.slip
	var brake: float = 0. if ghost else car.brake_amount
	var lock: float = 1. if live and car.hand else 0.
	var turn: float = absf(car.steer) if live else absf(lateral)
	var pace := minf(1.,speed/24.)
	var spin := throttle*(1.-smoothstep(.2,7.,speed))
	var kick := maxf(spin,slide)+.24*brake+.22*lock
	sand = .24 if ghost else car.sand
	var power := minf(1.6,(sqrt(pace)*(.61+.49*sand+.095*throttle)+.66*kick))
	if ghost: power*=.54
	var width: float = car.model.width
	var axle: float = car.model.axle
	for i in 4:
		var at := t*Vector3(width if i%2 else -width,-.64,-axle if i<2 else axle)
		at.y=World.height_at(at.x,at.z)+.038
		contact[i]=at
		if gap: previous[i]=at
	if not ghost: _tracks(p,right)
	if impact>0.:
		for i in 12:
			var theta := (i+rng.randf()*.5)*TAU/12.
			var rad := right*cos(theta)+back*sin(theta)
			var wheel := (1 if cos(theta)>0. else 0)+(2 if sin(theta)>0. else 0)
			var kind := GRIT if Weather.wetness>0. else IMPACT
			_emit(kind,contact[wheel],rad*(3.5+impact*3.),impact,0.)
		impact=0.
	# Integrate the emission clocks between the last two wheel positions.
	# Short-lived jets and clods need many more births per metre than silt.
	var rate := clampf(pace+.62*kick,.18,1.) * (.30 if ghost else 1.)
	var shove := clampf(lateral*(11.+lock*7.),-8.,8.)
	if back.dot(movement)>0.: back = -back
	for layer in 4:
		if Weather.wetness>0. and (layer==BODY or layer==VEIL): continue
		var frequency := 74.
		match layer:
			BODY: frequency=25. if Weather.snow==0. else 22.
			VEIL: frequency=4.25
			GRIT: frequency=39.
		due[layer]+=dt*frequency*rate
		while due[layer]>=1.:
			due[layer]-=1.
			var lag := due[layer]/(frequency*rate)
			var side := -1 if cursors[layer]%2==0 else 1
			var front := not ghost and rng.randf()<.22*maxf(slide,turn) and layer!=VEIL
			var wheel := (0 if front else 2)+(1 if side==1 else 0)
			if not ghost and car.travel[wheel]<=-.25: continue
			var at := contact[wheel].lerp(previous[wheel],minf(1.,lag/dt))
			if layer==JET: at+=back*.15
			var outward := side*(.85+kick*1.9+rng.randf()*.91)+shove
			var thrust := 1.35+rng.randf()*1.8
			if layer==JET or layer==GRIT: thrust+=1.6+3.6*throttle+kick*2.8
			if layer==VEIL:
				at = (contact[2]+contact[3])*.5
				outward*=.35
			var amount := power*rng.randf_range(.76,1.23)*(.55 if front else 1.)
			_emit(layer,at,back*thrust+right*outward,amount,lag)
	for i in 4: previous[i]=contact[i]
	gap=false

func _prepare_marks() -> void:
	# Fixed allocation. Each slot holds the two wheels' quads, each
	# with six vertices, a distance UV and a time/light UV2.
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	points.resize(TRACK_SEGMENTS*12)
	uv.resize(TRACK_SEGMENTS*12)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=uv
	marks.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)

func _tracks(p: Vector3,right: Vector3) -> void:
	var distance := p.distance_to(last_mark)
	if not gap and distance<.62: return
	last_mark=p
	var start := metres
	if not gap: metres+=distance
	var stamp := Vector4(-1.,metres,elapsed,right.dot(sun))
	var new_right := stamp
	new_right.x=1.
	var old_right := last_stamp
	old_right.x=1.
	var points := PackedVector3Array()
	var attributes := PackedVector4Array()
	# Append only the two new tread quads to packed buffers. When the
	# wheels land we seed fresh edges without drawing across the gap.
	for i in 2:
		var a := contact[i+2]-right*.167
		var b := contact[i+2]+right*.167
		a.y = World.height_at(a.x,a.z)+.019
		b.y = World.height_at(b.x,b.z)+.019
		if not gap:
			var c := last_edges[i*2]
			var d := last_edges[i*2+1]
			points.append_array(PackedVector3Array([c,d,a,a,d,b]))
			attributes.append_array(PackedVector4Array([last_stamp,old_right,stamp,stamp,old_right,new_right]))
		last_edges[i*2]=a
		last_edges[i*2+1]=b
	last_stamp=stamp
	if gap: return
	marks.custom_aabb=AABB(p-Vector3.ONE*60.,Vector3.ONE*120.)
	marks.surface_update_vertex_region(0,segment*12*12,points.to_byte_array())
	marks.surface_update_attribute_region(0,segment*12*16,attributes.to_byte_array())
	distances[segment]=start
	segment=(segment+1)%TRACK_SEGMENTS
	dirt.set_shader_parameter("oldest",distances[segment])
