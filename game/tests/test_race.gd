extends SceneTree
var fails=0

func _initialize():
	_run.call_deferred()

func check(ok,what):
	if not ok:
		fails+=1
		push_error(what)

func mouse(race,x,y,button=0):
	var e
	if button:
		e=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=true
	else:
		e=InputEventMouseMotion.new()
	e.position=race.hud.get_global_transform_with_canvas()*Vector2(x,y)
	race._input(e)

func click_row(race,i,side=1,button=MOUSE_BUTTON_LEFT):
	var rect=race.hud.row_rect(race.screen,i)
	var x=rect.get_center().x+side*(rect.size.x*.5-22)
	mouse(race,x,rect.get_center().y,button)

func touch_row(race,i,fraction):
	var rect=race.hud.row_rect(race.screen,i)
	var e=InputEventScreenTouch.new()
	e.pressed=true
	e.position=race.hud.get_global_transform_with_canvas()*Vector2(rect.position.x+fraction*rect.size.x,rect.get_center().y)
	race._input(e)

func move_to(race,track,s,side=0.,dt=.1):
	race.car.transform=track.pose_at(s,side)
	race.tick(dt)

func finish_lap(race,track):
	for i in range(race.gate,track.checkpoints.size()+1):
		var line=track.length if i==track.checkpoints.size() else track.checkpoints[i]
		move_to(race,track,line-3)
		move_to(race,track,line+3)

func shortcut(race,track):
	# Cross the open ground inside Deosai's hairpins from one leg to another.
	race.retry()
	race.switch("drive")
	for s in range(0,1700,4): move_to(race,track,s,0.,.02)
	var gate=race.gate
	var from=track.pos_at(1700.)
	var to=track.pos_at(2100.)
	var count=ceili(from.distance_to(to)/4.)
	for i in count+1:
		race.car.position=from.lerp(to,float(i)/count)
		race.tick(.02)
	check(race.missed and race.route.cut>1600. and race.hud.show_recover(),"shortcut noticed")
	for s in range(2100,2200,4): move_to(race,track,s,0.,.02)
	check(race.missed and race.gate==gate,"no gate after a shortcut")
	race.handle(KEY_R)
	check(not race.missed and race.route.cut<0. and race.progress<1760.,"back to where the road was left")
	for s in range(int(race.progress),2200,4): move_to(race,track,s,0.,.02)
	check(race.gate==gate+1 and not race.missed,"gate counts on the road")

