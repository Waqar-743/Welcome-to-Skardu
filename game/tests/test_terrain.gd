extends SceneTree

var failed := false
var errors := {}

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, msg: String) -> void:
	if not ok:
		if not failed or msg not in errors:
			errors[msg]=true
			if errors.size()<20: push_error(msg)
		failed = true

func check_spectators(w: Node, track: Node) -> void:
	var groups: Array = w.map_data.crowd
	for group: Array in groups:
		var s: int = group[0]
		var side: int = group[1]
		var centre: Vector3 = track.pose_at(s,15*side).origin
		for i in 36:
			var d := Vector3(6.,0.,0.).rotated(Vector3.UP,PI*i/36.)
			var rise := absf(w.height_at(centre.x+d.x,centre.z+d.z)-w.height_at(centre.x-d.x,centre.z-d.z))
			check(rise <= 12.*tan(deg_to_rad(12.)),"Spectator slope at %d" % s)
		for offset: int in [0,18]:
			var eye: Vector3 = track.pose_at(s-offset).origin + Vector3.UP*1.25
			for j: int in [-4,0,4]:
				for r: int in [14,18]:
					var head: Vector3 = track.pose_at(s+j,side*r).origin + Vector3.UP*1.05
					for i in range(1,32):
						var p := eye.lerp(head,i/32.)
						check(w.height_at(p.x,p.z) < p.y,"Spectator screened at %d" % s)


