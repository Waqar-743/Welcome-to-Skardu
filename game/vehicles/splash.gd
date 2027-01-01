extends Node3D
## World-space wheel contact, thrown water and the two surface responses.
## Shared by the driven car and the broadcast replay (no physics body).

static var _detail: Image
static var _surface: Image
static var _mask: Image

var car
var soak := 0.0
var _measured := false
var _active := false
var _points := PackedVector3Array()
var _sheet := MultiMesh.new()
var _drops := MultiMesh.new()
var _film: ShaderMaterial
var _spray: ShaderMaterial
var _terrain: ShaderMaterial
var _river: ShaderMaterial
var _age := PackedFloat32Array([1,1,1,1])
var _force := PackedFloat32Array([0,0,0,0])
var _previous := PackedFloat32Array([0,0,0,0])
var _paths := PackedVector4Array()
var _hits := PackedVector4Array()
var _trail := Vector2.ZERO
var _count := 0
var _next := 0
var _last := Vector3.INF
var _clock := 0.
var _emission := PackedFloat32Array([0,.25,.5,.75])
var _drop_end := 0.
var _warm := 4
var _in_river := false
var _drip := 0.
var _wake := 0.
var _rng := RandomNumberGenerator.new()


static func clear_maps() -> void:
	_detail = null
	_surface = null
	_mask = null


static func _load_maps() -> void:
	if _detail != null: return
	_detail = load(World.data_path("detail.png")).get_image()
	_surface = load(World.data_path("rally_surface.png")).get_image()
	# Use the CPU copy, avoiding readback of the half float GPU texture.
	_mask = Image.create_from_data(World.FINE_N,World.FINE_N,false,Image.FORMAT_RGH,Track._mask)


static func _linear(img: Image, p: Vector2) -> Color:
	var x := floori(p.x)
	var y := floori(p.y)
	var fx := p.x-x
	return img.get_pixel(x,y).lerp(img.get_pixel(x+1,y),fx).lerp(
		img.get_pixel(x,y+1).lerp(img.get_pixel(x+1,y+1),fx),p.y-y)


static func _tile(uv: Vector2) -> Color:
	var size := _detail.get_width()
	var p := uv*size-Vector2(.5,.5)
	var x := floori(p.x)
	var y := floori(p.y)
	var a := x & (size-1)
	var b := y & (size-1)
	var c := (x+1) & (size-1)
	var d := (y+1) & (size-1)
	return _detail.get_pixel(a,b).lerp(_detail.get_pixel(c,b),p.x-x).lerp(
		_detail.get_pixel(a,d).lerp(_detail.get_pixel(c,d),p.x-x),p.y-y)


## The fixed, near-field pool mask in terrain.gdshader. Camera distance only
## fades the reflection, never changes the water that a wheel actually hits.
static func depth_at(x: float, z: float) -> float:
	if Weather.wetness <= 0.: return 0.
	var uv := Vector2(x,z)
	var cell := (uv-World.FINE.position)*.5
	if minf(cell.x,cell.y)<2. or maxf(cell.x,cell.y)>1534.: return 0.
	_load_maps()
	var normal := _linear(_surface,cell)
	var n := Vector2(normal.r,normal.g)*2.-Vector2.ONE
	var flat := smoothstep(.984,.999,sqrt(maxf(0.,1.-n.length_squared())))
	if flat<=0.: return 0.
	var dust := _tile(uv/26.)
	var basin := _tile(uv/173.).g
	var edge := absf(_linear(_mask,cell).r)+(dust.g-.5)*1.18+(basin-.5)*1.7
	var piste := 1.-smoothstep(Track.half_width-1.55,Track.half_width+1.1,edge)
	var hollow := dust.r*.54+basin*.32+.095*(_tile(uv/7.1).g-.5)
	var crown := _tile(uv/4.9+Vector2(.17,.64)).r
	hollow += piste*(.073-.118*smoothstep(.28,.73,crown))
	return smoothstep(.567,.666,hollow)*flat


