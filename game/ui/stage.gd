extends Control
const INK=Color("092331f5")
const DARK=Color("092331")
const ROW=Color("193c4a")
const TRACK=Color("385562")
const GRID=8
const SMALL=16
const BODY=20
const TITLE=32
const PANEL=Rect2(48,32,464,656)
const LEFT=72
const WIDTH=416
const ROW_H=40
const CARS=["jeep","suv","pickup","car"]
const SETTING_ICONS=["quality","resolution","volume","speedometer","camera_shake","ghost","fps","voice"]
const MENU_KEYS=[
	["keyboard","WASD","Drive",72,568],["handbrake","SPACE","Handbrake",208,568],["camera","C","View",392,568],
	["gearbox","M","Gearbox",72,596],["gearbox","Q/E","Shift",208,596],["horn","H","Horn",392,596],
	["recover","R","Recover",72,624],["look_back","X","Rear view",208,624],["back","ESC","Pause",368,624],
	["keyboard","ARROWS","Move",72,652],["keyboard","ENTER","Select",232,652]]

const PAPER=Color("fff2d9")
const SUN=Color("ff9b49")
const MUTED=Color("aac2c4")
const AHEAD=Color("84efbf")
const FINISHED=Color("74bef4")
const BEHIND=Color("ffac87")
const VIEWS=["Chase","Far chase","Cockpit","Bonnet","Onboard"]
const VIEW_ICONS=["view_chase","view_far","view_cockpit","view_bonnet","view_onboard"]
const SHOT_ICONS={5:"view_chase",6:"view_drone",7:"view_onboard"}
# First row, vertical pitch and row count. Drawing and pointer input share these.
const LAYOUT={"menu":[208,48,7],"settings":[176,48,9],"pause":[256,48,4],"result":[504,48,3],"wreck":[304,48,3]}
var focus_weights=[0.,0.,0.,0.,0.,0.,0.,0.,0.]
var last_page=""
var menu_state=[]
var pressed=-1
var press_left=0.
var hover=-1
var road=PackedVector2Array()
var touch=false
var r
var font
var urdu
var textures={}
var route=PackedVector2Array()
var shade=GradientTexture2D.new()
var bounds: Rect2
var factor: float
var last_mode=-1
var last_shot=-1
var hint_left=0.0
var help_left=0.0

func _ready():
	touch=DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	if r.testing:
		set_process(false)
		hide()
		return
	# Sample both the broadcast director and the driver's camera after their updates.
	process_priority=60
	# Dark corners, like a lens. Drawn once over the picture and under the instruments.
	shade.fill=GradientTexture2D.FILL_RADIAL
	shade.fill_from=Vector2(.5,.5)
	shade.fill_to=Vector2(1.04,1.04)
	shade.width=128
	shade.height=128
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([.52,.78,1.])
	shade.gradient.colors=PackedColorArray([Color(0,0,0,0),Color(0,0,0,.10),Color(0,0,0,.36)])
	font=load("res://fonts/Plex.ttf")
	urdu=load("res://fonts/Naskh.ttf")
	if ResourceLoader.exists("res://web/icon.png"): textures["logo"]=load("res://web/icon.png")
	for key in ("jeep suv pickup car start rivals difficulty_easy difficulty_medium difficulty_hard laps weather_clear weather_rain weather_snow settings "+
			"quality resolution volume speedometer camera_shake ghost fps voice back resume retry home replay gold silver bronze podium wreck repair "+
			"stopwatch checkpoint missed position health recover wrong_way river edge false_start penalty lap_invalid record keyboard gearbox horn handbrake "+
			"camera look_back view_chase view_far view_cockpit view_bonnet view_onboard view_drone rain_lamps").split(" "):
		var path="res://ui/icon_"+key+".webp"
		if ResourceLoader.exists(path): textures[key]=load(path)
	bounds=Rect2(Vector2(Track.points[0].x,Track.points[0].z),Vector2.ZERO)
	for p in Track.points: bounds=bounds.expand(Vector2(p.x,p.z))
	factor=154.0/maxf(bounds.size.x,bounds.size.y)
	for i in range(0,Track.points.size(),6): route.append(dot_at(Track.points[i]))
	route.append(route[0])
	for p in route: road.append((p-Vector2(128,600))*3.6+Vector2(888,360))