func _run() -> void:
	await process_frame
	var w := root.get_node("World")
	var track := root.get_node("Track")
	var weather := root.get_node("Weather")
	check_spectators(w,track)
	var tick_distance := float(Settings.DRIVE_TOP.max())/(3.6*Engine.physics_ticks_per_second)
	check(tick_distance<track.step,"Rival projection must cover one tick at top speed")
	var rim := 0.0
	for i in 1537:
		for p: Vector2 in [Vector2(i,0),Vector2(0,i),Vector2(i,1536),Vector2(1536,i)]:
			var q: Vector2 = w.FINE.position + p * 2
			var outside := q + (p - Vector2(768,768)) * .000001
			rim = maxf(rim, absf(w.fine[int(p.y)*1537+int(p.x)] - w.height_at(outside.x,outside.y)))
	check(rim < .01, "Fine rim height discontinuity %f" % rim)
	check(track.length == w.map_data.length and track.half_width == w.map_data.half_width and track.checkpoints.size() >= 2 and track.checkpoints[0] == 0, "Track dimensions")
	var prev := -1.0
	for s: float in track.checkpoints:
		check(s > prev and s < track.length, "Checkpoint ordering")
		prev = s
	var grade := 0.0
	for i in int(track.length):
		var p: Vector3 = track.pose_at(i).origin
		var next: Vector3 = track.pose_at(i+1).origin
		grade = maxf(grade, absf(next.y-p.y)/Vector2(p.x-next.x,p.z-next.z).length())
		check(not w.is_water(p.x,p.z) or track.fords[track.index(i)]>0., "Deep water on road at %d" % i)
		var uv: Vector2 = (Vector2(p.x,p.z)-w.FINE.position)*.5
		var j := int(uv.y)*1537+int(uv.x)
		var f := uv-uv.floor()
		var upper := f.x+f.y>1
		var y: float = w.fine[j+1538 if upper else j]*absf(1-f.x-f.y) + w.fine[j+1]*minf(f.x,1-f.y) + w.fine[j+1537]*minf(f.y,1-f.x)
		check(absf(y-p.y)<.001, "Drawn triangle mismatch at %d" % i)
		if i%17 == 0:
			var offset := float(i%9-4)
			var hit: Dictionary = track.locate(track.pose_at(i,offset).origin)
			check(absf(wrapf(hit.s-i,-track.length*.5,track.length*.5))<.5 and absf(hit.lateral-offset)<.2,"Pose round trip at %d" % i)
	check(grade < .28, "Maximum grade %f" % grade)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(w.data_path("rally.json")))
	var jumps: Array = data.get("jumps",[])
	if w.deosai:
		check(track.length>=6000. and track.length<=6500. and track.half_width==3.5,"Deosai length and width")
		check(w.map_data.hairpins.size()>=2 and not jumps.is_empty(),"Hairpins and jumps")
		check(w.map_data.fords.size()>=3,"At least three fords")
		for ford in w.map_data.fords:
			var middle: float = (ford.s0+ford.s1)*.5
			var at: Vector3 = track.pos_at(middle)
			var depth: float = ford.level-w.height_at(at.x,at.z)
			check(depth>0. and depth<=.45 and track.fords[track.index(middle)]>0.,"Ford depth %s"%depth)
	else:
		check(jumps.size() >= 5 and jumps.size() <= 7, "Expected 5 to 7 baked jumps")
	var last_jump := 120.
	for crest: float in jumps:
		check(crest >= last_jump and crest < track.length,"Jump order or start clearance")
		for offset in range(-16,61):
			check(absf(track.curvature_at(crest+offset)) < .01,"Jump near tight bend at %d" % crest)
		var top: Vector3 = track.pose_at(crest).origin
		var before: Vector3 = track.pose_at(crest-4.).origin
		var after: Vector3 = track.pose_at(crest+4.).origin
		check((2.*top.y-before.y-after.y)/16. > 9.81/625.,"Weak jump at %d" % crest)
		last_jump = crest+60.
	var centre: Vector2 = w.FINE.get_center()
	var rocks: PackedVector3Array = w.rocks_near(centre.x,centre.y,2200.)
	check(not rocks.is_empty(),"Missing solid rocks")
	for stone: Vector3 in rocks:
		var clearance: float = absf(track.lateral_at(stone.x,stone.z))-stone.y-track.half_width
		if w.deosai and clearance<3.5:
			var flat := Vector3(stone.x,0,stone.z)
			var loc: Dictionary = track.locate(flat)
			check(absf(loc.lateral)>=track.half_width+stone.y+1.,"Moraine rock obstructs road")
		else: check(clearance >= 3.5,"Rock inside road clearance at %s" % stone)
		check(not w.clear_zone(Vector2(stone.x,stone.z)),"Paddock rock")
		var local: PackedVector3Array = w.rocks_near(stone.x,stone.z,.1)
		check(local.has(stone),"Missing rock in local query")
	print("terrain jumps=",jumps," rocks=",rocks.size())
	# Find a penumbra in the actual bake, then test its four texels at half distance.
	var edge := Vector2.ZERO
	var found := false
	for z in range(0,1536,16):
		if found:
			break
		for x in range(0,1536,16):
			var p: Vector2 = w.FINE.position+Vector2(x,z)*2.
			var sun: float = w.sun_at(p.x,p.y)
			if sun > .05 and sun < .95:
				edge = p
				found = true
				break
	check(found,"No penumbra in clear weather")
	var mid: float = w.sun_at(edge.x+1.,edge.y+1.)
	var mean: float = (w.sun_at(edge.x,edge.y)+w.sun_at(edge.x+2.,edge.y)
			+w.sun_at(edge.x,edge.y+2.)+w.sun_at(edge.x+2.,edge.y+2.))*.25
	check(absf(mid-mean)<.0001,"Sun interpolation")
	check(w.sun_at(0.,0.)==1.,"Outside sun field")
	var probe := ColorRect.new()
	probe.size = Vector2(32,32)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """shader_type canvas_item;
global uniform float wetness;
global uniform float snow_cover;
void fragment(){ COLOR=vec4(wetness,snow_cover,0.,1.); }"""
	probe.material = material
	root.add_child(probe)
	for mode in [&"rain",&"snow",&"clear"]:
		weather.set_mode(mode)
		check(w.sun_at(edge.x+1.,edge.y+1.)==(mid if mode==&"clear" else 1.),"Sun response in %s" % mode)
		check(weather.wetness==float(mode==&"rain") and weather.snow==float(mode==&"snow"),"Weather values")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var sample := root.get_texture().get_image().get_pixel(8,8)
			check(absf(sample.r-weather.wetness)<.01 and absf(sample.g-weather.snow)<.01,"Shader globals for %s" % mode)
		else:
			for key in ["wetness","snow_cover"]:
				check(ProjectSettings.get_setting("shader_globals/"+key,{}).get("type")=="float","Global declaration")
	print("terrain rim=",rim," grade=",grade," failed=",failed)
	quit(int(failed))
