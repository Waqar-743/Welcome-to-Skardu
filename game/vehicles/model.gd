extends Node3D

# Keep the pilot material shared. Instance RGB multiplies the baked colours
# without changing the two material bits stored in vertex alpha.
class SeatedPilot:
	extends MultiMeshInstance3D
	var mesh: Mesh:
		get: return multimesh.mesh
		set(value): multimesh.mesh=value

	func _init() -> void:
		multimesh=MultiMesh.new()
		multimesh.transform_format=MultiMesh.TRANSFORM_3D
		multimesh.use_colors=true
		multimesh.use_custom_data=true
		multimesh.instance_count=1
		multimesh.set_instance_transform(0,Transform3D.IDENTITY)
		multimesh.set_instance_color(0,Color.WHITE)
		multimesh.set_instance_custom_data(0,Color(.5,.5,.5,.5))

static var numbers: Texture2D
static var helmeted: ArrayMesh
static var lamp_bars: Dictionary = {}
const CREWS := preload("res://event/crews.png")
const PLAYER_ROW := 6
var crew_row := PLAYER_ROW
var close_shell: Mesh
var distant_shell: Mesh
var close_tyre: Mesh
var distant_tyre: Mesh
var detail := 0
var wheels := MultiMesh.new()
var shell := MeshInstance3D.new()
var ghost_materials: Array[ShaderMaterial] = []
var ghost_masks: Array[ShaderMaterial] = []
var show := 1.0                ## ghost only: 0 while it overlaps the player's car
var paint: Material
var tyre_finish: ShaderMaterial
var grime := 0.
var previous_spin := 0.
var grime_step := -1
var driver: SeatedPilot
var last_velocity := Vector3.ZERO
var head_angles := Vector3.ZERO
var look_angle := 0.
var sun_wait := 0.
var sun_target := 1.
var sun_level := 1.
var sun_step := 255
var cabin: MeshInstance3D
var interior: Mesh
var exterior: Mesh
var axle := 1.18
var width := .78
var glass: ShaderMaterial
var glow: MultiMeshInstance3D
var lamps: Array
## Two stripe colours, then lamp positions above the contact plane: x, y, z, radius. The jeep lights its own four lamps.
const LIVERY := {
	jeep=["f0e4c8","7a2320",Vector2(.5,.375),[Vector4(.444,.984,-1.905,.101),Vector4(.261,.714,-2.06,.087)],[]],
	wagon=["a3282a","22365c",Vector2(.75,.375),[Vector4(.661,.948,-2.44,.125)],[Vector4(.135,.80,-2.50,.092),Vector4(.375,.80,-2.50,.092)]],
	pickup=["f0e6cc","d8742a",Vector2(.5,.4375),[Vector4(.663,.98,-2.62,.10)],[Vector4(.12,.86,-2.79,.092),Vector4(.345,.86,-2.79,.092)]],
	compact=["efe5cb","c2552b",Vector2(.75,.4375),[Vector4(.535,.944,-1.745,.10)],[Vector4(.105,.775,-1.84,.082),Vector4(.31,.775,-1.84,.082)]]}