func rules(race,track):
	var line=track.checkpoints[1]
	race.retry()
	race.switch("drive")
	move_to(race,track,line-1,13)
	move_to(race,track,line+1,13)
	check(race.gate==2 and race.route.eligible,"wide gate")
	move_to(race,track,line+30)
	move_to(race,track,line+5)
	race.handle(KEY_R)
	check(race.gate==2 and race.progress<=line+6,"no gain reversing")
	for i in range(2,track.checkpoints.size()):
		move_to(race,track,track.checkpoints[i]-2)
		move_to(race,track,track.checkpoints[i]+2)
	move_to(race,track,track.length-2,16)
	move_to(race,track,2,16)
	check(race.screen=="drive" and race.missed and race.route.uncounted and race.gate==track.checkpoints.size(),"wide finish")
	race.handle(KEY_R)
	check(race.progress<track.length and race.progress>track.length-20,"return before finish")
	move_to(race,track,2)
	check(race.screen=="result" and not race.record,"finish after miss")
	race.retry()
	race.switch("drive")
	move_to(race,track,line-1,11)
	move_to(race,track,line+1,16)
	check(race.gate==2 and race.route.eligible,"use width at crossing")
	race.retry()
	race.switch("drive")
	move_to(race,track,line-2,20)
	move_to(race,track,line+2,20)
	check(race.missed and race.gate==1 and race.hud.show_recover(),"wide miss")
	move_to(race,track,line-2)
	check(race.gate==1,"reverse does not count")
	move_to(race,track,line+2)
	check(not race.missed and race.gate==2,"return through missed gate")
	finish_lap(race,track)
	check(race.screen=="result" and not race.record,"miss stays off leaderboard")
	race.retry()
	race.switch("drive")
	move_to(race,track,line-2,-18)
	move_to(race,track,line+2,-18)
	var before=race.elapsed
	race.handle(KEY_R)
	check(is_equal_approx(race.elapsed,before+Settings.RECOVER_PENALTY) and race.penalty==3,"recovery cost")
	check(not race.missed and race.gate==1 and absf(race.progress-line+Settings.RECOVER_GAP)<.01,"recovery before miss")
	move_to(race,track,line+2)
	check(race.gate==2 and not race.route.eligible,"recovered gate")
	race.retry()
	race.switch("drive")
	move_to(race,track,50)
	move_to(race,track,55,-200,8)
	check(not race.missed and not race.route.stuck and race.penalty==0 and race.car.position.distance_to(track.pos_at(55))>190,"free drive at 200 m")
	check(not race.hud.show_recover(),"no idle hint")
	race.car.rotate_object_local(Vector3.FORWARD,PI*.75)
	race.tick(.1)
	var button=race.hud.recover_rect()
	check(race.hud.show_recover() and button.size.y*race.hud.scale.y>=96,"side recovery")
	mouse(race,button.get_center().x,button.get_center().y,MOUSE_BUTTON_LEFT)
	check(race.penalty==3 and race.progress<=51 and race.car.basis.y.y>.9,"mouse recovery")
	var pad=InputEventJoypadButton.new()
	pad.pressed=true
	pad.button_index=JOY_BUTTON_X
	race._input(pad)
	check(race.penalty==6,"pad recovery")
	race.retry()
	race.switch("drive")
	move_to(race,track,260)
	move_to(race,track,1050)
	check(absf(race.progress-1050)<2 and race.missed and race.gate==1 and race.run.splits.is_empty(),"infield skips no gates")
	for s in range(1500,int(track.length)-20,500): move_to(race,track,s)
	for s in [track.length-2.,2.]: move_to(race,track,s)
	check(race.screen=="drive" and race.route.uncounted and race.missed and not race.record,"lap not counted")
	race.handle(KEY_R)
	check(race.gate==1 and race.progress<line and race.progress>line-20,"back to first miss after finish")
	var edge=root.get_node("World").FINE
	race.car.position.x=edge.position.x+Settings.RIM_WARNING*.5
	race.route.previous=race.car.position
	race.tick(.1)
	check(race.route.rim,"turn back")
	race.car.position.x=edge.position.x
	race.tick(.1)
	check(not race.route.rim and edge.has_point(Vector2(race.car.position.x,race.car.position.z)) and race.gate==1,"rim return")

func check_rows(hud):
	for page in hud.LAYOUT:
		for i in hud.rows(page):
			var rect=hud.row_rect(page,i)
			for p in [rect.position+Vector2.ONE,rect.get_center(),rect.end-Vector2.ONE]:
				check(hud.hit(page,p)==i,"%s row %d"%[page,i])
			check(rect.size.y>=48 and rect.end.y<=688 and rect.position.x>=0 and rect.end.x<=1280,"tile and footer "+page)
			check(hud.hit(page,rect.end-Vector2.DOWN)==-1,"right edge "+page)
			check(hud.hit(page,rect.position-Vector2.RIGHT)==-1,"left margin "+page)
			check(hud.hit(page,rect.end-Vector2.RIGHT)==-1,"row gap "+page)

