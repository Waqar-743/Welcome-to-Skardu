extends Node2D
## Retained instruments. Only the clock, speed and rev bar normally change
## each frame. The map, units and corner fades share one static draw list.
const ORIGIN=Vector2(640,152)
const ICONS=[["stopwatch",Rect2(16,38,28,28)],["checkpoint",Rect2(18,79,24,24)],["laps",Rect2(180,79,24,24)],
	["record",Rect2(18,111,24,24)],["health",Rect2(1012,583,24,24)],["speedometer",Rect2(972,636,30,30)],["gearbox",Rect2(1232,638,28,28)]]
var hud
var r
var clock=Node2D.new()
var speed=Node2D.new()
var gear=Node2D.new()
var revs=Node2D.new()
var timing=Node2D.new()
var splits=Node2D.new()
var health=Node2D.new()
var dots=Node2D.new()
var lights=Node2D.new()
var reading=Node2D.new()
var read_key=""
var hold=0.
var flight=0.
var grounded=false
var drift_time=0.
var points_total=0.
var offset=Vector2.ZERO
var clock_key=-1
var speed_key=-1
var gear_key=-1
var rev_key=-1
var health_key=-1
var timing_key=[]
var split_key=[]
var dot_key=[]
var digit=""
var age=0.
var wait=0.
var layout=[]

func setup(owner_hud):
	hud=owner_hud
	r=hud.r
	z_index=-1
	hide()
	for layer in [clock,speed,gear,revs,timing,splits,health,dots,lights,reading]: add_child(layer)
	clock.draw.connect(_clock)
	speed.draw.connect(_speed)
	gear.draw.connect(_gear)
	revs.draw.connect(_revs)
	timing.draw.connect(_timing)
	splits.draw.connect(_splits)
	health.draw.connect(_health)
	dots.draw.connect(_dots)
	lights.draw.connect(_lights)
	lights.position=ORIGIN
	reading.draw.connect(_reading)
	reading.hide()

func update_values(dt,size_px):
	var state=[size_px,r.rivals,r.prefs[3]]
	if layout!=state:
		layout=state
		offset=hud.position/hud.scale
		for layer in [clock,timing,splits]: layer.position=-offset
		for layer in [gear,speed,revs,health]: layer.position=offset
		dots.position=Vector2(-offset.x,offset.y)
		queue_redraw()
	if not visible:
		show()
		wait=0.
		lights.hide()
		digit=""
	var ticks=roundi(r.elapsed*100.)
	if clock_key!=ticks:
		clock_key=ticks
		clock.queue_redraw()
	var kmh=roundi(r.car.speed_kmh()*(.62137 if r.prefs[3] else 1.))
	if speed_key!=kmh:
		speed_key=kmh
		speed.queue_redraw()
	var g=r.car.gear+int(r.car.manual)*16
	if gear_key!=g:
		gear_key=g
		gear.queue_redraw()
	var rpm=roundi(236.*clampf(r.car.rpm/r.car.redline,0.,1.))
	if rev_key!=rpm:
		rev_key=rpm
		revs.queue_redraw()
	_telemetry(dt)
	drift_time+=dt
	wait-=dt
	if wait<=0.:
		wait=maxf(0.,wait+1./maxf(1.,Settings.HUD_RATE))
		_sample()
		if r.screen=="drive" and r.car is RallyCar:
			var degrees=slide(r.car.global_basis,r.car.linear_velocity,r.car.slip,r.car.on_ground) if r.car.drift_side!=0. else 0
			if degrees>0 and not (hold>Settings.FEAT_FADE and read_key.begins_with("AIR")):
				points_total+=degrees*drift_time*Settings.SLIDE_POINTS
				_report("DRIFT   %d°    %d pts"%[degrees,roundi(points_total)])
			else: points_total=0.
		drift_time=0.
	var value=""
	if r.screen=="count": value=str(ceili(r.countdown))
	elif r.screen=="drive" and r.field.clock<Settings.GO_TIME: value="GO"
	if value!=digit:
		digit=value
		age=0.
		lights.visible=digit!=""
		lights.queue_redraw()
	if digit!="" and age<Settings.LIGHT_RISE:
		age+=dt
		lights.scale=Vector2.ONE*lerpf(.84,1.,smoothstep(0.,Settings.LIGHT_RISE,age))

