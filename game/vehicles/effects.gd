extends Node3D
## One world-space MultiMesh. Independent layer rings keep bursts from
## evicting old wind-borne silt. Each tyre has its own four birth clocks.
enum { JET, BODY, VEIL, GRIT, IMPACT }
static var light_material: ShaderMaterial
static var light_clock := 64.
static var light_frame := -1

var car
var ghost := false
var measured := false
var has_scrub := false
var legacy := false
var light := false
var clouds := MultiMesh.new()
var aerosol: ShaderMaterial
var dirt: ShaderMaterial
var marks := ArrayMesh.new()
var elapsed := 64.
var cursors := PackedInt32Array([0,0,0,0,0])
var starts := PackedInt32Array([0,0,0,0,0])
var due := PackedFloat32Array()
var last_pose := Vector3.INF
var previous := PackedVector3Array()
var contact := PackedVector3Array()
var air := PackedFloat32Array([0,0,0,0])
var surfaces := PackedFloat32Array([0,0,0,0])
var slides := PackedFloat32Array([0,0,0,0])
var imprint_slip := PackedFloat32Array([0,0,0,0])
var loads := PackedFloat32Array([0,0,0,0])
var down := 0
var linked := 0
var marked := 0
var impact := PackedFloat32Array([0,0,0,0])
var last_burst := PackedFloat32Array([0,0,0,0])
var seed_index := 0
var rng := RandomNumberGenerator.new()
var last_mark := Vector3.ZERO
var last_edges := PackedVector3Array()
var last_stamp := PackedVector4Array()
var births := PackedFloat32Array()
var segment := 0
var warm := 3
static var sun := Vector3(-.815,.33,.48)

func _ready() -> void:
	car = get_parent()
	top_level = true
	global_transform = Transform3D.IDENTITY
	var level: Variant = car.get("effects_level")
	if DisplayServer.get_name()=="headless" or level==0:
		set_process(false)
		return
	ghost = not car.has_signal("landed")
	light = ghost or level==1
	measured = "wheel_slip" in car and "wheel_load" in car and "wheel_surface" in car
	has_scrub = measured and "wheel_scrub" in car and "guided" in car
	legacy = not measured and car is RigidBody3D and "wheel_speed" in car and "steer_angle" in car
	process_priority = 45 # after broadcast pose, before the driving camera
	previous.resize(4)
	contact.resize(4)
	due.resize(16)
	rng.seed = 3759 if ghost else 4103
	if not ghost: car.landed.connect(_landed)
	if not light:
		last_edges.resize(8)
		last_stamp.resize(4)
		births.resize(Settings.DUST_TRACK_SLOTS)
		_prepare_marks()
		var strip := MeshInstance3D.new()
		strip.mesh = marks
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dirt = ShaderMaterial.new()
		dirt.shader = preload("res://vehicles/ruts.gdshader")
		dirt.render_priority = -1
		dirt.set_shader_parameter("track_time",Settings.DUST_TRACK_TIME)
		dirt.set_shader_parameter("rubber_time",Settings.DUST_RUBBER_TIME)
		dirt.set_shader_parameter("depth_scale",Settings.DUST_TRACK_DEPTH)
		dirt.set_shader_parameter("skid_start",Settings.DUST_RUT_SLIP)
		dirt.set_shader_parameter("rubber",Settings.DUST_RUBBER)
		dirt.set_shader_parameter("furrow",Settings.DUST_FURROW)
		strip.material_override = dirt
		add_child(strip)
	var plume := MultiMeshInstance3D.new()
	clouds.transform_format = MultiMesh.TRANSFORM_3D
	clouds.use_custom_data = true
	clouds.use_colors = true
	clouds.mesh = QuadMesh.new()
	var total := 0
	for i in Settings.DUST_POOL.size():
		starts[i] = total
		total += int(Settings.DUST_LIGHT_POOL[i] if light else Settings.DUST_POOL[i])
	clouds.instance_count = total
	plume.multimesh = clouds
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.extra_cull_margin = 24
	plume.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if light and light_material:
		aerosol = light_material
	else:
		_setup_material()
		if light: light_material = aerosol
	plume.material_override = aerosol
	add_child(plume)

