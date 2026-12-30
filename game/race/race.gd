extends Node3D

const Replay = preload("replay.gd")
const Dummy = preload("standin.gd")
const CAR = "res://vehicles/rally_car.tscn"
const OPTIONS = [["Low","Medium","High"],["70%","85%","100%"],["Mute","25%","50%","75%","100%"],["km/h","mph"],["Off","On"],["Off","On"],["Off","On"],["Off","On"]]
var prefs = [1,1,3,0,1,1,0,1]
var screen = "menu"
var back = "menu"
var row = 0
var vehicles
var index = 0
var weather = 0
var car
var ghost
var camera
var hud
var audio
var testing = false
var auto = false
var ready_ground = false
var warm_frames = 0
var capture = ""
var capture_delay = 0.0

var sweep = 0.0
var countdown = 0.0
var elapsed = 0.0
class Route:
	var progress := 0.
	var good := 0.
	var gate := 1
	var missed := false
	var eligible := true
	var uncounted := false
	var left_start := false
	var previous := Vector3.ZERO
	var searched := Vector3.INF
	var anchor := Vector2.ZERO
	var stationary := 0.
	var reversing := 0.
	var wrong := false
	var river := false
	var rim := false
	var stuck := false

var route := Route.new()
var progress: float:
	get: return route.progress
	set(value): route.progress=value
var gate: int:
	get: return route.gate
var missed: bool:
	get: return route.missed
var wrong: bool:
	get: return route.wrong
var penalty = 0
var difficulty := 1
var damage := preload("damage.gd").new()
var slow_left := 0.
var preview
var times = {}
var record = false
var diff = 0.0
var flash = 0.0
var run = Replay.new()
var pb = Replay.new()
var path = ""
var show = null               ## the television replay while it runs
var menu_best = 0.0

func _ready():
	process_priority=10
	process_physics_priority=10
	_fit_barriers()
	process_mode=Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--eventpage="): capture=arg.trim_prefix("--eventpage=")
	auto="--autoplay" in OS.get_cmdline_user_args() or capture=="drive"
	weather=Weather.MODES.find(Weather.mode)
	vehicles=load("res://vehicles/rally_car.gd").list() if ResourceLoader.exists(CAR) else Dummy.list()
	add_to_group("rally_control")
	if ResourceLoader.exists(CAR):
		preview=preload("showroom.gd").new()
		add_child(preview)
		preview.prepare(vehicles)
		if not testing: World.set_focus(preview)
		if capture in ["vehicle","weather"]:
			row=1 if capture=="vehicle" else 2
			capture="menu"
	var layer=CanvasLayer.new()
	add_child(layer)
	hud=preload("res://ui/stage.gd").new()
	hud.r=self
	layer.add_child(hud)
	audio=preload("res://audio/stage.gd").new()
	audio.r=self
	add_child(audio)
	var cfg=ConfigFile.new()
	prefs[0]=World.quality
	if not testing and cfg.load("user://rally.cfg")==OK:
		for i in prefs.size():
			prefs[i]=clampi(int(cfg.get_value("options",str(i),prefs[i])),0,OPTIONS[i].size()-1)
	if not testing:
		for i in vehicles.size():
			if str(vehicles[i].id)==str(cfg.get_value("last","car","jeep")): index=i
		if not "--weather" in " ".join(OS.get_cmdline_user_args()):
			weather=clampi(int(cfg.get_value("last","weather",weather)),0,2)
			if Weather.mode!=Weather.MODES[weather]: Weather.set_mode(Weather.MODES[weather])
		if preview: preview.select(index)
	apply()
	read_best()
	if capture=="settings":
		switch("settings")
	if auto:
		start()

# Event builds a deep box for each whole spectator pen, even with the
# back rows hidden. Match just the four visible rope spans on each bend.
func _fit_barriers():
	var event=get_node_or_null("../Event")
	if not event or event.get_script()!=preload("res://event/event.gd") or not event.body: return
	for shape in event.body.get_children():
		if not shape is CollisionShape3D or not shape.shape is BoxShape3D: continue
		if not shape.shape.size.is_equal_approx(Vector3(6.9,3,17.5)): continue
		for g in event.GROUPS:
			var centre=Track.pose_at(g[0],15*g[1]).origin
			if centre.distance_to(shape.position)>1.: continue
			for j in range(-8,8,4):
				var a=Track.pose_at(g[0]+j,11.6*g[1]).origin
				var b=Track.pose_at(g[0]+j+4,11.6*g[1]).origin
				var span=shape if j==-8 else CollisionShape3D.new()
				span.shape=BoxShape3D.new()
				span.shape.size=Vector3(.12,1.23,a.distance_to(b)+.06)
				span.transform=Transform3D(Basis.looking_at(b-a),a.lerp(b,.5)+Vector3.UP*.615)
				if span!=shape: event.body.add_child(span)
			break