func dot_at(p):
	return Vector2(128,600)+(Vector2(p.x,p.z)-bounds.get_center())*factor

func _process(dt):
	var size_px=get_viewport_rect().size
	scale=Vector2.ONE*minf(size_px.x/1280,size_px.y/720)
	position=(size_px-Vector2(1280,720)*scale)*.5
	if r.screen in LAYOUT:
		if r.screen!=last_page:
			hover=-1
			press_left=0.
			focus_weights.fill(0.)
			focus_weights[r.row]=1.
		press_left=maxf(0.,press_left-dt)
		for i in rows(r.screen):
			focus_weights[i]=move_toward(focus_weights[i],1. if r.row==i else 0.,dt/maxf(.001,Settings.ROW_EASE))
	last_page=r.screen
	hint_left=maxf(0.,hint_left-dt)
	if r.screen=="replay":
		# Seeking changes the recording clock but should not restart the key guide.
		help_left=6. if last_shot<0 else maxf(0.,help_left-dt)
		if last_shot!=r.show.shot: hint_left=2.
		last_shot=r.show.shot
	else:
		last_shot=-1
		if r.screen in ["drive","count"]:
			var mode=r.camera.mode if "mode" in r.camera else 0
			if last_mode>=0 and last_mode!=mode: hint_left=1.5
			last_mode=mode
		else:
			last_mode=-1
			hint_left=0.
	# The 3D scene drifts continuously. Keep the canvas draw list until a
	# value, pointer state, size or transition actually changes.
	if r.screen=="menu" and not r.prefs[6] and not r.opening and r.dip==0. and press_left==0. and focus_weights[r.row]==1.:
		var state=[r.index,r.rivals,r.difficulty,r.laps,r.weather,r.row,hover,size_px,r.menu_best,r.menu_lap]
		if state==menu_state: return
		menu_state=state
	else: menu_state.clear()
	queue_redraw()

func box(x,y,w,h,c=INK):
	draw_rect(Rect2(x,y,w,h),c)

func pic(name,x,y,w,h):
	if textures.has(name): draw_texture_rect(textures[name],Rect2(x,y,w,h),false)

func panel(rect=PANEL):
	draw_rect(rect,INK)
	box(rect.position.x,rect.position.y,rect.size.x,4,SUN)

func masthead():
	pic("logo",72,56,64,64)
	label(152,88,"SARFARANGA RALLY",TITLE)
	draw_string(urdu,Vector2(152,120),"سرفرنگا ریلی",HORIZONTAL_ALIGNMENT_LEFT,-1,BODY,SUN)
	box(72,144,WIDTH,1,TRACK)

func label(x,y,s,pt=BODY,c=PAPER):
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,pt,c)

func right(x,y,s,pt=BODY,c=PAPER):
	draw_string(font,Vector2(x-184,y),str(s),HORIZONTAL_ALIGNMENT_RIGHT,184,pt,c)

func gauge(x,y,w,f,c=SUN):
	box(x,y,w,6,TRACK)
	box(x,y,w*clampf(f,0.,1.),6,c)

func cap(icon,key,caption,x,y):
	var w=font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,SMALL).x+12
	pic(icon,x,y,24,24)
	box(x+24,y,w,24,TRACK)
	label(x+30,y+18,key,SMALL)
	label(x+w+32,y+18,caption,SMALL,MUTED)

func stamp(t):
	var h=roundi(t*100)
	return "%02d:%02d.%02d"%[h/6000,h/100%60,h%100]

func rows(page):
	if page=="wreck" and r.difficulty!=0: return 2
	if page=="result" and not r.can_replay(): return 2
	return LAYOUT[page][2]

func show_recover():
	return touch or r.missed or r.route.stuck or r.route.river or r.route.rim

func recover_rect():
	var h=maxf(96.,Settings.RECOVER_BUTTON/scale.y)
	return Rect2(984,544-h,264,h)