# Measure the angle between the nose and the path in the car's own plane.
# Spinning the wheels in place or reversing should never produce a drift.
static func slide(body: Basis,velocity: Vector3,slip: float,on_ground: bool) -> int:
	if not on_ground or slip<Settings.SLIDE_MIN: return 0
	var forward=-body.z.dot(velocity)
	if forward*3.6<Settings.SLIDE_SPEED: return 0
	var angle=rad_to_deg(atan2(absf(body.x.dot(velocity)),forward))
	return roundi(angle) if angle>=Settings.SLIDE_ANGLE else 0

func _telemetry(dt):
	if r.screen!="drive" or not r.car is RallyCar:
		flight=0.
		grounded=false
		points_total=0.
		hold=0.
		reading.hide()
		return
	if hold>0.:
		hold=maxf(0.,hold-dt)
		if hold<=0.: reading.hide()
		elif hold<Settings.FEAT_FADE: reading.modulate.a=smoothstep(0.,Settings.FEAT_FADE,hold)
	if r.car.on_ground:
		if flight>=Settings.AIR_MIN: _report("AIR    %.2f s"%flight)
		grounded=true
		flight=0.
	elif grounded: flight+=dt

func _report(value):
	if read_key!=value:
		read_key=value
		reading.queue_redraw()
	reading.show()
	reading.modulate.a=1.
	hold=Settings.FEAT_HOLD+Settings.FEAT_FADE

func _reading():
	reading.draw_texture_rect(hud.plate,Rect2(454,48,372,72),false)
	reading.draw_string(hud.bold,Vector2(480,93),read_key,HORIZONTAL_ALIGNMENT_CENTER,320,24,hud.SUN)

func _sample():
	var hp=ceili(r.damage.health)
	if hp!=health_key:
		health_key=hp
		health.queue_redraw()
	var best=r.best_lap if r.best_lap else r.menu_lap
	var key=[r.rank,r.rivals,r.gate,r.lap,r.laps,best]
	if key!=timing_key:
		timing_key=key
		timing.queue_redraw()
	var times=[bool(r.pb.best),roundi(r.diff*100.) if r.pb.best else 0,r.laps>1,
		roundi((r.elapsed-r.lap_start)*100.) if r.laps>1 else 0]
	if times!=split_key:
		split_key=times
		splits.queue_redraw()
	var points=[hud.dot_at(r.car.position).round(),r.ghost.visible]
	if r.ghost.visible: points.append(hud.dot_at(r.ghost.position).round())
	var finished=0
	for d in r.field.drivers:
		if d.total>0.: finished+=1
		else: points.append([hud.dot_at(d.car.position).round(),d.car.damage.broken])
	points.append(finished)
	if points!=dot_key:
		dot_key=points
		dots.queue_redraw()

func _draw():
	if not visible: return
	draw_set_transform(-offset)
	draw_texture_rect(hud.corner,Rect2(0,0,460,194),false)
	for entry in ICONS:
		if hud.textures.has(entry[0]) and entry[1].position.x<900: draw_texture_rect(hud.textures[entry[0]],entry[1],false)
	if not r.rivals: _text(self,230,61,"Time trial")
	draw_set_transform(Vector2(-offset.x,720+offset.y),0.,Vector2(1,-1))
	draw_texture_rect(hud.corner,Rect2(0,0,260,252),false)
	draw_set_transform(Vector2(-offset.x,offset.y))
	draw_polyline(hud.route,hud.PAPER,2.5,true)
	draw_set_transform(Vector2(1280,720)+offset,0.,Vector2(-1,-1))
	draw_texture_rect(hud.corner,Rect2(0,0,388,190),false)
	draw_set_transform(offset)
	draw_rect(Rect2(1048,593,154,5),hud.TRACK)
	draw_rect(Rect2(1012,680,236,6),hud.TRACK)
	for entry in ICONS:
		if hud.textures.has(entry[0]) and entry[1].position.x>900: draw_texture_rect(hud.textures[entry[0]],entry[1],false)
	_text(self,1124,664,r.OPTIONS[3][r.prefs[3]],18)