func finish(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	if DisplayServer.get_name()!="headless":
		m.set_shader_parameter("grain",load("res://vehicles/wear.jpg"))
		Weather.bind_panorama(m)
	return m

func build(id: StringName, ghost := false) -> void:
	process_priority=46 # after the replay camera has positioned the model
	set_process(DisplayServer.get_name()!="headless")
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
		for node: GeometryInstance3D in [shell,tyres]:
			var mat := ShaderMaterial.new()
			if node==tyres:
				mat.shader=preload("res://vehicles/ghost.gdshader")
				mat.set_shader_parameter("tyre",true)
			else:
				mat.shader=preload("res://event/crew_ghost.gdshader")
				mat.set_shader_parameter("crews",CREWS)
				mat.set_shader_parameter("crew_row",float(crew_row))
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
		paint.set_shader_parameter("finish_scale",Vector3(Settings.CAR_COAT,Settings.CAR_CHIPS,Settings.CAR_DUST))
		paint.set_shader_parameter("crews",CREWS)
		paint.set_shader_parameter("crew_row",float(crew_row))
		paint.set_shader_parameter("empty_seat",get_parent()!=null and "stand" in get_parent())
		shell.set_surface_override_material(0,paint)
		glass = finish(preload("res://vehicles/glass.gdshader"))
		glass.set_shader_parameter("tint_strength",Settings.CAR_TINT)
		shell.set_surface_override_material(1,glass)
		dress(id)
		driver = SeatedPilot.new()
		cabin = MeshInstance3D.new()
		for part in [driver,cabin]:
			add_child(part)
			part.position.y = -.64
		cabin.material_override = paint
		# The mesh holds coarser versions for distant views.
		driver.mesh = load("res://vehicles/pilot.res")
		if crew_row!=PLAYER_ROW and DisplayServer.get_name()!="headless":
			if not helmeted: helmeted=_helmeted(driver.mesh)
			driver.mesh=helmeted
		driver.lod_bias = .6
		var own := "_"+String(id) if ResourceLoader.exists("res://vehicles/cabin_"+String(id)+".res") else ""
		interior = load("res://vehicles/cabin"+own+".res")
		exterior = load("res://vehicles/cabin_lod"+(own if ResourceLoader.exists("res://vehicles/cabin_lod"+own+".res") else "")+".res")
		cabin.mesh = exterior
		paint.set_shader_parameter("sloped",id!=&"jeep")
		paint.set_shader_parameter("axle",axle)
		glass.set_shader_parameter("axle",axle)
		paint.set_shader_parameter("rake",{"jeep":.15,"wagon":.255,"pickup":.349,"compact":.52}[id])
		tyre_finish = finish(preload("res://vehicles/finish.gdshader"))
		tyre_finish.set_shader_parameter("rubber",true)
		tyres.material_override = tyre_finish
	animate(0,0,PackedFloat32Array([0,0,0,0]))

# Use measured acceleration during a race and the recorded heading and
# speed during replay. Ignore jumps on recovery and cuts across the lap.
func _pose(dt: float) -> void:
	var car := get_parent()
	if not car or dt<=0.: return
	var velocity := Vector3.ZERO
	if car is RigidBody3D:
		velocity=car.linear_velocity
	elif "speed" in car:
		velocity=-global_basis.z*float(car.get("speed"))
	var delta_v := velocity-last_velocity
	last_velocity=velocity
	var load_g := global_basis.transposed()*delta_v/(9.81*dt)
	if delta_v.length_squared()>16.: load_g=Vector3.ZERO
	var goal := Vector3(clampf(look_angle*2.6,-1.,1.)*Settings.PILOT_LOOK,
		clampf(load_g.x,-1.,1.)*Settings.PILOT_LEAN,
		-clampf(load_g.z,-1.,1.)*Settings.PILOT_LEAN)
	head_angles=head_angles.lerp(goal,1.-exp(-dt/maxf(.001,Settings.PILOT_DELAY)))
	driver.multimesh.set_instance_custom_data(0,Color(.5+head_angles.x,.5+head_angles.y,.5+head_angles.z,.5))

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	if driver and driver.visible and crew_row==PLAYER_ROW: _pose(dt)
	sun_wait-=dt
	if sun_wait<=0.:
		sun_wait=1./Settings.CAR_SUN_RATE
		var axis := global_basis.z*axle
		var p := global_position
		var light := .5*(World.sun_at(p.x-axis.x,p.z-axis.z)+World.sun_at(p.x+axis.x,p.z+axis.z))
		sun_target=lerpf(1.-Settings.CAR_SUN_DEPTH,1.,light)
	if sun_level==sun_target: return
	sun_level=lerpf(sun_level,sun_target,1.-exp(-dt/Settings.CAR_SUN_TIME))
	if absf(sun_level-sun_target)<.001: sun_level=sun_target
	var step := roundi(sun_level*255.)
	if step==sun_step or not paint: return
	sun_step=step
	paint.set_shader_parameter("sun_visibility",sun_level)
	glass.set_shader_parameter("sun_visibility",sun_level)
	tyre_finish.set_shader_parameter("sun_visibility",sun_level)
	var tint := lerpf(1.-Settings.CAR_PILOT_SHADE,1.,sun_level)
	driver.multimesh.set_instance_color(0,Color(tint,tint,tint))

func dress(id: StringName) -> void:
	var look: Array = LIVERY[id]
	for k in 2:
		var tone := Color(look[k]).srgb_to_linear()
		paint.set_shader_parameter(["accent","second"][k],Vector3(tone.r,tone.g,tone.b))
	paint.set_shader_parameter("name_cell",look[2])
	var ink := Color(look[0 if id==&"compact" else 1]).srgb_to_linear()
	paint.set_shader_parameter("name_ink",Vector3(ink.r,ink.g,ink.b))
	glass.set_shader_parameter("banner",{"jeep":1.80,"wagon":1.86,"pickup":1.805,"compact":1.837}[String(id)])
	var dark := Color(look[1]).srgb_to_linear()
	glass.set_shader_parameter("ink",Vector3(dark.r,dark.g,dark.b)*.8)
	lamps=look[3]+look[4]
	if not look[4].is_empty():
		if not lamp_bars.has(id): lamp_bars[id]=pods(look[4])
		var bar := MeshInstance3D.new()
		bar.mesh=lamp_bars[id]
		bar.position.y=-.64
		bar.material_override=paint
		add_child(bar)
	glow = MultiMeshInstance3D.new()
	glow.position.y = -.64
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.extra_cull_margin = 3.
	glow.multimesh = MultiMesh.new()
	glow.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	glow.multimesh.mesh = QuadMesh.new()
	glow.multimesh.instance_count = lamps.size()*2
	_place_glows(PackedVector4Array(),PackedVector4Array(),0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://vehicles/glow.gdshader")
	mat.render_priority = 11
	glow.material_override = mat
	add_child(glow)
	glow.visible = Weather.mode!=&"clear"
	Weather.changed.connect(func(mode: StringName) -> void: glow.visible = mode!=&"clear")

## Round rally lamps on a bar, built here because the baked bodies do not have them.
func pods(at: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2(.5,.82))
	var ring := func(c: Vector3,r0: float,z0: float,r1: float,z1: float,tint: Color,n: Vector3) -> void:
		st.set_uv(Vector2(.5,9. if tint.r>.5 else (5. if tint.r>.3 else 7.)))
		st.set_color(tint)
		for i in 20:
			var u := i*TAU/20.
			var v := (i+1)*TAU/20.
			var q := [Vector3(cos(u)*r0,sin(u)*r0,z0),Vector3(cos(v)*r0,sin(v)*r0,z0),Vector3(cos(v)*r1,sin(v)*r1,z1),Vector3(cos(u)*r1,sin(u)*r1,z1)]
			for k: int in [0,1,2,0,2,3]:
				var w: Vector3 = q[k]
				var normal := n if n!=Vector3.ZERO else Vector3(w.x,w.y,0.).normalized()
				if tint.r>.5:
					normal=(n-Vector3(w.x,w.y,0.)*6.).normalized()
				st.set_normal(normal)
				st.add_vertex(c+w)
	for p: Vector4 in at:
		for x: float in [-p.x,p.x]:
			var c := Vector3(x,p.y,p.z)
			ring.call(c,p.w*.45,.13,p.w*1.08,.035,Color(.018,.018,.02),Vector3.ZERO)
			ring.call(c,p.w*1.08,.035,p.w*1.08,-.012,Color(.33,.33,.31),Vector3.ZERO)
			ring.call(c,p.w*1.08,-.012,p.w*.93,-.012,Color(.33,.33,.31),Vector3.FORWARD)
			ring.call(c,p.w*.93,-.012,p.w*.42,.012,Color(.55,.52,.44),Vector3.FORWARD)
			ring.call(c,p.w*.42,.012,.001,.004,Color(.66,.62,.50),Vector3.FORWARD)
	# Mounting bar behind the lamps.
	var wide: float = at[-1].x+.12
	var bar := Vector3(0,at[0].y-.02,at[0].z+.075)
	st.set_uv(Vector2(.5,3.))
	st.set_color(Color(.03,.029,.027))
	for i in 8:
		var u := i*TAU/8.
		var v := (i+1)*TAU/8.
		for k: Array in [[-wide,u],[wide,u],[wide,v],[-wide,u],[wide,v],[-wide,v]]:
			var out := Vector3(0,cos(k[1]),sin(k[1]))
			st.set_normal(out)
			st.add_vertex(bar+Vector3(k[0],0,0)+out*.02)
	st.index()
	return st.commit()

# pilot.py gives cloth alpha zero. Keep the jacket and harness below the
# hair tie, dropping whole disconnected pieces including all three patches.
static func _helmeted(source: Mesh) -> ArrayMesh:
	var src := source.surface_get_arrays(0)
	var points: PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=src[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray=src[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array=src[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array=src[Mesh.ARRAY_INDEX]
	var jacket_index := PackedInt32Array()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(source.surface_get_material(0))
	var count := 0
	for i in points.size():
		if colors[i].a>.1 or points[i].y>1.46:
			jacket_index.append(-1)
			continue
		jacket_index.append(count)
		count+=1
		var tint := colors[i]
		if tint.r8==72: tint=Color("32474600") # slate
		elif tint.r8==196: tint=Color("a69e8000") # orange yoke
		st.set_color(tint)
		st.set_normal(normals[i])
		st.set_uv(uv[i])
		st.add_vertex(points[i])
	for i in range(0,indices.size(),3):
		var a := jacket_index[indices[i]]
		var b := jacket_index[indices[i+1]]
		var c := jacket_index[indices[i+2]]
		if a<0 or b<0 or c<0: continue
		st.add_index(a)
		st.add_index(b)
		st.add_index(c)
	# Collar, chin guard, recessed visor, brow and crown. All use the
	# unmarked twill below the patch cells of the same pilot material.
	var seal := Color("24262800")
	var ivory := Color("dbd2b800")
	var stripe := Color("40565500")
	var visor := Color("21313c00")
	var profile := [
		[1.39,.063,.071,.296,seal],[1.45,.077,.085,.282,seal],
		[1.451,.124,.147,.244,seal],[1.466,.133,.160,.241,seal],
		[1.470,.135,.164,.239,ivory],[1.51,.144,.184,.231,ivory],
		[1.542,.148,.174,.242,ivory],[1.546,.149,.175,.242,stripe,seal],
		[1.554,.152,.177,.245,stripe,visor],[1.602,.155,.18,.249,stripe,visor],
		[1.628,.153,.175,.25,stripe,Color("53636a00")],
		[1.632,.154,.181,.245,stripe,seal],[1.641,.154,.182,.245,ivory],
		[1.681,.139,.154,.253,ivory],[1.72,.102,.112,.257,ivory],
		[1.744,.055,.058,.258,ivory],[1.751,0.,0.,.258,ivory]]
	var segments := 24
	for j: int in profile.size():
		var row: Array=profile[j]
		var lo: Array=profile[maxi(0,j-1)]
		var hi: Array=profile[mini(profile.size()-1,j+1)]
		var rise: float=hi[0]-lo[0]
		var slope: float=lo[1]-hi[1]
		var crown := j==profile.size()-1
		for k: int in segments+1:
			var angle := TAU*k/segments
			var x := sin(angle)
			var z := -cos(angle)
			st.set_normal(Vector3.UP if crown else Vector3(x*rise,slope,z*rise).normalized())
			st.set_color(row[5] if row.size()>5 and z<-.2 else row[4])
			st.set_uv(Vector2(.02+.96*k/segments,.87+.11*j/profile.size()))
			st.add_vertex(Vector3(.39+x*row[1],row[0],row[3]+z*row[2]))
			if j and k:
				var v := count+j*(segments+1)+k
				var u := v-segments-1
				st.add_index(u-1)
				st.add_index(u)
				st.add_index(v-1)
				if not crown:
					st.add_index(u)
					st.add_index(v)
					st.add_index(v-1)
	return st.commit()

# The bake tags body paint with V=2. Keep vertex occlusion, glass, badges
# and the crew strip intact. Never mutate a showroom or player resource.
func _painted(mesh: Mesh,tint: Color) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		if surface==0:
			var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			var colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
			for i in uv.size():
				if absf(uv[i].y-2.)<.01:
					tint.a=colors[i].a
					colors[i]=tint
			arrays[Mesh.ARRAY_COLOR]=colors
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

func rival_finish(id: StringName,tint: Color,alternate: bool) -> void:
	close_shell=_painted(shell.mesh,tint.srgb_to_linear())
	distant_shell=_painted(load("res://vehicles/"+String(id)+"_lod.res"),tint.srgb_to_linear())
	shell.mesh=close_shell
	close_tyre=wheels.mesh
	distant_tyre=load("res://vehicles/tyre_lod.res")
	if alternate:
		if numbers==null:
			# Swap the units digits in pairs on a shared copy of the door atlas.
			var source: Image=preload("res://vehicles/wear.jpg").get_image()
			var atlas: Image=source.duplicate()
			for i in 4:
				atlas.blit_rect(source,Rect2i((i^1)*256+128,56,118,182),Vector2i(i*256+128,56))
			atlas.generate_mipmaps()
			numbers=ImageTexture.create_from_image(atlas)
		paint.set_shader_parameter("grain",numbers)

func set_detail(level: int) -> void:
	if detail==level or not close_shell: return
	detail=level
	shell.mesh=close_shell if level==0 else distant_shell
	wheels.mesh=close_tyre if level==0 else distant_tyre
	cabin.visible=level<2
	driver.visible=level<2

# Match the centre of each lamp on impact and repair. The rain and snow
# halos are billboards, outside the shell's vertex shader.
func _place_glows(dents: PackedVector4Array,pushes: PackedVector4Array,count: int) -> void:
	for i in lamps.size()*2:
		var lamp: Vector4=lamps[i>>1]
		var p := Vector3(lamp.x if i&1 else -lamp.x,lamp.y,lamp.z)
		var offset := Vector3.ZERO
		var deepest := 0.
		for j in count:
			var dent := dents[j]
			var bend := (1.-smoothstep(.91,1.20,p.y))*(1.-p.distance_squared_to(Vector3(dent.x,dent.y,dent.z))/(dent.w*dent.w))
			if bend<=deepest: continue
			deepest=bend
			var push := pushes[j]
			offset=Vector3(push.x,push.y,push.z)*bend
			var side := maxf(0.,p.x*clampf(dent.x*3.,-1.,1.))
			offset.y-=offset.length()*(1.-smoothstep(.60,.78,p.y))*(Settings.DENT_SAG+Settings.DENT_TWIST*side)
		glow.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*lamp.w*9.5),p+offset))

func set_dents(dents: PackedVector4Array,pushes: PackedVector4Array,count: int) -> void:
	if not paint: return
	_place_glows(dents,pushes,count)
	if count:
		paint.set_shader_parameter("scratch_strength",Settings.DENT_SCRATCH)
	for mat: ShaderMaterial in [paint,glass]:
		if count:
			mat.set_shader_parameter("sag",Settings.DENT_SAG)
			mat.set_shader_parameter("twist",Settings.DENT_TWIST)
			mat.set_shader_parameter("crease",Settings.DENT_CREASE)
			mat.set_shader_parameter("dents",dents)
			mat.set_shader_parameter("pushes",pushes)
		mat.set_shader_parameter("dent_count",count)

func set_grime(value: float) -> void:
	grime = clampf(value,0.,1.)
	# Only upload the change when a visible amount has accumulated.
	var step := roundi(grime*255.)
	if step == grime_step: return
	grime_step = step
	paint.set_shader_parameter("grime",grime)
	glass.set_shader_parameter("grime",grime)
	tyre_finish.set_shader_parameter("grime",grime)

func animate(angle: float,spin: float,travel: PackedFloat32Array,turns := PackedFloat32Array()) -> void:
	for i in 4:
		var p := Vector3(width if i%2 else -width,-.25+travel[i],-axle if i<2 else axle)
		var b := Basis(Vector3.UP,-angle if i<2 else 0.)*Basis(Vector3.RIGHT,spin if turns.is_empty() else turns[i])
		if i%2==0: b = b*Basis(Vector3.UP,PI)
		# Keep the larger tyres on the contact plane as the suspension moves.
		if axle>1.4:
			b=b.scaled(Vector3.ONE*1.106)
			p.y+=.041
		wheels.set_instance_transform(i,Transform3D(b,p))
	for mat in ghost_materials+ghost_masks:
		if is_inside_tree():
			mat.set_shader_parameter("centre",global_position)
			mat.set_shader_parameter("show",show*lerpf(1.-Settings.CAR_GHOST_FADE,1.,sun_level))
	if paint:
		var car = get_parent()
		# The simulation wraps wheel spin each turn. A restart reuses this
		# model, while checkpoint recovery should preserve the accumulated dirt.
		var metres := absf(wrapf(spin-previous_spin,-PI,PI))*Settings.SPRING_RADIUS
		previous_spin = spin
		if car is RigidBody3D and not car.controls_enabled and car.s<5. and car.linear_velocity.length_squared()<1.:
			set_grime(0.)
		elif metres>.0001:
			set_grime(grime+metres/Track.length)
		paint.set_shader_parameter("brakes",1.7 if car.brake_amount>.1 else 0.)
		if detail>0: return
		look_angle=angle
		paint.set_shader_parameter("instruments",Vector4(angle*4.2,car.rpm/8000.,car.speed_kmh()/160.,car.gear))
		glass.set_shader_parameter("soak",car.splash.soak if "splash" in car else 0.)
		glass.set_shader_parameter("phase",fposmod(Time.get_ticks_msec()*.0057,TAU))
		paint.set_shader_parameter("sweep",Weather.wetness*(.81-.81*cos(Time.get_ticks_msec()*.0057)))