func row_rect(page,i):
	var layout=LAYOUT[page]
	return Rect2(LEFT,layout[0]+layout[1]*i,WIDTH,ROW_H)

func hit(page,p):
	for i in rows(page):
		if row_rect(page,i).has_point(p): return i
	return -1

func previous(p):
	return p.x>=296 and p.x<352

func press(i):
	pressed=i
	press_left=Settings.ROW_EASE

func item(i,text,value,icon):
	var rect=row_rect(r.screen,i)
	var y=rect.position.y
	var f=smoothstep(0.,1.,focus_weights[i])
	var bg=ROW.lerp(SUN,f)
	if hover==i: bg=bg.lightened(.07*f)
	if pressed==i: bg=bg.lerp(PAPER,.48*press_left/maxf(.001,Settings.ROW_EASE))
	var ink=DARK if f>.4 else PAPER
	draw_rect(rect,bg)
	box(LEFT,y,ROW_H,ROW_H,ROW)
	pic(icon,80,y+GRID,24,24)
	label(128,y+27,text,BODY,ink)
	if value!="":
		label(312,y+27,"<",BODY,ink)
		label(464,y+27,">",BODY,ink)
		draw_string(font,Vector2(336,y+27),str(value),HORIZONTAL_ALIGNMENT_CENTER,120,BODY,ink)

func car_icon():
	return CARS[r.index%4]

func weather_icon():
	return "weather_"+str(Weather.MODES[r.weather])

func difficulty_icon():
	return ["difficulty_easy","difficulty_medium","difficulty_hard"][r.difficulty]

func vehicle_card():
	var v=r.vehicles[r.index]
	if not v.has("stats"): return
	panel(Rect2(592,552,640,136))
	pic(car_icon(),616,568,32,32)
	label(664,592,v.name)
	label(816,592,v.kind.to_upper(),SMALL,MUTED)
	pic("record",1040,568,32,32)
	right(1208,592,"Best  "+(stamp(r.menu_best) if r.menu_best else "—"),SMALL,SUN)
	for i in 4:
		var x=616+i%2*304
		var y=632+(i/2)*32
		var val=v.stats[["power","grip","weight","top_speed"][i]]
		label(x,y,["Power","Grip","Weight","Top speed"][i],SMALL,MUTED)
		gauge(x+96,y-8,96,float(val)/[210,108,2250,140][i])
		label(x+208,y,"%d"%val+[" hp",""," kg"," km/h"][i],SMALL)

func choices():
	return [["Car",r.vehicles[r.index].name,car_icon()],["Rivals",str(r.rivals) if r.rivals else "Time trial","rivals"],
		["Difficulty",Settings.DIFFICULTY[r.difficulty].title,difficulty_icon()],["Laps",str(r.laps),"laps"],
		["Weather",Weather.MODES[r.weather].capitalize(),weather_icon()]]

func menu():
	label(72,180,"SKARDU   /   5 km",SMALL,MUTED)
	pic("record",208,160,24,24)
	label(240,180,"Best "+(stamp(r.menu_best) if r.menu_best else "—"),SMALL,SUN)
	pic("laps",352,160,24,24)
	label(384,180,"Lap "+(stamp(r.menu_lap) if r.menu_lap else "—"),SMALL,MUTED)
	item(0,"START RACE" if r.rivals else "START STAGE","", "start")
	var list=choices()
	for i in list.size(): item(i+1,list[i][0],list[i][1],list[i][2])
	item(6,"Settings","","settings")
	label(72,560,r.vehicles[r.index].get("description",""),SMALL,MUTED)
	for key in MENU_KEYS: cap(key[0],key[1],key[2],key[3],key[4])
	right(488,670,"Scroll or click",SMALL,MUTED)
	if r.row==1: vehicle_card()
	elif r.row==5 and Weather.mode==&"rain":
		panel(Rect2(1040,632,192,56))
		pic("rain_lamps",1056,648,24,24)
		label(1096,668,"Lamps on")