func apply():
	if testing: return
	if World.quality!=prefs[0]: World.apply_quality(prefs[0])
	get_viewport().msaa_3d=Viewport.MSAA_2X if prefs[0]==2 else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale=[.70,.85,1.0][prefs[1]]
	AudioServer.set_bus_volume_db(0,linear_to_db(prefs[2]*.25))
	remember()

func remember():
	if testing: return
	var cfg=ConfigFile.new()
	cfg.set_value("last","car",str(vehicles[index].id))
	cfg.set_value("last","weather",weather)
	for i in prefs.size(): cfg.set_value("options",str(i),prefs[i])
	cfg.save("user://rally.cfg")

func save_path():
	return "user://stage_%s_%s.sar"%[vehicles[index].id,Weather.MODES[weather]]

func read_best():
	menu_best=0.0
	if testing: return
	if times.is_empty():
		for spec in vehicles:
			for mode in Weather.MODES:
				var key="user://stage_%s_%s.sar"%[spec.id,mode]
				var last=Replay.new()
				last.restore(key,Track.checkpoints.size())
				times[key]=last.best
	menu_best=times.get(save_path(),0.0)

func switch(page):
	screen=page
	Engine.time_scale=Settings.CRASH_SLOW if page=="slow" else 1.
	if preview:
		preview.visible=page=="menu"
		if preview.visible: preview.add_to_group("vehicle")
		else: preview.remove_from_group("vehicle")
		if preview.visible:
			preview.eye.current=true
			if not testing: World.set_focus(preview)
	if car and page=="menu":
		read_best()
		car.controls_enabled=false
		car.hide()
		if car is RigidBody3D: car.freeze=true
		car.process_mode=Node.PROCESS_MODE_DISABLED
		ghost.hide()
	row=0
	get_tree().paused=screen in ["pause","wreck"] or (screen=="settings" and back!="menu")

func _exit_tree():
	Engine.time_scale=1.

func start():
	remember()
	switch("loading")
	if car:
		car.free()
		ghost.free()
		camera.free()
	var id=vehicles[index].id
	path=save_path()
	if not testing: Weather.set_mode(Weather.MODES[weather])
	pb=Replay.new()
	if not testing: pb.restore(path,Track.checkpoints.size())
	var real=not testing and ResourceLoader.exists(CAR)
	car=load(CAR).instantiate() if real else Dummy.new()
	ghost=load("res://vehicles/ghost_car.tscn").instantiate() if real else Dummy.new()
	camera=load("res://vehicles/car_camera.gd").new() if real else Camera3D.new()
	for c in [car,ghost]:
		c.process_mode=Node.PROCESS_MODE_PAUSABLE
		c.setup(id)
		add_child(c)
	add_child(camera)
	camera.current=true
	camera.process_mode=Node.PROCESS_MODE_PAUSABLE
	if real:
		camera.target=car
		car.racing=true
		damage=car.damage
	else:
		damage=preload("damage.gd").new()
	damage.impact.connect(_impact)
	if car is RigidBody3D: car.freeze=true
	car.autopilot=auto
	car.controls_enabled=false
	car.place(Track.pose_at(0))
	ghost.show_state(car.ghost_state())
	warm_frames=0
	ready_ground=testing
	if not testing:
		World.focus_ready.connect(func(): ready_ground=true,CONNECT_ONE_SHOT)
		World.set_focus(car)
	sweep=1.75
	if testing: warm_frames=3

func retry():
	switch("count")
	run=Replay.new()
	penalty=0
	route=Route.new()
	damage.multiplier=Settings.DIFFICULTY[difficulty].player_damage
	damage.repair()
	slow_left=0.
	elapsed=0.0
	flash=0
	record=false
	diff=0
	ghost.hide()
	car.controls_enabled=false
	if car is RigidBody3D: car.freeze=true
	car.place(Track.pose_at(0))
	route.previous=car.global_position
	countdown=3.0
	audio.reset()
	audio.play("tay_yaar",true)
	audio.play("beep")

func can_replay():
	return not run.invalid and run.frames.size()>run.STRIDE*30