func _ready() -> void:
	car = get_parent()
	var level: Variant = car.get("effects_level")
	if DisplayServer.get_name()=="headless" or level==0 or level==1:
		set_process(false)
		return
	_active = true
	_measured = "wheel_slip" in car and "wheel_load" in car and "wheel_surface" in car
	_points.resize(4)
	process_priority = 45 # after broadcast.gd poses the replay
	top_level = true
	global_transform = Transform3D.IDENTITY
	_load_maps()
	_rng.seed = 17
	_paths.resize(8)
	_hits.resize(8)
	_film = ShaderMaterial.new()
	_spray = ShaderMaterial.new()
	_film.shader = preload("res://vehicles/splash.gdshader")
	_spray.shader = preload("res://vehicles/splash_drops.gdshader")
	_film.set_shader_parameter("fan_width",Settings.DUST_SPLASH_WIDTH)
	_film.set_shader_parameter("fan_lift",Settings.DUST_SPLASH_LIFT)
	_film.set_shader_parameter("lifetime",Settings.DUST_SPLASH_TIME)
	_spray.set_shader_parameter("lifetime",Settings.DUST_DROP_TIME)
	_spray.set_shader_parameter("drop_size",Settings.DUST_DROP_SIZE)
	Weather.bind_panorama(_film)
	# Four 4 x 3 curved sheets and 108 airborne groups, 156 quads total.
	var wing := QuadMesh.new()
	wing.subdivide_width = 3
	wing.subdivide_depth = 2
	_batch(_sheet,_film,wing,4)
	_batch(_drops,_spray,QuadMesh.new(),Settings.DUST_DROPS)
	visibility_changed.connect(_clear)


func _batch(mm: MultiMesh, mat: ShaderMaterial, mesh: QuadMesh, count: int) -> void:
	mat.set_shader_parameter("spray",preload("res://vehicles/splash.webp"))
	mat.render_priority = 1
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = mm
	batch.material_override = mat
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	batch.extra_cull_margin = 16.
	add_child(batch)


func _surfaces() -> void:
	# WorldView already registers both of its live materials with Weather.
	for ref: WeakRef in Weather._reflectors:
		var mat: ShaderMaterial = ref.get_ref()
		if not mat: continue
		if mat.shader == preload("res://world/terrain.gdshader"): _terrain = mat
		if mat.shader == preload("res://world/water.gdshader"): _river = mat


func _exit_tree() -> void:
	if _active: _clear()


func _clear() -> void:
	if _terrain and _count: _terrain.set_shader_parameter("churn_count",0)
	if _river and (_in_river or _drip>0.): _river.set_shader_parameter("ford",Vector4.ZERO)
	_count = 0
	_drip = 0.
	_wake = 0.
	_in_river = false
	soak = 0.
	_next = 0
	_drops.visible_instance_count = 0
	_sheet.visible_instance_count = 0
	_age.fill(1.)
	_force.fill(0.)
	_previous.fill(0.)
	_last = Vector3.INF
	_drop_end = 0.


func _mark(centre: Vector2, left: float, right: float, dt: float) -> void:
	if not _terrain: return
	var delta := centre-_trail
	var touch := maxf(left,right)>.035
	if _count==0 and not touch:
		_trail = centre
		return
	for k in _count:
		_hits[k].x += dt
	while _count and _hits[_count-1].x>2.65:
		_count -= 1
	if delta.length_squared()>.36:
		if touch and delta.length_squared()<16.:
			# Combine short straight runs. Eight individual 30 Hz samples
			# would drop the wake before even the rear bumper went past.
			var start := Vector2(_paths[0].x,_paths[0].y)
			var end := start+Vector2(_paths[0].z,_paths[0].w)
			if (_count and _hits[0].x<.14 and end.distance_squared_to(_trail)<.01
					and start.distance_squared_to(centre)<6.25 and delta.dot(end-start)>0.):
				_paths[0] = Vector4(start.x,start.y,centre.x-start.x,centre.y-start.y)
				_hits[0].y = maxf(_hits[0].y,left)
				_hits[0].z = maxf(_hits[0].z,right)
			else:
				_count = mini(_count+1,8)
				for k in range(_count-1,0,-1):
					_hits[k] = _hits[k-1]
					_paths[k] = _paths[k-1]
				_hits[0] = Vector4(0.,left,right,car.model.width)
				_paths[0] = Vector4(_trail.x,_trail.y,delta.x,delta.y)
			_terrain.set_shader_parameter("churn_path",_paths)
		_trail = centre
	_terrain.set_shader_parameter("churn_count",_count)
	if _count: _terrain.set_shader_parameter("churn_hit",_hits)