func stage_card():
	var count=r.field.drivers.size() if r.preparing>0 else 0
	var shaders=r.VIEWS.size()
	var total=5+r.rivals+shaders+1
	var done=r.preparing+count+r.warm_frames+int(r.ready_ground)
	var progress=float(done)/total
	draw_polyline(road,TRACK,4,true)
	var end=floori((road.size()-1)*progress)
	if end>0: draw_polyline(road.slice(0,end+1),SUN,4,true)
	draw_circle(road[end],8,PAPER)
	pic("start",72,168,32,32)
	label(120,192,"SKARDU    /    5.00 km    /    "+("RACE" if r.rivals else "TIME TRIAL"))
	var list=choices()
	for i in list.size():
		var y=232+i*48
		box(LEFT,y,WIDTH,ROW_H,ROW)
		pic(list[i][2],80,y+8,24,24)
		label(128,y+27,list[i][0],BODY,MUTED)
		right(472,y+27,list[i][1])
	var status="Preparing grid"
	if r.preparing>=4 and count<r.rivals: status="Rival %d of %d"%[count+1,r.rivals]
	elif r.preparing>=5 and r.warm_frames<shaders: status="Shaders   %d / %d"%[r.warm_frames,shaders]
	elif r.preparing>=5: status="Ready" if r.ready_ground else "Preparing ground"
	pic("checkpoint",72,496,24,24)
	label(112,516,status)
	right(488,516,"%d%%"%floori(progress*100),BODY,SUN)
	gauge(72,536,WIDTH,progress)
	label(72,584,"Ground",SMALL,MUTED)
	right(488,584,"Ready" if r.ready_ground else "Preparing…",SMALL)
	box(72,608,WIDTH,4,TRACK)
	if not OS.has_feature("web"): box(72+164*(1.-cos(r.stage_time*2.)),608,88,4,SUN)
	cap("keyboard","ENTER","Skip camera move",72,640)

func gap_color(t):
	var hundredths=roundi(t*100)
	return AHEAD if hundredths<0 else (BEHIND if hundredths>0 else MUTED)

func gap(t):
	return "%+.2f"%t if roundi(t*100)!=0 else "0.00"

func result_actions():
	item(0,"Restart","","retry")
	if r.can_replay(): item(1,"Watch replay","","replay")
	item(rows("result")-1,"Menu","","home")

func classification():
	panel(Rect2(512,32,368,464))
	var medal=["gold","silver","bronze"][r.rank-1] if r.rank<=3 else "podium"
	pic("record" if r.record else "podium",72,56,32,32)
	label(120,80,"NEW RECORD" if r.record else "RACE COMPLETE",BODY,SUN)
	pic(medal,72,104,40,40)
	label(120,136,"%d / %d"%[r.rank,r.standings.size()],TITLE)
	pic("stopwatch",264,104,40,40)
	label(320,136,stamp(r.elapsed),TITLE)
	pic("laps",528,56,32,32)
	label(568,80,"%d %s"%[r.laps,"lap" if r.laps==1 else "laps"])
	pic(difficulty_icon(),680,56,32,32)
	label(720,80,Settings.DIFFICULTY[r.difficulty].title)
	pic(weather_icon(),528,104,32,32)
	label(568,128,Weather.MODES[r.weather].capitalize())
	box(64,168,800,32,ROW)
	for col in [[80,"POS"],[136,"DRIVER"],[344,"CAR"],[512,"BEST LAP"],[648,"PEN"],[768,"TOTAL"]]:
		label(col[0],192,col[1],SMALL,MUTED)
	for i in r.standings.size():
		var entry=r.standings[i]
		var y=232+i*40
		var ink=DARK if entry.player else (FINISHED if not entry.estimate and is_finite(entry.total) else PAPER)
		if entry.player: box(64,y-28,800,40,SUN)
		elif i%2: box(64,y-28,800,40,Color("ffffff09"))
		label(80,y,i+1,BODY,ink)
		label(136,y,entry.driver,BODY,ink)
		label(344,y,entry.model,BODY,ink)
		right(600,y,stamp(entry.best) if entry.best else "—",BODY,ink)
		right(688,y,"+%ds"%entry.penalty if entry.penalty else "—",SMALL,ink)
		var total=stamp(entry.total) if is_finite(entry.total) else "DNF"
		right(848,y,("~ " if entry.estimate else "")+total,BODY,ink)
	label(72,480,"~ Estimated finish     /     Totals include penalties",SMALL,MUTED)
	result_actions()