func watch(on: bool):
	if on==(show!=null): return
	if on:
		show=preload("broadcast.gd").new()
		add_child(show)
		show.open(run,vehicles[index].id)
		show.process_mode=Node.PROCESS_MODE_PAUSABLE
		show.eye.current=true
		ghost.hide()
	else:
		show.free()
		show=null
		camera.current=true
	car.visible=not on
	car.process_mode=Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_PAUSABLE
	if not testing: World.set_focus(show.car if on else car)
	switch("replay" if on else "result")

func _impact(_kind: int, kmh: float, _point: Vector3):
	if camera and camera.has_method("shake"): camera.shake(kmh*Settings.CRASH_SHAKE)
	if damage.broken: route.eligible=false

func reset_car():
	if screen!="drive" or damage.broken: return
	var target=progress if missed else minf(route.good,progress)
	_recover(minf(target,next_gate()-Settings.RECOVER_GAP),Settings.RECOVER_PENALTY)

func _recover(target: float,cost: int):
	progress=target
	route.good=target
	car.place(Track.pose_at(target))
	route.previous=car.global_position
	route.searched=Vector3.INF
	penalty+=cost
	elapsed+=cost
	route.missed=false
	route.uncounted=false
	route.river=false
	route.stuck=false
	route.rim=false
	route.stationary=0.
	route.reversing=0.
	route.wrong=false
	flash=0.
	run.record(elapsed,progress,car.ghost_state())
	audio.seek(progress)

func repair_car():
	if screen!="wreck" or difficulty!=0: return
	damage.repair(Settings.REPAIR_HEALTH)
	_recover(Track.checkpoints[gate-1],Settings.REPAIR_PENALTY)
	car.controls_enabled=true
	switch("drive")

func next_gate():
	return Track.length if gate==Track.checkpoints.size() else Track.checkpoints[gate]

func _drive(dt: float):
	if damage.broken:
		route.eligible=false
		car.controls_enabled=false
		slow_left=Settings.CRASH_DURATION
		switch("slow")
		return
	var pos: Vector3=car.global_position
	var flat=Vector2(pos.x,pos.z)
	route.rim=not World.FINE.grow(-Settings.RIM_WARNING).has_point(flat)
	if not World.FINE.grow(-Settings.RIM_RETURN).has_point(flat):
		_recover(minf(route.good,progress),0)
		return
	route.river="wading" in car and car.wading
	var trying="throttle" in car and maxf(car.throttle,car.brake_amount)>Settings.RECOVER_PEDAL
	if not trying or route.stationary==0. or flat.distance_to(route.anchor)>Settings.RECOVER_MOVE:
		route.anchor=flat
		route.stationary=0.
	if trying: route.stationary+=dt
	route.stuck=car.global_basis.y.y<Settings.RECOVER_UP or route.stationary>=Settings.RECOVER_WAIT-.000001
	var p=Track.locate(pos,fposmod(progress,Track.length))
	if p.distance>Settings.ROAD_SEARCH and pos.distance_to(route.searched)>=Settings.ROAD_RECHECK:
		# Sample every 20 m, then refine with the normal 60 m search.
		var best=INF
		var near_s=0.
		var points: PackedVector3Array=Track.points
		for i in range(0,points.size(),Settings.ROAD_STRIDE):
			var gap: Vector3=points[i]-pos
			var d: float=gap.x*gap.x+gap.z*gap.z
			if d<best:
				best=d
				near_s=i*Track.step
		p=Track.locate(pos,near_s)
		route.searched=pos
	if "s" in car: car.s=p.s
	advance(p.s,p.distance,dt)

# Fraction along the swept path and distance across the gate. A jump in
# nearest road station alone can never award a checkpoint.
func crossing(a: Vector3,b: Vector3,line: float) -> Vector2:
	var centre=Track.pos_at(line)
	var forward=Track.dir_at(line).slide(Vector3.UP).normalized()
	var start=(a-centre).dot(forward)
	var end=(b-centre).dot(forward)
	if start>=0. or end<0.: return Vector2(-1,INF)
	var f=-start/(end-start)
	return Vector2(f,(a.lerp(b,f)-centre).slide(Vector3.UP).length())