func _wake_at(p: Vector3, front: Vector3, speed: float, river: bool, dt: float) -> void:
	if river:
		_drip = Settings.DUST_RUNOFF
		_wake = maxf(_wake-dt*.78,clampf(speed*.108,.0,1.))
		if _river: _river.set_shader_parameter("hull",Vector4(p.x,p.z,front.x,front.z))
	else:
		_drip = maxf(_drip-dt,0.)
		_wake = maxf(_wake-dt*.65,0.)
	_in_river = river
	if _river:
		_river.set_shader_parameter("ford",Vector4(car.half.x,car.half.y,_wake,Settings.DUST_RUNOFF-_drip) if _drip>0. else Vector4.ZERO)


func _scatter(p: Vector3, velocity: Vector3, size: float, soil := -1.) -> void:
	var basis := Basis.IDENTITY
	# The drop shader builds its own billboard. Reuse the spare X scale
	# to distinguish clear water (1), road film (2) and mud (3).
	basis.x.x = 2.+soil
	basis.y.y = velocity.y
	_drops.set_instance_transform(_next,Transform3D(basis,p))
	_drops.set_instance_custom_data(_next,Color(fmod(_clock,32.),size,velocity.x,velocity.z))
	_next = (_next+1)%_drops.instance_count
	_drops.visible_instance_count = mini(_drops.instance_count,_drops.visible_instance_count+1)
	_drop_end = _clock+Settings.DUST_DROP_TIME