func result():
	if r.rivals or r.laps>1:
		classification()
		return
	var best=r.pb.best>0
	pic("record" if r.record else "podium",72,56,32,32)
	label(120,80,"NEW RECORD" if r.record else "STAGE COMPLETE",BODY,SUN)
	pic("stopwatch",72,104,32,32)
	label(120,132,stamp(r.elapsed),TITLE)
	if best:
		var delta=r.elapsed-r.pb.best
		right(488,104,"VS BEST",SMALL,MUTED)
		right(488,132,gap(delta)+" s",BODY,gap_color(delta))
	else:
		right(488,132,"FIRST RUN" if r.record else "NO BEST",SMALL,MUTED)
	pic(car_icon(),72,152,24,24)
	label(104,172,r.vehicles[r.index].name,SMALL)
	pic(weather_icon(),216,152,24,24)
	label(248,172,Weather.MODES[r.weather].capitalize(),SMALL)
	pic("penalty",336,152,24,24)
	label(368,172,"Penalty +%d s"%r.penalty,SMALL,SUN if r.penalty else MUTED)
	box(64,192,432,32,ROW)
	label(72,216,"SPLIT",SMALL,MUTED)
	right(248,216,"TIME",SMALL,MUTED)
	right(368,216,"PREV BEST" if r.record else "BEST",SMALL,MUTED)
	right(488,216,"GAP (s)",SMALL,MUTED)
	var count=r.run.splits.size()
	for i in count:
		var y=248+24*i
		var finish=i==count-1
		var t=r.run.splits[i]
		var has_split=best and i<r.pb.splits.size()
		if finish or i%2: box(64,y-18,432,24,ROW if finish else Color("ffffff09"))
		label(72,y,"FINISH" if finish else "CP %02d"%(i+1),SMALL,SUN if finish else MUTED)
		right(248,y,stamp(t),SMALL)
		right(368,y,stamp(r.pb.splits[i]) if has_split else "—",SMALL,MUTED)
		if has_split:
			var delta=t-r.pb.splits[i]
			right(488,y,gap(delta),SMALL,gap_color(delta))
		else: right(488,y,"—",SMALL,MUTED)
	result_actions()

func replay():
	var show=r.show
	var speed=roundi(show.car.speed_kmh()*(.62137 if r.prefs[3] else 1.0))
	panel(Rect2(48,552,568,136))
	pic("replay",64,568,24,24)
	label(96,588,"REPLAY",BODY,SUN)
	if hint_left>0:
		pic(SHOT_ICONS.get(show.shot,"camera"),256,568,24,24)
		label(288,588,show.NAMES[show.shot])
	pic(car_icon(),64,608,24,24)
	label(96,628,r.vehicles[r.index].name)
	pic(weather_icon(),64,640,24,24)
	label(96,660,Weather.MODES[r.weather].capitalize(),SMALL,MUTED)
	pic("stopwatch",256,608,24,24)
	label(288,628,"TIME",SMALL,MUTED)
	label(256,664,stamp(show.clock),TITLE)
	pic("speedometer",456,608,24,24)
	label(488,628,r.OPTIONS[3][r.prefs[3]],SMALL,MUTED)
	label(456,664,"%03d"%speed,TITLE)
	gauge(48,682,568,show.clock/maxf(.01,show.length))
	if help_left>0:
		panel(Rect2(672,632,560,56))
		cap("camera","C","Camera",688,648)
		cap("keyboard","LEFT / RIGHT","Skip 10 s",848,648)
		cap("back","ESC","Back",1088,648)

func warning_bar(icon,text,y=32):
	panel(Rect2(944,y,304,56))
	pic(icon,960,y+16,24,24)
	label(1000,y+36,text,BODY,SUN)