func advance(s: float,distance: float,dt: float):
	var old=progress
	var delta=wrapf(s-progress,-Track.length*.5,Track.length*.5)
	progress+=delta
	if s>Track.checkpoints[1]*.5 and s<(Track.checkpoints[-1]+Track.length)*.5:
		route.left_start=true
	route.reversing=route.reversing+dt if delta<-.25*dt else 0.
	route.wrong=route.reversing>=1.-.000001
	var line=next_gate()
	var pos: Vector3=car.global_position
	var before=route.previous
	route.previous=pos
	var pass_at=crossing(before,pos,line)
	var finish=gate==Track.checkpoints.size()
	if pass_at.y<=Settings.CHECKPOINT_WIDTH+.0005:
		# Re-anchor after a loop cut or a return through a missed checkpoint.
		progress=line+wrapf(s-line,-Track.length*.5,Track.length*.5)
		route.missed=false
		route.uncounted=false
		var t=elapsed+dt*pass_at.x
		run.splits.append(t)
		if pb.best: diff=t-pb.splits[gate-1]
		flash=2.0
		if finish:
			elapsed=t
			run.record(t,progress,car.ghost_state())
			record=route.eligible and not auto and not run.invalid and (not pb.best or t<pb.best)
			if record:
				run.best=t
				run.save(path)
				times[path]=t
			car.controls_enabled=false
			switch("result")
			audio.play("new_record" if record else "stage_complete",true)
			return
		route.gate+=1
		route.good=line
		audio.play(["checkpoint","good_pace","keep_pushing","checkpoint","shah_baash","on_track","well_done","keep_pushing","last_sector"][gate-2],true)
	else:
		# Ignore distant extensions of this line on unrelated bends. A cut
		# that jumps over the expected station still requires a return.
		var near_line=absf(wrapf(s-line,-Track.length*.5,Track.length*.5))<Settings.ROAD_SEARCH
		var bypass=old<line and progress>=line and (not near_line or delta>Settings.ROAD_SEARCH)
		if (near_line and pass_at.x>=0.) or bypass:
			route.missed=true
			route.eligible=false
		var at_start=absf(wrapf(s,-Track.length*.5,Track.length*.5))<Settings.ROAD_SEARCH
		if at_start and (missed or gate>1 or route.left_start) and crossing(before,pos,0.).x>=0.:
			route.missed=true
			route.eligible=false
			route.uncounted=true
	if not missed and not route.river and not route.stuck and distance<=Track.half_width and progress<next_gate():
		route.good=progress
	elapsed+=dt
	flash-=dt
	if pb.best and flash<=0: diff=elapsed-pb.time_at(progress)
	if not run.invalid and run.frames.size()/run.STRIDE<=floori(elapsed*15+.000001):
		run.record(elapsed,progress,car.ghost_state())
	ghost.visible=pb.best>0 and prefs[5] and elapsed<=pb.best
	if ghost.visible:
		if "model" in ghost and "show" in ghost.model: ghost.model.show=smoothstep(3.2,6.5,ghost.global_position.distance_to(car.global_position))
		ghost.show_state(pb.sample(elapsed))

func _physics_process(dt):
	if not testing: tick(dt)

func tick(dt):
	if screen=="loading" and ready_ground and warm_frames>=(3 if testing else 7):
		ghost.hide()
		switch("sweep")
		audio.play("get_ready",true)
	elif screen=="sweep":
		sweep-=dt
		if sweep<=0: retry()
	elif screen=="count":
		var n=ceil(countdown)
		countdown-=dt
		if countdown<.00001:
			switch("drive")
			if car is RigidBody3D: car.freeze=false
			car.controls_enabled=true
			audio.play("go")
			run.record(0,0,car.ghost_state())
		elif ceil(countdown)<n:
			audio.play("beep")
	elif screen=="drive":
		_drive(dt)
	elif screen=="slow":
		slow_left-=dt/Settings.CRASH_SLOW
		if slow_left<=.000001: switch("wreck")
	elif screen=="replay":
		progress=show.s
		if show.finished(): watch(false)

## The menu photograph shows the jeep in clear weather. Any other choice is shown as it is.
func live():
	return screen=="menu" and preview and (row in [1,2] or weather!=0 or str(vehicles[index].id)!="jeep")

func _process(_dt):
	if live():
		preview.frame(_dt)
	if capture!="" and screen==capture:
		capture_delay+=_dt
		if capture_delay>1.6:
			capture=""
			await RenderingServer.frame_post_draw
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--out="):
					get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--out="))
					print("SHOT ",screen)
					audio.shutdown()
					await get_tree().create_timer(.3).timeout
					get_tree().quit()
	if not car or testing: return
	if screen=="loading":
		warm_frames+=1
		# Draw the cockpit and bonnet once behind the loading card, so their shaders are ready.
		if "mode" in camera: camera.mode=[0,2,4,3,0][mini(warm_frames,4)]
		if camera.has_method("orbit") and warm_frames>3: camera.orbit(warm_frames*.82)
	if screen=="sweep" and camera.has_method("orbit"):
		camera.orbit(sweep*1.6)
	elif not camera.has_method("orbit"):
		camera.transform=car.transform.translated_local(Vector3(0,3,7))
		camera.look_at(car.position)
	if "shake_enabled" in camera: camera.shake_enabled=bool(prefs[4])
	