func _setup_material() -> void:
	aerosol = ShaderMaterial.new()
	aerosol.shader = preload("res://vehicles/dust.gdshader")
	aerosol.set_shader_parameter("smoke",preload("res://vehicles/smoke.webp"))
	aerosol.set_shader_parameter("ground",World.fine_texture())
	aerosol.set_shader_parameter("wind",Settings.BLOWN_WIND.normalized()*Settings.BLOWN_SPEED*Settings.BLOWN_DRIFT)
	aerosol.set_shader_parameter("rival",light)
	aerosol.set_shader_parameter("density",Settings.DUST_DENSITY*(Settings.DUST_LIGHT_ALPHA if light else 1.))
	aerosol.set_shader_parameter("area_cap",Vector4(Settings.DUST_JET_AREA,Settings.DUST_CLOUD_AREA,Settings.DUST_GRIT_AREA,Settings.DUST_LIGHT_AREA))
	aerosol.set_shader_parameter("lift",Settings.DUST_LIFT)
	aerosol.set_shader_parameter("span",Settings.DUST_SIZE)
	aerosol.set_shader_parameter("life",Vector4(Settings.DUST_JET_TIME,Settings.DUST_BODY_TIME,Settings.DUST_VEIL_TIME,Settings.DUST_IMPACT_TIME))
	aerosol.set_shader_parameter("road",Vector4(Settings.DUST_ROAD,Settings.DUST_SMOKE_SLIP,Settings.DUST_SMOKE,Settings.DUST_SMOKE_TIME))
	aerosol.set_shader_parameter("snow",Vector3(Settings.DUST_POWDER_TIME,Settings.DUST_POWDER,Settings.DUST_GLINT))
	aerosol.set_shader_parameter("clods",Vector3(Settings.DUST_CLOD_SIZE,Settings.DUST_MUD_SIZE,Settings.DUST_SNOW_SIZE))
	aerosol.set_shader_parameter("mist",Settings.DUST_MIST)
	aerosol.set_shader_parameter("mud_zoom",Settings.DUST_MUD_ZOOM)
	aerosol.set_shader_parameter("smoke_stretch",Settings.DUST_SMOKE_STRETCH)
	aerosol.set_shader_parameter("billow",Settings.DUST_BILLOW)
	aerosol.set_shader_parameter("tumble",Settings.DUST_TUMBLE)

func _landed(strength: float) -> void:
	# The rear axle can arrive several frames after the fronts.
	for i in 4:
		if elapsed-last_burst[i]>Settings.DUST_AIR_TIME: impact[i]=strength*Settings.DUST_IMPACT

func _emit(i: int,layer: int,point: Vector3,velocity: Vector3,energy: float,lag: float) -> void:
	var index := starts[layer]+cursors[layer]
	var count: int = Settings.DUST_LIGHT_POOL[layer] if light else Settings.DUST_POOL[layer]
	cursors[layer] = (cursors[layer]+1)%count
	seed_index = (seed_index+rng.randi_range(1,7))%8
	clouds.set_instance_transform(index,Transform3D(Basis.IDENTITY,point))
	clouds.set_instance_color(index,Color(minf(1.,energy/1.65),surfaces[i],seed_index/7.,slides[i]))
	clouds.set_instance_custom_data(index,Color(elapsed-lag,layer+rng.randf()*.999,velocity.x,velocity.z))

func _warm(p: Vector3) -> void:
	if warm==3:
		if not light:
			var lights := get_tree().root.find_children("*","DirectionalLight3D",true,false)
			if lights: sun = lights[0].global_basis.z
		aerosol.set_shader_parameter("sun_dir",sun)
		clouds.set_instance_transform(0,Transform3D(Basis.IDENTITY,p))
	if not light: marks.custom_aabb=AABB(p-Vector3.ONE*60.,Vector3.ONE*120.)
	warm-=1