func warnings():
	if r.route.uncounted: warning_bar("lap_invalid","Lap not counted",96)
	if r.route.rim: warning_bar("edge","Turn back")
	elif r.missed: warning_bar("missed","Missed checkpoint")
	elif r.route.river: warning_bar("river","In the river")
	elif r.wrong: warning_bar("wrong_way","Wrong way")
	elif r.flash>0 and not r.run.splits.is_empty():
		var split="Lap %d    "%(r.lap-1) if r.gate==1 else "CP %02d    "%(r.gate-1)
		warning_bar("laps" if r.gate==1 else "checkpoint",split+stamp(r.last_lap if r.gate==1 else r.run.splits[-1]-r.lap_start))
	if show_recover():
		var area=recover_rect()
		var y=area.get_center().y
		panel(area)
		pic("recover",1024,y-16,32,32)
		label(1072,y-4,"RECOVER",BODY,SUN)
		label(1072,y+24,"R  /  X     +%d s"%Settings.RECOVER_PENALTY,SMALL)

func wreck():
	pic("wreck",72,192,48,48)
	label(136,232,"WRECKED",TITLE,SUN)
	var first=rows("wreck")-2
	if first:
		label(72,272,"Repair to %d health    +%d s"%[Settings.REPAIR_HEALTH,Settings.REPAIR_PENALTY],BODY,MUTED)
		item(0,"Return to last checkpoint","","repair")
	item(first,"Restart race","","retry")
	item(first+1,"Menu","","home")

func instruments():
	panel(Rect2(32,32,288,176))
	pic("stopwatch",48,48,32,32)
	label(96,76,stamp(r.elapsed),TITLE)
	pic("checkpoint",48,96,24,24)
	label(80,116,"CP %02d / %02d"%[r.gate-1,Track.checkpoints.size()-1],SMALL,MUTED)
	if r.pb.best: right(304,116,gap(r.diff),SMALL,gap_color(r.diff))
	pic("laps",48,128,24,24)
	label(80,148,"Lap %d / %d"%[r.lap,r.laps],SMALL,SUN)
	pic("position" if r.rivals else "ghost",176,128,24,24)
	label(208,148,"Pos %d / %d"%[r.rank,r.rivals+1] if r.rivals else "Time trial",SMALL)
	if r.laps>1: label(48,188,stamp(r.elapsed-r.lap_start),SMALL)
	var best=r.best_lap if r.best_lap else r.menu_lap
	right(304,188,"Best "+(stamp(best) if best else "—"),SMALL,MUTED)
	panel(Rect2(32,504,192,192))
	draw_polyline(route,MUTED,3,true)
	if r.ghost.visible: draw_circle(dot_at(r.ghost.position),5,PAPER)
	var finished=0
	for d in r.field.drivers:
		if d.total>0.: finished+=1
		else: draw_circle(dot_at(d.car.position),4,MUTED if d.car.damage.broken else PAPER)
	if finished:
		draw_circle(dot_at(Track.points[0]),5,FINISHED)
		box(32,464,192,40)
		pic("podium",48,472,24,24)
		label(80,492,"Finished %d / %d"%[finished,r.rivals+1],SMALL,FINISHED)
	draw_circle(dot_at(r.car.position),6,SUN)
	panel(Rect2(984,552,264,144))
	var hp=r.damage.health
	var colour=AHEAD if hp>Settings.CRASH_WARNING else SUN
	if textures.has("health"): pic("health",1000,568,24,24)
	else: label(1000,588,"HP",SMALL)
	gauge(1040,576,136,hp*.01,colour)
	right(1232,588,str(ceili(hp)),SMALL,colour)
	pic("speedometer",1000,616,24,24)
	label(1032,644,"%03d"%roundi(r.car.speed_kmh()*(.62137 if r.prefs[3] else 1.0)),TITLE)
	label(1096,644,r.OPTIONS[3][r.prefs[3]],SMALL)
	pic("gearbox",1152,616,24,24)
	right(1232,644,("M" if r.car.manual else "A")+str(r.car.gear) if r.car.gear>0 else ("R" if r.car.gear<0 else "N"),TITLE,SUN)
	gauge(1000,672,232,r.car.rpm/r.car.redline)
	if hint_left>0 and last_mode>=0:
		panel(Rect2(536,632,208,56))
		pic(VIEW_ICONS[last_mode],552,648,24,24)
		label(592,668,VIEWS[last_mode],SMALL)