func _text(layer,x,y,s,pt=20,colour=null):
	layer.draw_string(hud.bold if pt>=34 else hud.font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,hud.PAPER if colour==null else colour)

func _clock():
	_text(clock,48,64,hud.stamp(clock_key*.01),36)

func _speed():
	_text(speed,1010,664,"%03d"%speed_key,56)

func _gear():
	var g=r.car.gear
	_text(gear,1193,664,("M" if r.car.manual else "A")+str(g) if g>0 else ("R" if g<0 else "N"),32,hud.SUN)

func _revs():
	if rev_key>0: revs.draw_rect(Rect2(1012,680,rev_key,6),hud.SUN)

func _health():
	var colour=hud.AHEAD if health_key>Settings.CRASH_WARNING else hud.SUN
	health.draw_rect(Rect2(1048,593,154*health_key*.01,5),colour)
	health.draw_string(hud.font,Vector2(1192,602),str(health_key),HORIZONTAL_ALIGNMENT_RIGHT,56,20,hud.PAPER)

func _timing():
	if timing_key.is_empty(): return
	if r.rivals:
		_text(timing,236,66,str(r.rank),46,hud.SUN)
		_text(timing,272,63,"/ %d"%(r.rivals+1))
	_text(timing,48,97,"CP %02d / %02d"%[r.gate-1,Track.checkpoints.size()-1])
	_text(timing,210,97,"Lap %d / %d"%[r.lap,r.laps])
	_text(timing,48,128,"Best "+(hud.stamp(timing_key[5]) if timing_key[5] else "—"),17)

func _splits():
	if split_key.is_empty(): return
	if split_key[2]: _text(splits,210,128,hud.stamp(split_key[3]*.01),17)
	if split_key[0]:
		var diff=split_key[1]*.01
		splits.draw_string(hud.font,Vector2(209,128),hud.gap(diff),HORIZONTAL_ALIGNMENT_RIGHT,120,17,hud.gap_color(diff) if diff else hud.PAPER)

func _dots():
	if dot_key.is_empty(): return
	var start=2
	if dot_key[1]:
		dots.draw_circle(dot_key[2],5,hud.PAPER)
		start=3
	for i in range(start,dot_key.size()-1):
		var rival=dot_key[i]
		dots.draw_circle(rival[0],4,hud.MUTED if rival[1] else hud.PAPER)
	if dot_key[-1]:
		dots.draw_circle(hud.dot_at(Track.points[0]),5,hud.FINISHED)
		dots.draw_rect(Rect2(26,461,190,43),hud.INK)
		if hud.textures.has("podium"): dots.draw_texture_rect(hud.textures.podium,Rect2(33,468,28,28),false)
		_text(dots,68,489,"Finished %d / %d"%[dot_key[-1],r.rivals+1])
	dots.draw_circle(dot_key[0],9,hud.DARK)
	dots.draw_circle(dot_key[0],6,hud.SUN)

func _lights():
	if digit=="": return
	var go=digit=="GO"
	var plate=hud.plate
	lights.draw_texture_rect(plate,Rect2(-164,-112,328,224),false)
	var colour=hud.AHEAD if go else hud.SUN
	lights.draw_string(hud.bold,Vector2(-120,36),digit,HORIZONTAL_ALIGNMENT_CENTER,240,108,colour)
	for i in 3:
		lights.draw_rect(Rect2(-53+i*38,56,30,5),colour if go or i>=int(digit)-1 else hud.TRACK)