func _process(dt: float) -> void:
	if not car.is_visible_in_tree():
		last_pose=Vector3.INF
		return
	var t: Transform3D = car.get_global_transform_interpolated()
	var p := t.origin
	if light:
		var camera := get_viewport().get_camera_3d()
		if not camera or camera.global_position.distance_squared_to(p)>Settings.DUST_LIGHT_RANGE*Settings.DUST_LIGHT_RANGE:
			visible=false
			last_pose=Vector3.INF
			return
		visible=true
		var frame := Engine.get_process_frames()
		if frame!=light_frame:
			light_frame=frame
			light_clock+=dt
			aerosol.set_shader_parameter("clock",light_clock)
		elapsed=light_clock
	else:
		elapsed+=dt
	if warm>0: _warm(p)
	var reset := p.distance_squared_to(last_pose)>64.
	last_pose=p
	if reset:
		if light:
			for slot in clouds.instance_count:
				clouds.set_instance_color(slot,Color(0.,0.,0.,0.))
		else:
			var trail := maxf(Settings.DUST_RUBBER_TIME,Settings.DUST_TRACK_TIME)*maxf(1.,Settings.DUST_FURROW)
			elapsed+=maxf(trail,Settings.DUST_VEIL_TIME*Settings.DUST_POWDER_TIME)+2.
			births.fill(0.)
			last_stamp.fill(Vector4.ZERO)
			dirt.set_shader_parameter("oldest",-2.)
			last_mark=p
		down=0
		linked=0
		marked=0
		air.fill(0.)
		impact.fill(0.)
		last_burst.fill(0.)
		imprint_slip.fill(0.)
	if not light:
		aerosol.set_shader_parameter("clock",elapsed)
		aerosol.set_shader_parameter("car_pos",p)
		dirt.set_shader_parameter("clock",elapsed)
	var width: float = car.model.width
	var axle: float = car.model.axle
	var wading: bool = World.is_water(p.x,p.z) if ghost else car.wading
	var grounded: bool = not wading and (ghost or car.on_ground)
	var was := down
	down=0
	for i in 4:
		var bit := 1<<i
		var at := t*Vector3(width if i%2 else -width,-.64,-axle if i<2 else axle)
		var floor_y := World.height_at(at.x,at.z)
		var pressure: float = car.wheel_load[i] if measured else 1.
		var touching: bool = at.y<floor_y+.25 if ghost else car.travel[i]>-.25
		if legacy:
			# Spring compression proxy only for cars predating wheel_load.
			pressure=clampf(1.+float(car.travel[i])*10.,0.,1.5)
		if not grounded or not touching or pressure<=0.:
			air[i]=0. if wading else air[i]+dt
			if wading: impact[i]=0.
			if not touching or not grounded or air[i]>=Settings.DUST_AIR_TIME:
				linked &= ~bit
				imprint_slip[i]=0.
			continue
		at.y=floor_y+.038
		contact[i]=at
		down |= bit
		if not (was & bit):
			previous[i]=at
			for layer in 4: due[i*4+layer]=fmod(.27*i+.38*layer,1.)
		var velocity := (at-previous[i])/maxf(dt,.001)
		velocity.y=0.
		var speed := velocity.length()
		var slip := 0.
		if measured:
			slip=car.wheel_slip[i]
			surfaces[i]=car.wheel_surface[i]
			if i>=2 and has_scrub and car.guided and car.rotation_help>0.:
				# The powered rear axle throws the plume during countersteer.
				var shear: Vector3 = car.wheel_scrub[i]
				var cut := smoothstep(0.,Settings.DRIVE_SIDE_REF,shear.length())
				slip=maxf(slip,car.rotation_help*maxf(cut,car.slip))
		else:
			# Replay and ghost lack tyre telemetry. On older live cars use
			# wheel speed to distinguish a locked axle from rolling tyres.
			var side_slip := absf(t.basis.x.dot(velocity))/maxf(4.,speed)
			slip=smoothstep(.12,.52,side_slip) if ghost else car.slip
			if legacy:
				var angle: float = -car.steer*car.steer_angle if i<2 else 0.
				var forward := (-t.basis.z).rotated(t.basis.y.normalized(),angle)
				var along := velocity.dot(forward)
				var ratio := absf(float(car.wheel_speed[i])-along)/maxf(3.,absf(along))
				var lateral := absf(velocity.dot(forward.cross(t.basis.y)))/maxf(4.,speed)
				slip=maxf(smoothstep(.12,.45,lateral),smoothstep(.1,.6,ratio))*smoothstep(1.,5.,speed)
			var shoulder := smoothstep(Track.half_width-.8,Track.half_width+1.,absf(Track.lateral_at(at.x,at.z)))
			surfaces[i]=maxf(shoulder,0. if ghost else float(car.sand))
		slides[i]=slip
		if not light: imprint_slip[i]=maxf(slip,imprint_slip[i]-dt*Settings.DUST_COAST)
		loads[i]=pressure
		var fallback := not (was & bit) and air[i]>=Settings.DUST_AIR_TIME
		if not reset and not ghost and (impact[i]>0. or fallback):
			_burst(i,impact[i] if impact[i]>0. else air[i]*9.81*Settings.DUST_IMPACT)
		impact[i]=0.
		air[i]=0.
		if speed>Settings.DUST_ROLL or slip>.1:
			_spray(i,t.basis,velocity,speed,minf(dt,.08))
		previous[i]=at
	if down and not light: _tracks(p,t.basis.x)