func _process(dt: float) -> void:
	if not _active or not is_visible_in_tree(): return
	var t: Transform3D = car.get_global_transform_interpolated()
	var p := t.origin
	_clock += dt
	soak = maxf(0.,soak-dt*.5)
	var reset := p.distance_squared_to(_last)>64.
	if reset:
		_clear()
		_trail = Vector2(p.x,p.z)
		if not _river or not _terrain: _surfaces()
	_last = p
	if _warm>0:
		_warm -= 1
		var origin := Transform3D(Basis.IDENTITY,p)
		_sheet.set_instance_transform(0,origin)
		_drops.set_instance_transform(0,origin)
		_sheet.set_instance_custom_data(0,Color(1.,0.,0.,0.))
		_drops.set_instance_custom_data(0,Color(0.,0.,0.,0.))
		_sheet.visible_instance_count = 1
		_drops.visible_instance_count = 1
		return
	_film.set_shader_parameter("clock",_clock)
	_spray.set_shader_parameter("clock",fmod(_clock,32.))
	if _clock>_drop_end:
		_drops.visible_instance_count = 0
		_next = 0
	if Weather.wetness==0. and p.y>float(World.map_data.get("splash_ceiling",INF))+2. and _drip<=0. and not _count:
		_sheet.visible_instance_count = 0
		return
	var muddy: bool = "mud" in car and car.mud
	var speed: float = car.speed_kmh()/3.6
	var forward := -t.basis.z.slide(Vector3.UP).normalized()
	var side := forward.cross(Vector3.UP)

	var bank := false
	var alive := false
	for i in 4:
		var rear := i>=2
		var lateral := side*(1. if i%2 else -1.)
		var at := t*Vector3(car.model.width if i%2 else -car.model.width,-.64,car.model.axle if rear else -car.model.axle)
		var velocity := (at-_points[i])/maxf(.001,dt)
		_points[i]=at
		var pace := speed if reset or velocity.length_squared()>3600. else Vector2(velocity.x,velocity.z).length()
		var slip: float = car.wheel_slip[i] if _measured else car.slip
		var pressure: float = car.wheel_load[i] if _measured else 1.
		var ratio := pace/Settings.DUST_SPLASH_SPEED
		var power := minf(1.55,ratio*ratio*(1.+slip*Settings.DUST_SLIDE)*Settings.DUST_SPLASH_FORCE)
		var floor_y := World.height_at(at.x,at.z)
		var level := -1000.
		if at.y<World.map_data.get("splash_ceiling",INF):
			var cell := (Vector2(at.x,at.z)-World.FINE.position)*.5
			if cell.x>=0. and cell.y>=0. and maxf(cell.x,cell.y)<1536.:
				level = _linear(_mask,cell).g
			else:
				level = World.water_y(at.x,at.z)
		var river := level>floor_y+.065 and at.y<level+.15
		bank = bank or river
		var contact: bool = at.y<floor_y+.25 and pressure>0. and car.travel[i]>-.25 and car.on_ground
		var water := depth_at(at.x,at.z) if contact else 0.
		if river: water = 1.
		var hit := water>.12 and _previous[i]<=.12
		_previous[i] = water
		at.y = level if river else floor_y
		var throw_power := power*water*sqrt(pressure)
		if river: throw_power = minf(1.64,power*1.42+minf(.21,pace*.034))
		if hit or water>.48: soak = maxf(soak,minf(1.,throw_power))
		if throw_power>.012 or (_age[i]==0. and _force[i]>.42 and contact):
			_age[i] = 0.
			var target := lerpf(sqrt(throw_power),throw_power,.21)
			_force[i] = move_toward(_force[i],target,dt*(13. if target>_force[i] else 6.))
			_sheet.set_instance_transform(i,Transform3D(Basis(lateral,Vector3.UP,forward),at))
		else:
			_age[i] += dt
			if _age[i]>Settings.DUST_SPLASH_TIME: _force[i] = 0.
		if _age[i]<Settings.DUST_SPLASH_TIME or _sheet.visible_instance_count:
			_sheet.set_instance_custom_data(i,Color(_age[i],_force[i],float(rear),i*.373))
		alive = alive or _age[i]<Settings.DUST_SPLASH_TIME
		var rate := 1. if water>.12 or _drip>0. else Settings.DUST_WET_RATE*(1.+slip)*smoothstep(Settings.DUST_ROLL,Settings.DUST_SPLASH_SPEED,pace)
		_emission[i]+=dt*Settings.DUST_DROP_RATE*rate
		if _emission[i]<1. and not hit: continue
		_emission[i]=fmod(_emission[i],1.)
		var k := _rng.randf()
		if throw_power>.012 and water>.12:
			var force := sqrt(throw_power)*Settings.DUST_DROP_THROW
			var outward := lateral*(3.9+k*7.4)
			var direction := forward*pace*(_rng.randf_range(-.23,.23) if rear else _rng.randf_range(.11,.94))
			_scatter(at+Vector3.UP*.08,(outward+Vector3.UP*(3.25+k*3.))*force+direction,.5+force*.48)
			if hit:
				_scatter(at+Vector3.UP*.06,(lateral*4.5+Vector3.UP*4.9)*force+forward*speed*.31,.83)
		elif not river and _drip>0. and k<_drip*.19:
			var lip := at+lateral*.17+Vector3.UP*.59
			_scatter(lip,forward*speed*.65+lateral*k+Vector3.DOWN*.51,.54)
		elif contact and (muddy or Weather.wetness>0.) and pace>Settings.DUST_ROLL:
			var soil: float = 1. if muddy else (car.wheel_surface[i] if _measured else car.sand)
			var fan := Settings.DUST_MUD_FAN*(.32+.68*k+.3*slip)
			var lift := Settings.DUST_MUD_LIFT*(.5+.5*k+.13*slip)
			var size := Settings.DUST_MUD_DROP_SIZE*minf(1.,pace/(.75*Settings.DUST_SPLASH_SPEED))*sqrt(pressure)
			var spray := lateral*fan-forward*pace*.085+Vector3.UP*lift
			_scatter(at+Vector3.UP*.06,spray*Settings.DUST_DROP_THROW,size,soil)
	_sheet.visible_instance_count = 4 if alive else 0
	if bank or _drip>0.: _wake_at(p,forward,speed,bank,dt)
	if Weather.wetness>0. or _count:
		var axle := p+forward*float(car.model.axle)
		_mark(Vector2(axle.x,axle.z),_previous[0],_previous[1],dt)