func _notification(what):
	# A hidden or unfocused window stops the clock and the engine.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and (screen=="slow" or (not testing and not auto and screen in ["count","drive"])):
		back=screen
		switch("pause")

func _input(e):
	if not hud: return
	if e is InputEventScreenTouch: hud.touch=true
	var tap=e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION)
	if screen=="drive" and tap and e.pressed and hud.show_recover():
		var p=hud.get_global_transform_with_canvas().affine_inverse()*e.position
		if hud.recover_rect().has_point(p):
			reset_car()
			get_viewport().set_input_as_handled()
			return
	if (e is InputEventMouseMotion or e is InputEventMouseButton) and screen in hud.LAYOUT:
		var pos=hud.get_global_transform_with_canvas().affine_inverse()*e.position
		var slot=hud.hit(screen,pos)
		if e is InputEventMouseMotion and slot>=0: row=slot
		if e is InputEventMouseButton and e.pressed:
			var edit=(screen=="menu" and slot in [1,2]) or (screen=="settings" and slot in range(8))
			if slot>=0 and (edit or e.button_index==MOUSE_BUTTON_LEFT): row=slot
			if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				var up=e.button_index==MOUSE_BUTTON_WHEEL_UP
				if slot>=0 and edit: handle(KEY_LEFT if up else KEY_RIGHT)
				else: handle(KEY_UP if up else KEY_DOWN)
			elif slot>=0 and e.button_index==MOUSE_BUTTON_LEFT:
				handle(KEY_LEFT if edit and hud.previous(pos) else KEY_ENTER)
	elif e is InputEventJoypadButton and e.pressed:
		var buttons={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_BACK:KEY_BACKSPACE,JOY_BUTTON_X:KEY_R,JOY_BUTTON_Y:KEY_C}
		if e.button_index in buttons: handle(buttons[e.button_index])
	elif e is InputEventKey and e.pressed and not e.echo:
		handle(e.keycode)

func handle(k):
	if screen in ["count","drive","sweep","slow"]:
		if k==KEY_ESCAPE and screen!="sweep":
			back=screen
			switch("pause")
		elif k==KEY_BACKSPACE: retry()
		elif k==KEY_R and screen=="drive": reset_car()
		return
	if screen=="loading": return
	if screen=="wreck" and k==KEY_BACKSPACE:
		retry()
		return
	if screen=="replay":
		if k in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_BACKSPACE]: watch(false)
		elif k==KEY_C: show.next_camera()
		elif k in [KEY_LEFT,KEY_RIGHT]: show.skip(10 if k==KEY_RIGHT else -10)
		return
	if k==KEY_ESCAPE:
		if screen=="pause": switch(back)
		elif screen=="settings": switch("pause" if back!="menu" else "menu")
		else: switch("menu")
		return
	var n=hud.rows(screen)
	if k==KEY_DOWN or k==KEY_UP: row=posmod(row+(1 if k==KEY_DOWN else -1),n)
	var d=-1 if k==KEY_LEFT else 1
	# The handbrake key may still be down at the finish, so it does not confirm there.
	var ok=k in [KEY_ENTER,KEY_KP_ENTER] or (k==KEY_SPACE and screen not in ["result","wreck"])
	if not ok and k not in [KEY_LEFT,KEY_RIGHT]: return
	match screen:
		"menu":
			if row==1:
				index=posmod(index+d,vehicles.size())
				if preview: preview.select(index)
				read_best()
				remember()
			elif row==2:
				weather=posmod(weather+d,3)
				Weather.set_mode(Weather.MODES[weather])
				if preview and Weather.wetness==0:
					for m in preview.models: m.paint.set_shader_parameter("sweep",0.0)
				read_best()
				remember()
			elif ok and row==0: start()
			elif ok:
				back="menu"
				switch("settings")
		"settings":
			if row<8:
				prefs[row]=posmod(prefs[row]+d,OPTIONS[row].size())
				apply()
			elif ok: handle(KEY_ESCAPE)
		"pause":
			if ok:
				match row:
					0: switch(back)
					1: retry()
					2: switch("settings")
					3: switch("menu")
		"wreck":
			if ok:
				if row==0 and difficulty==0: repair_car()
				elif row==n-2: retry()
				else: switch("menu")
		"result":
			if ok:
				if row==0:
					if record: pb=run
					retry()
				elif row==1:
					if can_replay(): watch(true)
				else: switch("menu")