func _burst(i: int,strength: float) -> void:
	last_burst[i]=elapsed
	var power := clampf(strength*sqrt(loads[i]),.18,1.65)
	var count := int(Settings.DUST_LIGHT_POOL[IMPACT] if light else Settings.DUST_POOL[IMPACT])>>2
	var phase := rng.randf()*TAU
	for k in count:
		var theta := phase+(k+rng.randf()*.24)*TAU/count
		var radial := Vector3(cos(theta),0.,sin(theta))
		_emit(i,IMPACT,contact[i],radial*(2.+power*Settings.DUST_FAN),power,0.)

func _spray(i: int,b: Basis,velocity: Vector3,speed: float,dt: float) -> void:
	var slip := slides[i]
	var sand := surfaces[i]
	var pace := smoothstep(Settings.DUST_ROLL,Settings.DUST_SPEED,speed)
	var load_scale := lerpf(1.,sqrt(loads[i]),Settings.DUST_LOAD)
	var kick := slip*Settings.DUST_SLIDE
	var power := minf(1.65,(sqrt(pace)+kick)*load_scale)
	var rate := minf(1.15,(pace+kick)*load_scale)*(Settings.DUST_LIGHT_RATE if light else 1.)
	var loose := maxf(sand,Weather.snow)
	var side := 1. if i%2 else -1.
	var back := b.z if b.z.dot(velocity)<=0. else -b.z
	var shove := clampf(-b.x.dot(velocity)*.26,-3.,3.)*slip
	var spray := Vector3.ZERO
	if slip>0. and has_scrub and car.guided:
		var scrub: Vector3 = car.wheel_scrub[i]
		spray = scrub.slide(Vector3.UP).limit_length(Settings.DUST_FAN)*Settings.DUST_SCRUB
		shove = 0.
	for layer in 4:
		var frequency := Settings.DUST_JETS
		match layer:
			BODY:
				if Weather.wetness>0.: continue
				frequency=Settings.DUST_PUFFS*maxf(loose,slip)
			VEIL:
				if Weather.wetness>0.: continue
				frequency=Settings.DUST_VEILS*loose*(.35+.65*slip)
			GRIT:
				frequency=Settings.DUST_GRIT*lerpf(sand,maxf(sand,slip),Weather.snow)
		frequency*=rate
		if frequency<=0.: continue
		var slot := i*4+layer
		due[slot]+=dt*frequency
		while due[slot]>=1.:
			due[slot]-=1.
			var lag := due[slot]/frequency
			var at := contact[i].lerp(previous[i],minf(1.,lag/maxf(dt,.001)))
			var outward := side*(1.1+rng.randf()+kick*(Settings.DUST_FAN-spray.length()))+shove
			var thrust := Settings.DUST_TRAIL*(.42+pace*.48+kick*.45)*rng.randf_range(.74,1.26)
			if layer==BODY or layer==VEIL: thrust*=.42
			var launch := back*thrust+b.x*outward+spray*slip
			if layer==GRIT and Weather.wetness>0.:
				# Heavy mud retains forward speed. Keep the arc near the tyre.
				launch=launch*.61+velocity*Settings.DUST_MUD_CARRY
			_emit(i,layer,at,launch,power*rng.randf_range(.84,1.16),lag)