func countdown(page):
	if r.false_start and r.field.clock<Settings.START_WARNING:
		panel(Rect2(456,216,368,56))
		pic("false_start",472,232,24,24)
		label(512,252,"FALSE START     +%d seconds"%Settings.START_PENALTY,SMALL,SUN)
	elif page=="count" and not r.auto:
		var pulled="staged_hand" in r.car and r.car.staged_hand
		box(432,216,416,40)
		pic("handbrake" if pulled else "start",448,224,24,24)
		label(488,242,"Release the handbrake at GO" if pulled else "Hold throttle to rev   /   Wait for GO to launch",SMALL)
	if page=="count" or (page=="drive" and r.field.clock<Settings.GO_TIME):
		var text=str(ceili(r.countdown)) if page=="count" else "GO"
		var at=Vector2(544,184)
		draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,192,80,10,DARK)
		draw_string(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,192,80,SUN if page=="count" else AHEAD)

func _draw():
	var page="drive" if r.screen=="finish" else r.screen
	var window=Rect2(-position/scale,get_viewport_rect().size/scale)
	if r.opening and r.warm_menu==1:
		# Submit every icon, plus the large outlined numerals, under the cover.
		for icon in textures: pic(icon,72,64,24,24)
		draw_string_outline(font,Vector2(72,120),"123GO",HORIZONTAL_ALIGNMENT_LEFT,-1,80,10,DARK)
		draw_string(font,Vector2(72,120),"123GO",HORIZONTAL_ALIGNMENT_LEFT,-1,80,PAPER)
	if r.opening and not OS.has_feature("web"):
		draw_rect(window,DARK)
		panel()
		masthead()
		return
	if page=="loading": draw_rect(window,Color("061a25"))
	elif not r.live(): draw_texture_rect(shade,window,false)
	if page in ["drive","count","slow"]:
		instruments()
		if page=="drive": warnings()
		countdown(page)
	elif page=="replay": replay()
	elif page!="sweep":
		panel()
		if page!="result": masthead()
		match page:
			"menu": menu()
			"loading": stage_card()
			"settings":
				for i in 8:
					item(i,["Quality","Resolution","Volume","Speed","Camera shake","Ghost","FPS","Voices"][i],r.OPTIONS[i][r.prefs[i]],SETTING_ICONS[i])
				item(8,"Back","","back")
			"pause":
				pic("start",72,184,40,40)
				label(128,216,"STAGE PAUSED",TITLE)
				for i in 4: item(i,["Resume","Restart","Settings","Main menu"][i],"",["resume","retry","settings","home"][i])
				cap("retry","BACKSPACE","Restart",72,480)
				if r.back=="drive": cap("recover","R","Recover  +%d s"%Settings.RECOVER_PENALTY,72,520)
			"wreck": wreck()
			"result": result()
		if page not in ["menu","loading"]:
			cap("keyboard","ARROWS","Select",72,648)
			cap("keyboard","ENTER","Confirm",288,648)
	if r.prefs[6] and page!="loading":
		var y=160 if page=="drive" and r.route.uncounted else 96
		box(1096,y,152,40)
		pic("fps",1112,y+8,24,24)
		label(1144,y+26,"%d FPS"%Engine.get_frames_per_second(),SMALL,SUN)
	if r.dip>0.:
		var tint=Color(DARK,smoothstep(0.,1.,r.dip))
		# The masthead stays in place as the menu closes into the grid card.
		if r.keep_title:
			box(window.position.x,window.position.y,window.size.x,32-window.position.y,tint)
			box(window.position.x,32,48-window.position.x,120,tint)
			box(512,32,window.end.x-512,120,tint)
			box(window.position.x,152,window.size.x,window.end.y-152,tint)
		else: draw_rect(window,tint)