func screen_inputs(race):
	var hud=race.hud
	check(hud.MENU[0].size.y>hud.ROW_H*1.8,"large start")
	for window in [Vector2(1280,720),Vector2(1000,800),Vector2(2560,1080)]:
		hud.scale=Vector2.ONE*minf(window.x/1280.,window.y/720.)
		hud.position=(window-Vector2(1280,720)*hud.scale)*.5
		for i in hud.rows("menu"):
			click_row(race,i,0,0)
			check(race.row==i,"scaled hover")
		race.handle(KEY_ESCAPE)
	var initial=hud.touch
	for weather in [2,1,1,0]:
		touch_row(race,5,(weather+.5)/3.)
		check(race.weather==weather and root.get_node("Weather").mode==root.get_node("Weather").MODES[weather],"direct weather")
	touch_row(race,7,.5)
	check(race.screen=="controls" and not paused,"controls target")
	touch_row(race,0,.5)
	hud.touch=initial
	check(race.screen=="menu" and race.row==0,"touch back")
	race.handle(KEY_H)
	check(race.screen=="menu","horn key free")
	var pad=InputEventJoypadButton.new()
	pad.pressed=true
	pad.button_index=JOY_BUTTON_DPAD_UP
	race._input(pad)
	pad.button_index=JOY_BUTTON_A
	race._input(pad)
	check(race.screen=="maps","pad maps")
	pad.button_index=JOY_BUTTON_B
	race._input(pad)
	pad.button_index=JOY_BUTTON_Y
	race._input(pad)
	check(race.screen=="controls","pad controls")
	pad.button_index=JOY_BUTTON_B
	race._input(pad)
	check(race.screen=="menu","pad back")

func readings(car):
	var gauge=load("res://ui/driving.gd")
	var v=Vector3(10,0,-10)
	check(gauge.slide(Basis.IDENTITY,v,.7,true)==45,"body slip angle")
	check(gauge.slide(Basis.IDENTITY,v,0.,true)==0,"gripping corner")
	check(gauge.slide(Basis.IDENTITY,v,.8,false)==0,"no drift in air")
	check(gauge.slide(Basis.IDENTITY,-v,.8,true)==0,"no reverse drift")
	check(gauge.slide(Basis.IDENTITY,Vector3.ZERO,1.,true)==0,"no parked drift")
	var layer=gauge.new()
	var previous=car.on_ground
	layer.setup({"r":{"screen":"drive","car":car}})
	car.on_ground=true
	layer._telemetry(.01)
	car.on_ground=false
	layer._telemetry(Settings.AIR_MIN+.1)
	car.on_ground=true
	layer._telemetry(.01)
	check(layer.reading.visible and layer.read_key.begins_with("AIR"),"landing time")
	layer._telemetry(Settings.FEAT_HOLD+Settings.FEAT_FADE+.01)
	check(not layer.reading.visible,"landing expires")
	car.on_ground=previous
	layer.free()

func finish_dip(r):
	r.screen="finish"
	r.dip=.5
	r.pending=r.switch.bind("result")

func check_dips(r):
	finish_dip(r)
	r.watch(true)
	r._fade(.04)
	check(r.screen=="replay" and r.show and not r.pending.is_valid(),"finish cannot overwrite replay")
	r.watch(false)
	finish_dip(r)
	r.switch("pause")
	r._fade(.04)
	check(paused and r.screen=="pause" and r.back=="result" and not r.pending.is_valid(),"pause interrupts finish")
	r.handle(KEY_ESCAPE)
	finish_dip(r)
	r.retry()
	r._fade(.04)
	check(r.screen=="count" and not r.pending.is_valid(),"restart interrupts finish")
	r.pending=r.switch.bind("menu")
	r.retry()
	check(r.screen=="count" and r.car.visible and not r.pending.is_valid(),"restart interrupts menu")
	r.pending=r._count
	r.switch("menu")
	r._fade(.04)
	check(r.screen=="menu" and not r.pending.is_valid(),"menu interrupts restart")
	r.retry()
	check(r.screen=="count" and r.car.visible and r.car.can_process(),"restart during menu reveal")
	r.switch("menu")

func check_meter(r):
	# The headless grid is complete. Easing must still wait for the last view.
	r.warm_frames-=1
	for i in 60:
		var before=r.stage_progress
		r._meter(1./30.)
		check(r.stage_progress>=before and r.stage_progress<1.,"meter waits for shaders")
	r.warm_frames+=1
	for i in 60: r._meter(1./30.)
	check(r.stage_progress==1.,"meter finishes")