func _prepare_marks() -> void:
	# Four quads per slot, UV = across/distance, UV2 = birth/packed response.
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	points.resize(Settings.DUST_TRACK_SLOTS*24)
	uv.resize(Settings.DUST_TRACK_SLOTS*24)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=uv
	marks.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)

func _tracks(p: Vector3,right: Vector3) -> void:
	var distance := p.distance_to(last_mark)
	var step := Settings.DUST_TRACK_STEP
	if linked==down and distance<step:
		# A pivot can cover a full circle with almost no centre motion.
		var moving := false
		for i in 4:
			if not (down & (1<<i)): continue
			var middle := (last_edges[2*i]+last_edges[2*i+1])*.5
			if middle.distance_squared_to(contact[i])>step*step:
				moving=true
				break
		if not moving: return
	last_mark=p
	var points := PackedVector3Array()
	var attributes := PackedVector4Array()
	points.resize(24)
	attributes.resize(24)
	var written := false
	var imprint := 0
	for i in 4:
		if not (down & (1<<i)): continue
		var c := last_edges[i*2]
		var d := last_edges[i*2+1]
		var axis := right
		var along := 0.
		if linked & (1<<i):
			var motion := contact[i]-(c+d)*.5
			motion.y=0.
			along=motion.length()
			if along>.025:
				axis=motion.cross(Vector3.UP)/along
				if axis.dot(d-c)<0.: axis=-axis
		var a := contact[i]-axis*Settings.DUST_TRACK_WIDTH*.5
		var b := contact[i]+axis*Settings.DUST_TRACK_WIDTH*.5
		a.y=World.height_at(a.x,a.z)+.018
		b.y=World.height_at(b.x,b.z)+.018
		# Decode before interpolation. Six bits each for slip, sand and
		# load, plus a continuous light term within the low digit.
		var data := roundf(imprint_slip[i]*63.)*4096.+roundf(surfaces[i]*63.)*64.+roundf(loads[i]*42.)
		data+=.5+.46*axis.dot(sun)
		var old := last_stamp[i]
		# Uniform birth per quad allows the shader to collapse the entire
		# expired quad without stretching one end back to the origin.
		old.z=elapsed
		var stamp := Vector4(-1.,old.y+along,elapsed,data)
		# Don't rasterise transparent strips on a clean straight. Include
		# the segment leaving a skid or shoulder so it tapers to nothing.
		if Weather.snow>0. or surfaces[i]>0. or imprint_slip[i]>Settings.DUST_RUT_SLIP:
			imprint |= 1<<i
		if along>.025 and ((imprint | marked) & (1<<i)):
			var j := i*6
			points[j]=c
			points[j+1]=d
			points[j+2]=a
			points[j+3]=a
			points[j+4]=d
			points[j+5]=b
			attributes[j]=old
			old.x=1.
			attributes[j+1]=old
			attributes[j+2]=stamp
			attributes[j+3]=stamp
			attributes[j+4]=old
			attributes[j+5]=Vector4(1.,stamp.y,elapsed,data)
			written=true
		last_stamp[i]=stamp
		last_edges[i*2]=a
		last_edges[i*2+1]=b
	linked |= down
	marked=imprint | (marked & ~down & linked)
	if not written: return
	marks.custom_aabb=AABB(p-Vector3.ONE*300.,Vector3.ONE*600.)
	marks.surface_update_vertex_region(0,segment*24*12,points.to_byte_array())
	marks.surface_update_attribute_region(0,segment*24*16,attributes.to_byte_array())
	births[segment]=elapsed
	segment=(segment+1)%Settings.DUST_TRACK_SLOTS
	dirt.set_shader_parameter("oldest",births[segment])
