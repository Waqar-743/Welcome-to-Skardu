extends Node2D
## Retained instruments. Only the clock, speed and rev bar normally change
## each frame. The road line and panel geometry live on the parent canvas.
const ORIGIN=Vector2(640,152)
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
	for layer in [clock,speed,gear,revs,timing,splits,health,dots,lights]: add_child(layer)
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

func update_values(dt,size_px):
	var state=[size_px,r.rivals,r.prefs[3]]
	if layout!=state:
		layout=state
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
	var rpm=roundi(288.*clampf(r.car.rpm/r.car.redline,0.,1.))
	if rev_key!=rpm:
		rev_key=rpm
		revs.queue_redraw()
	wait-=dt
	if wait<=0.:
		wait=maxf(0.,wait+1./maxf(1.,Settings.HUD_RATE))
		_sample()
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

func _panel(rect):
	draw_rect(rect,hud.INK)
	draw_rect(Rect2(rect.position,Vector2(rect.size.x,4)),hud.SUN)

func _icon(key,x,y):
	if hud.textures.has(key): draw_texture_rect(hud.textures[key],Rect2(x,y,32,32),false)
	elif key=="health": _text(self,x,y+24,"HP")

func _draw():
	if not visible: return
	draw_texture_rect(hud.shade,Rect2(-hud.position/hud.scale,get_viewport_rect().size/hud.scale),false)
	_panel(Rect2(32,32,368,144))
	_panel(Rect2(32,504,192,192))
	_panel(Rect2(928,552,320,144))
	draw_polyline(hud.route,hud.MUTED,3,true)
	draw_rect(Rect2(984,582,184,8),hud.TRACK)
	draw_rect(Rect2(944,674,288,8),hud.TRACK)
	_icon("stopwatch",48,52)
	_icon("position" if r.rivals else "ghost",256,52)
	_icon("checkpoint",48,96)
	_icon("laps",208,96)
	_icon("health",944,568)
	_icon("speedometer",944,616)
	_icon("gearbox",1144,616)
	_text(self,1088,648,r.OPTIONS[3][r.prefs[3]])
	if not r.rivals: _text(self,296,76,"Time trial")

func _text(layer,x,y,s,pt=20,colour=null):
	layer.draw_string(hud.bold if pt>=34 else hud.font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,hud.PAPER if colour==null else colour)

func _clock():
	_text(clock,88,82,hud.stamp(clock_key*.01),36)

func _speed():
	_text(speed,984,650,"%03d"%speed_key,52)

func _gear():
	var g=r.car.gear
	_text(gear,1184,648,("M" if r.car.manual else "A")+str(g) if g>0 else ("R" if g<0 else "N"),34,hud.SUN)

func _revs():
	if rev_key>0: revs.draw_rect(Rect2(944,674,rev_key,8),hud.SUN)

func _health():
	var colour=hud.AHEAD if health_key>Settings.CRASH_WARNING else hud.SUN
	health.draw_rect(Rect2(984,582,184*health_key*.01,8),colour)
	health.draw_string(hud.font,Vector2(1176,592),str(health_key),HORIZONTAL_ALIGNMENT_RIGHT,56,20,hud.PAPER)

func _timing():
	if timing_key.is_empty(): return
	if r.rivals:
		_text(timing,296,86,str(r.rank),48,hud.SUN)
		_text(timing,336,82,"/ %d"%(r.rivals+1))
	_text(timing,88,120,"CP %02d / %02d"%[r.gate-1,Track.checkpoints.size()-1])
	_text(timing,248,120,"Lap %d / %d"%[r.lap,r.laps])
	_text(timing,48,160,"Best "+(hud.stamp(timing_key[5]) if timing_key[5] else "—"))

func _splits():
	if split_key.is_empty(): return
	if split_key[2]: _text(splits,208,160,hud.stamp(split_key[3]*.01))
	if split_key[0]:
		var diff=split_key[1]*.01
		splits.draw_string(hud.font,Vector2(264,160),hud.gap(diff),HORIZONTAL_ALIGNMENT_RIGHT,120,20,hud.gap_color(diff) if diff else hud.PAPER)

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
		dots.draw_rect(Rect2(32,456,192,48),hud.INK)
		if hud.textures.has("podium"): dots.draw_texture_rect(hud.textures.podium,Rect2(40,464,32,32),false)
		_text(dots,80,488,"Finished %d / %d"%[dot_key[-1],r.rivals+1])
	dots.draw_circle(dot_key[0],6,hud.SUN)

func _lights():
	if digit=="": return
	var go=digit=="GO"
	var plate=hud.plate
	lights.draw_texture_rect(plate,Rect2(-112,-88,224,176) if go else Rect2(-88,-88,176,176),false)
	lights.draw_string(hud.bold,Vector2(-112,36),digit,HORIZONTAL_ALIGNMENT_CENTER,224,100,hud.AHEAD if go else hud.SUN)