func check_dolly(r):
	var camera=r.camera
	r.tick(.01)
	check(r.screen=="sweep" and camera.mode==0,"grid camera")
	var start=camera.global_position
	var world=root.get_node("World")
	var cars=r.field.traffic if r.field.plan else [r.car]
	for i in 221:
		camera.dolly(i/220.)
		var eye=camera.global_position
		check(eye.y>=world.height_at(eye.x,eye.z)+.4,"dolly ground clearance")
		for c in cars:
			var p=c.to_local(eye)
			# RallyCar's body box is centred .37 m above its origin.
			var half=Vector3(c.half.x*.925,.64,c.half.y*.97)
			var outside=(p-Vector3.UP*.37).abs()-half
			check(outside.max(Vector3.ZERO).length()>=.4,"dolly car clearance")
	check(start.distance_to(camera.global_position)>2.,"dolly moved")
	var last=camera.global_transform
	var lens=camera.fov
	r.handle(KEY_ENTER)
	check(r.screen=="count","skip dolly")
	camera.orbit_frame=-1
	camera._process(0.)
	check(last.is_equal_approx(camera.global_transform) and is_equal_approx(lens,camera.fov),"dolly ends on chase")

func duel_rules(r,track):
	var f=r.field
	var p=r.car
	p.s=40.
	p.on_ground=true
	p.road_side=0.
	p.linear_velocity=track.dir_at(p.s)*20.
	check(not f._safe(r),"launch protection")
	f.clock=Settings.RIVAL_DUEL_WAIT+1.
	check(f._safe(r),"clear straight")
	p.linear_velocity=Vector3.ZERO
	check(not f._safe(r),"stopped player")
	if root.get_node("World").deosai:
		for at in [1000.,1694.,5100.]:
			p.s=at
			p.linear_velocity=track.dir_at(at)*20.
			check(not f._safe(r),"no attacks in hazards")
	p.s=40.
	p.linear_velocity=track.dir_at(p.s)*20.
	# Each specialist always chooses their preferred move at full aggression.
	for i in [1,3,2]:
		var d=f.drivers[i]
		d.car.s=p.s+[0.,9.,-6.,0.][i]
		d.car.road_side=2.
		d.aggression=1.
		d.can_attack=true
		d._duel(23. if i==2 else 20.)
		check(d.move==[d.RACING,d.BLOCK,d.RAM,d.SWIPE][i],"driver speciality "+d.driver)
		if i==1:
			p.road_side=-1.
			d._duel(20.)
			check(d.cover==0.,"one block per move")
			p.road_side=0.
		d.disengage()
		d._duel(20.)
		check(d.move==d.RACING and d.rest>0.,"no repeated move")
	var fast=f.drivers[1].car
	fast.place(track.pose_at(120.),120.)
	fast.linear_velocity=track.dir_at(120.)*35.
	check(f.free_station(150.,p)<120.,"recover behind approaching traffic")
	r.reset_car()
	check(not f._safe(r) and f.protected_until>f.clock,"recovery protection")
	r.retry()
	r.tick(3.)

func grid_rules(r,track):
	r.parse_race("5,Medium,2")
	r.simulation=true
	r.auto=false
	r.records_path="user://test_race_grid.cfg"
	r.start()
	check_meter(r)
	check_dolly(r)
	readings(r.car)
	var field=r.field
	check(field.drivers.size()==5 and field.traffic.size()==6 and r.rank==6,"six on grid")
	var numbers={17:true}
	for d in field.drivers:
		check(d.progress<0. and d.progress>r.progress,"behind line, in front of player")
		check(not numbers.has(d.number),"unique number")
		check(d.number==[47,68,23,12,42][d.slot],"number matches door")
		numbers[d.number]=true
		check(not d.car.is_in_group("vehicle") and d.car.effects_level==1,"no rival contact shadow")
		for c in field.traffic:
			if d.car!=c: check(c.position.distance_to(d.car.position)>3.,"grid clearance")
	Input.action_press("accelerate")
	r.car.drive(0.,1./60.)
	check(r.car.throttle>0. and not r.car.hand and r.car.clutch==0.,"rev without launching")
	Input.action_press("handbrake")
	r.car.drive(0.,1./60.)
	Input.action_release("handbrake")
	r.car.drive(0.,1./60.)
	Input.action_release("accelerate")
	check(r.car.clutch>0. and not r.car.hand,"manual launch")
	r.car.position+=Vector3.RIGHT*.45
	r.tick(.5)
	check(not r.false_start,"within tolerance")
	r.car.position+=Vector3.RIGHT*.2
	r.tick(.5)
	r.tick(2.)
	check(r.false_start and r.penalty==Settings.START_PENALTY and r.elapsed==r.penalty,"one false start penalty")
	check(r.car.position.distance_to(r.grid_origin)<.01,"no start advantage")
	r.retry()
	r.tick(3.)
	check(r.penalty==0 and not r.false_start and r.rank==6,"clean restart")
	duel_rules(r,track)
	var d=field.drivers[0]
	var stopped=field.drivers[1].car
	stopped.s=fposmod(d.car.s+20.,track.length)
	if root.get_node("World").deosai: d.car.road_side=0.6
	stopped.road_side=d.car.road_side
	var block=field.drivers[2].car
	block.s=d.car.s
	block.road_side=d.car.road_side+Settings.RIVAL_SPACE
	d.decide([d.car,stopped,block],r.progress,r.car.position,15.)
	check(d.passing==stopped and d.desired<stopped.road_side and d.limit<15.,"brake and pass on free side")
	stopped.s=fposmod(d.car.s-Settings.RIVAL_MERGE-1.,track.length)
	d.decide([d.car,stopped],r.progress,r.car.position,15.)
	check(not d.passing and absf(d.desired)<Settings.RIVAL_SPACE,"merge after passing")
	d.stalled=Settings.RECOVER_WAIT
	d.car.wading=true
	field.step(r,.02)
	check(d.penalty==Settings.RECOVER_PENALTY and not d.car.wading,"stalled rival returns with penalty")
	r.retry()
	r.tick(3.)
	d.gate=2
	d.progress=530.
	check(field.ahead(0,1,820.)==1,"gates outrank distance")
	# Estimated time only matters in the last sector. The player and
	# rival have identical pace here apart from a one metre lead.
	r.lap=2
	r.route.gate=track.checkpoints.size()
	r.progress=track.length-10.
	r.elapsed=400.
	field.clock=400.
	d.completed=1
	d.gate=r.gate
	d.progress=r.progress+1.
	check(field.position(r)==2,"final sector lead")
	d.penalty=3
	check(field.position(r)==1 and field.results(r)[0].player,"penalty changes HUD and result together")
	r.retry()
	r.tick(3.)
	d.gate=2
	d.progress=530.
	check(field.ahead(0,2,525.)==1 and field.ahead(0,2,535.)==0,"same gate distance")
	check(field.ahead(1,1,1.)==0,"lap outranks gates")
	d.completed=1
	check(field.ahead(0,track.checkpoints.size(),track.length-1.)==1 and not d.done(),"leader laps player")
	check(field.ahead(1,2,531.)==0 and field.ahead(1,2,529.)==1,"player catches leader on same lap")
	d.completed=0
	check(field.ahead(1,2,529.)==0 and not d.done(),"passing a backmarker leaves rank unchanged")
	var at=field.free_station(field.drivers[1].progress,d.car,r.car.position)
	check(track.pos_at(at).distance_to(r.car.position)>=Settings.RIVAL_HIDDEN,"safe return out of view")
	for c in field.traffic:
		if c!=d.car: check(track.pos_at(at).distance_to(c.position)>=Settings.RIVAL_CLEAR,"safe return clear")
	# Sweep through two laps while the real cars stay stationary between calls.
	finish_lap(r,track)
	check(r.lap==2 and r.gate==1 and r.screen=="drive" and r.best_lap>0.,"second lap")
	check(r.rank==1 and r.progress<4. and r.run.splits.size()==track.checkpoints.size(),"lap reset and live order")
	d.completed=2
	d.total=1.
	d.best=.5
	d.car.hold=true
	d.phase=d.INTERVAL-1
	d.car.position=track.pos_at(100.)
	field.step(r,1./60.)
	check(d.retired and not d.car.visible and field.ahead(1,1,3.)==1,"retired finisher stays ahead")
	field.drivers[1].car.damage.strike(130.,Vector3.LEFT,Vector3.RIGHT)
	finish_lap(r,track)
	check(r.screen=="result" and r.rank==2 and r.standings.size()==6,"race result")
	check_rows(r.hud)
	check(r.standings[1].player and r.standings[2].estimate and is_inf(r.standings[-1].total),"finish, estimate and wreck")
	check(r.record and r.run.splits.size()==2*track.checkpoints.size() and not r.ghost.visible,"race splits")
	var cfg=ConfigFile.new()
	check(cfg.load(r.records_path)==OK,"saved records")
	var saved=cfg.get_value("records",r.path.get_file(),Vector2.ZERO)
	check(is_equal_approx(saved.x,r.elapsed) and is_equal_approx(saved.y,r.best_lap),"saved lap and race")
	r.difficulty=2
	check(r.path!=r.save_path(),"separate difficulty")
	r.difficulty=1
	r.laps=1
	check(r.path!=r.save_path(),"separate lap count")
	r.laps=2
	r.rivals=0
	check(r.path!=r.save_path(),"separate time trial")
	r.rivals=5
	r.elapsed+=2.
	r.best_lap-=.2
	r.save_result()
	check(not r.record and r.records.get_value("records",r.path.get_file()).y<saved.y,"lap improves independently")
	# A missed gate spoils its own lap and the race, not the next lap.
	r.retry()
	r.tick(3.)
	r.route.eligible=false
	r.route.clean=false
	finish_lap(r,track)
	check(r.lap==2 and r.best_lap==0. and r.route.clean and not r.route.eligible,"missed lap does not count")
	finish_lap(r,track)
	check(r.screen=="result" and r.best_lap>0. and not r.record,"clean lap after a missed one")
	r.retry()
	r.tick(3.)
	r.back="drive"
	r.switch("pause")
	var cost: int=r.penalty
	r.handle(KEY_R)
	check(r.screen=="drive" and r.penalty==cost+Settings.RECOVER_PENALTY,"recover from pause")
	r.switch("pause")
	r.handle(KEY_BACKSPACE)
	check(r.screen=="count" and r.penalty==0,"restart from pause")
	r.retry()
	check(not d.retired and not d.done() and d.car.visible and d.car.can_process(),"finisher rejoins next grid")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(r.records_path))

func _run():
	await process_frame
	var track=root.get_node("Track")
	var race=load("res://race/race.tscn").instantiate()
	race.testing=true
	race.parse_race("0,Medium,1")
	root.add_child(race)
	check_rows(race.hud)
	screen_inputs(race)
	race.hud.scale=Vector2(.8,.8)
	race.hud.position=Vector2(55,90)
	mouse(race,420,279,MOUSE_BUTTON_WHEEL_DOWN)
	check(race.index==0 and race.rivals==0 and race.row==0,"wheel in row gap")
	click_row(race,1,1,0)
	check(race.row==1,"vehicle hover")
	if race.preview:
		var nodes=race.preview.find_children("*","",true,false).size()
		var model=race.preview.models[0]
		for i in 30:
			click_row(race,1,1,MOUSE_BUTTON_LEFT)
			check(race.index==(i+1)%race.vehicles.size() and race.preview.models[race.index].visible,"vehicle click")
		check(nodes==race.preview.find_children("*","",true,false).size() and model==race.preview.models[0],"preview leak")
		click_row(race,1,-1,MOUSE_BUTTON_LEFT)
		click_row(race,1,1,MOUSE_BUTTON_WHEEL_UP)
		check(race.index==0,"previous car")
	click_row(race,2,1,MOUSE_BUTTON_WHEEL_DOWN)
	click_row(race,3,1,MOUSE_BUTTON_LEFT)
	click_row(race,4,1,MOUSE_BUTTON_LEFT)
	check(race.rivals==1 and race.difficulty==2 and race.laps==2,"grid menu")
	click_row(race,2,1,MOUSE_BUTTON_WHEEL_UP)
	click_row(race,3,-1,MOUSE_BUTTON_LEFT)
	click_row(race,4,-1,MOUSE_BUTTON_LEFT)
	check(race.rivals==0 and race.difficulty==1 and race.laps==1,"trial menu")
	click_row(race,5,1,MOUSE_BUTTON_WHEEL_DOWN)
	check(race.weather==1 and root.get_node("Weather").mode=="rain","weather wheel")
	click_row(race,5,1,MOUSE_BUTTON_WHEEL_UP)
	click_row(race,6,1,MOUSE_BUTTON_LEFT)
	check(race.screen=="settings","settings click")
	var quality=race.prefs[0]
	click_row(race,0,1,MOUSE_BUTTON_LEFT)
	check(race.prefs[0]==(quality+1)%3,"quality click")
	click_row(race,8,1,MOUSE_BUTTON_LEFT)
	check(race.screen=="menu","settings back")
	for key in [KEY_UP,KEY_UP,KEY_UP,KEY_ENTER,KEY_RIGHT]: race.handle(key)
	check(race.screen=="settings","settings")
	race.handle(KEY_ESCAPE)
	race.handle(KEY_ENTER)
	check(race.screen=="loading","loading")
	check_meter(race)
	race.tick(.01)
	check(race.screen=="sweep","camera sweep")
	race.tick(Settings.DOLLY_TIME+.01)
	check(race.screen=="count" and not race.car.controls_enabled,"count")
	race.handle(KEY_ESCAPE)
	check(paused,"pause")
	mouse(race,118,538,MOUSE_BUTTON_LEFT)
	check(paused and race.screen=="controls","controls keep pause")
	race.handle(KEY_K)
	check(paused and race.screen=="pause" and race.back=="count","pause destination survives help")
	click_row(race,0,1,MOUSE_BUTTON_LEFT)
	check(not paused and race.screen=="count","pause click")
	race.handle(KEY_ESCAPE)
	race.handle(KEY_DOWN)
	race.handle(KEY_DOWN)
	race.handle(KEY_ENTER)
	check(paused and race.screen=="settings","paused settings")
	race.handle(KEY_ESCAPE)
	race.handle(KEY_ESCAPE)
	for i in 179: race.tick(1.0/60)
	check(not race.car.controls_enabled,"early release")
	race.tick(1.0/60)
	check(race.screen=="drive" and race.car.controls_enabled,"release")
	race.handle(KEY_K)
	check(paused and race.screen=="controls","help pauses driving")
	race.handle(KEY_ESCAPE)
	check(not paused and race.screen=="drive","help resumes driving")
	race.advance(track.length-1,0,.02)
	check(not race.wrong,"one tick")
	race.advance(0,0,.1)
	for i in 49: race.advance(track.length-1-i,0,.02)
	check(not race.wrong,"wrong way before 1s")
	race.advance(track.length-50,0,.02)
	check(race.wrong,"wrong way")
	race.advance(track.length-49,0,.02)
	check(not race.wrong,"wrong way cleared")
	race.retry()
	race.switch("drive")
	race.path="user://test_event.sar"
	rules(race,track)
	if root.get_node("World").deosai: shortcut(race,track)
	race.retry()
	race.switch("drive")
	var v=31.7
	race.run.record(0,0,race.car.ghost_state())
	for i in range(1,ceili(track.length*60/v)+3):
		var s=i*v/60.0
		race.car.transform=track.pose_at(s)
		race.advance(fposmod(s,track.length),0,1.0/60)
		if race.screen=="result": break
	check(race.screen=="result" and race.record,"result")
	check(absf(race.elapsed-track.length/v)<.005,"finish")
	for i in race.run.splits.size(): check(absf(race.run.splits[i]-(track.checkpoints[i+1] if i+1<track.checkpoints.size() else track.length)/v)<.005,"split")
	var g=race.Replay.new()
	check(g.restore(race.path,track.checkpoints.size()),"load")
	if g.best:
		check(g.frames.size()/g.STRIDE==floori(g.best*15)+1,"sampling rate")
		check(absf(g.time_at(4000)-4000/v)<.005,"live delta")
		check(absf(g.time_at(421)-421/v)<.005,"delta after rewind")
		for i in range(1,157):
			var t=i+.031
			var a=g.sample(t)
			check(Vector3(a[0],a[1],a[2]).distance_to(track.pose_at(t*v).origin)<.3,"ghost")
	var f=FileAccess.open(race.path,FileAccess.READ_WRITE)
	f.seek(8)
	f.store_32(1234)
	f.close()
	check(not race.Replay.new().restore(race.path,track.checkpoints.size()),"bad checksum")
	f=FileAccess.open(race.path,FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	check(not race.Replay.new().restore(race.path,track.checkpoints.size()),"corrupt")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(race.path))
	race.difficulty=0
	check_rows(race.hud)
	race.difficulty=1
	var count=race.get_child_count()
	click_row(race,1,1,MOUSE_BUTTON_LEFT)
	check(race.screen=="replay" and race.show!=null and not race.car.visible,"replay opens")
	if race.show:
		var cam_button=race.hud.replay_rect(0).get_center()
		var choice=race.show.choice
		mouse(race,cam_button.x,cam_button.y,MOUSE_BUTTON_LEFT)
		check(race.show.choice!=choice,"replay camera click")
		race.show.choice=choice
		var seen={}
		for i in 900:
			race.show._process(1.0/30)
			seen[race.show.shot]=true
			var p=race.show.eye.global_position
			check(p.is_finite() and p.y>root.get_node("World").height_at(p.x,p.z)-.05,"replay camera under the ground")
			check(race.show.eye.global_position.distance_to(race.show.car.global_position)<100,"replay camera lost the car")
		check(seen.size()>=4,"replay cuts")
		check(race.show.car.global_position.distance_to(track.pose_at(race.show.clock*v).origin)<.6,"replay position")
		for i in 8:
			race.handle(KEY_C)
			race.show._process(1.0/30)
		race.handle(KEY_RIGHT)
		race.handle(KEY_LEFT)
		race.show.clock=race.show.length
		race.tick(1.0/60)
	check(race.screen=="result" and race.show==null and race.car.visible,"replay ends")
	var finished_run=race.run
	click_row(race,0,1,MOUSE_BUTTON_LEFT)
	check(race.screen=="count","result click")
	for i in 20: race.handle(KEY_BACKSPACE)
	check(count==race.get_child_count() and race.screen=="count","retry")
	race.run=finished_run
	check_dips(race)
	race.start()
	race.retry()
	race.handle(KEY_ESCAPE)
	race.handle(KEY_UP)
	race.handle(KEY_ENTER)
	check(race.screen=="menu" and not paused,"menu return")
	race.auto=true
	race.start()
	race.retry()
	race.switch("drive")
	race.path="user://test_event.sar"
	finish_lap(race,track)
	check(race.screen=="result" and not race.record and not FileAccess.file_exists(race.path),"autoplay record")
	grid_rules(race,track)
	print("Race failures ",fails)
	quit(int(fails>0))
