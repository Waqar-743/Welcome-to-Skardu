extends Control
const INK=Color("092331f2")
const PAPER=Color("fff2d9")
const SUN=Color("ff9b49")
const MUTED=Color("aac2c4")
const AHEAD=Color("84efbf")
const FINISHED=Color("74bef4")
const BEHIND=Color("ffac87")
const VIEWS=["Chase","Far chase","Cockpit","Bonnet","Onboard"]
const VIEW_ICONS=["view_chase","view_chase","view_cockpit","view_bonnet","view_onboard"]
const SHOT_ICONS={5:"view_chase",6:"view_drone",7:"view_onboard"}
# First row, vertical pitch and row count. Drawing and pointer input share these.
const LAYOUT={"menu":[227,51,7],"settings":[165,53,9],"pause":[260,54,4],"result":[504,49,3],"wreck":[308,54,3]}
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
	for name in ["web/loading.jpg","web/icon.png"]:
		if ResourceLoader.exists("res://"+name): textures[name]=load("res://"+name)
	for key in ("weather_clear weather_rain weather_snow settings jeep pickup suv car camera gearbox ghost volume gold silver bronze stopwatch "+
			"replay retry home resume horn keyboard view_chase view_cockpit view_bonnet view_onboard view_drone rain_lamps").split(" "):
		var path="res://ui/icon_"+key+".webp"
		if ResourceLoader.exists(path): textures[key]=load(path)
	bounds=Rect2(Vector2(Track.points[0].x,Track.points[0].z),Vector2.ZERO)
	for p in Track.points: bounds=bounds.expand(Vector2(p.x,p.z))
	factor=154.0/maxf(bounds.size.x,bounds.size.y)
	for i in range(0,Track.points.size(),6): route.append(dot_at(Track.points[i]))
	route.append(route[0])

func dot_at(p):
	return Vector2(124,603)+(Vector2(p.x,p.z)-bounds.get_center())*factor

func _process(dt):
	var size_px=get_viewport_rect().size
	scale=Vector2.ONE*minf(size_px.x/1280,size_px.y/720)
	position=(size_px-Vector2(1280,720)*scale)*.5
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
	queue_redraw()

func box(x,y,w,h,c=INK):
	draw_rect(Rect2(x,y,w,h),c)

func pic(name,x,y,w,h):
	if textures.has(name): draw_texture_rect(textures[name],Rect2(x,y,w,h),false)

func background():
	# Keep the input canvas fixed. Crop only the photograph, protecting the jeep
	# on the right in tall windows and its wheels near the bottom on wide ones.
	var window=Rect2(-position/scale,get_viewport_rect().size/scale)
	var photo=textures.get("web/loading.jpg")
	if not photo:
		draw_rect(window,INK)
		return
	var k=maxf(window.size.x/photo.get_width(),window.size.y/photo.get_height())
	var crop=window.size/k
	draw_texture_rect_region(photo,window,Rect2((photo.get_size()-crop)*Vector2(.70,.62),crop))

func label(x,y,s,pt=20,c=PAPER):
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,pt,c)

func right(x,y,s,pt=20,c=PAPER):
	draw_string(font,Vector2(x-120,y),s,HORIZONTAL_ALIGNMENT_RIGHT,120,pt,c)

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
	return Rect2(1012,546-h,238,h)

func hit(page,p):
	var layout=LAYOUT[page]
	for i in rows(page):
		if Rect2(74,layout[0]+layout[1]*i,412,46).has_point(p): return i
	return -1

func previous(p):
	return p.x>=298 and p.x<356

func item(i,text,value="",icon=""):
	var layout=LAYOUT[r.screen]
	var y=layout[0]+i*layout[1]
	var selected=r.row==i
	box(74,y,412,46,SUN if selected else Color("193c4a"))
	if selected and icon!="": box(74,y,46,46,Color("193c4a"))
	pic(icon,81,y+7,32,32)
	label(128,y+31,text,21,INK if selected else PAPER)
	if value!="":
		var c=INK if selected else PAPER
		label(314,y+30,"<",20,c)
		label(459,y+30,">",20,c)
		label(392-font.get_string_size(str(value),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x*.5,y+30,value,18,c)

func vehicle_card():
	var v=r.vehicles[r.index]
	box(580,547,640,139)
	box(580,547,5,139,SUN)
	label(606,583,v.name,26)
	label(808,582,v.kind.to_upper(),18,MUTED)
	label(1018,582,"BEST   "+(stamp(r.menu_best) if r.menu_best else "—"),18,SUN)
	for i in 4:
		var x=606+i%2*304
		var y=620+(i/2)*38
		var val=v.stats[["power","grip","weight","top_speed"][i]]
		label(x,y,["Power","Grip","Weight","Top speed"][i],16,MUTED)
		box(x+92,y-11,103,7,Color("395463"))
		box(x+92,y-11,103*clampf(float(val)/[210,108,2250,140][i],0,1),7,SUN)
		label(x+204,y,"%d"%val+[" hp",""," kg"," km/h"][i],15)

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
	box(516,34,364,464)
	box(516,34,364,6,SUN)
	label(74,85,"NEW RECORD" if r.record else "RACE COMPLETE",24,SUN)
	label(72,146,"P%d / %d"%[r.rank,r.standings.size()],48)
	label(289,144,stamp(r.elapsed),42)
	label(554,89,"%d %s    /    %s"%[r.laps,"LAP" if r.laps==1 else "LAPS",Settings.DIFFICULTY[r.difficulty].title.to_upper()],18,MUTED)
	label(554,140,Weather.MODES[r.weather].capitalize(),21)
	box(64,169,795,33,Color("193c4a"))
	for col in [[76,"POS"],[137,"DRIVER"],[340,"CAR"],[511,"BEST LAP"],[643,"PEN"],[759,"TOTAL"]]:
		label(col[0],192,col[1],15,MUTED)
	for i in r.standings.size():
		var entry=r.standings[i]
		var y=230+i*41
		var ink=INK if entry.player else (FINISHED if not entry.estimate and is_finite(entry.total) else PAPER)
		if entry.player: box(64,y-27,795,39,SUN)
		elif i%2: box(64,y-27,795,39,Color("ffffff09"))
		label(80,y,i+1,19,ink)
		label(137,y,entry.driver,19,ink)
		label(340,y,entry.model,19,ink)
		right(595,y,stamp(entry.best) if entry.best else "—",18,ink)
		right(683,y,"+%ds"%entry.penalty if entry.penalty else "—",18,ink)
		var total=stamp(entry.total) if is_finite(entry.total) else "DNF"
		right(844,y,("~ " if entry.estimate else "")+total,19,ink)
	label(76,482,"~ Estimated finish     /     Totals include penalties",16,MUTED)
	result_actions()

func result():
	if r.rivals or r.laps>1:
		classification()
		return
	var best=r.pb.best>0
	pic("gold" if r.record else "silver",396,53,88,88)
	label(74,79,"NEW RECORD" if r.record else "STAGE COMPLETE",24,SUN)
	label(71,139,stamp(r.elapsed),54)
	if best:
		var delta=r.elapsed-r.pb.best
		label(313,112,"VS BEST",15,MUTED)
		label(313,137,gap(delta)+" s",16 if absf(delta)>=100 else 19,gap_color(delta))
	else:
		label(313,135,"FIRST RUN" if r.record else "NO BEST",15,MUTED)
	label(74,177,r.vehicles[r.index].name,21)
	pic("weather_"+Weather.MODES[r.weather],205,151,30,30)
	label(241,176,Weather.MODES[r.weather].capitalize(),19)
	right(483,176,"Penalty  +%d s"%r.penalty,17,SUN if r.penalty else MUTED)
	box(64,196,432,31,Color("193c4a"))
	var count=r.run.splits.size()
	for i in range(1,count-1,2):
		box(64,227+26*i,432,26,Color("ffffff09"))
	if count: box(64,227+26*(count-1),432,27,Color("234653"))
	label(75,217,"SPLIT",15,MUTED)
	right(247,217,"TIME",15,MUTED)
	right(365,217,"PREV BEST" if r.record else "BEST",15,MUTED)
	right(483,217,"GAP (s)",15,MUTED)
	for i in count:
		var y=247+26*i
		var finish=i==count-1
		var t=r.run.splits[i]
		var has_split=best and i<r.pb.splits.size()
		label(75,y,"FINISH" if finish else "CP %02d"%(i+1),18,SUN if finish else MUTED)
		right(247,y,stamp(t),18)
		right(365,y,stamp(r.pb.splits[i]) if has_split else "—",18,MUTED)
		if has_split:
			var delta=t-r.pb.splits[i]
			right(483,y,gap(delta),18,gap_color(delta))
		else:
			right(483,y,"—",18,MUTED)
	result_actions()

func replay():
	var show=r.show
	var speed=roundi(show.car.speed_kmh()*(.62137 if r.prefs[3] else 1.0))
	box(44,564,114,36,SUN)
	if hint_left>0: box(158,564,167,36)
	if help_left>0: box(746,640,490,46)
	box(44,600,536,86)
	box(44,682,536,4,Color("395463"))
	box(44,682,536*clampf(show.clock/show.length,0.,1.),4,SUN)
	pic("weather_"+Weather.MODES[r.weather],62,644,30,30)
	if help_left>0: pic("keyboard",758,647,32,32)
	if hint_left>0:
		pic(SHOT_ICONS.get(show.shot,"camera"),168,566,32,32)
		label(208,589,show.NAMES[show.shot],18)
	label(64,589,"REPLAY",18,INK)
	label(64,637,r.vehicles[r.index].name,26)
	label(254,628,"TIME",15,MUTED)
	label(451,628,"SPEED",15,MUTED)
	label(253,665,stamp(show.clock),30)
	label(450,665,"%03d"%speed,30)
	label(100,667,Weather.MODES[r.weather].capitalize(),17,MUTED)
	label(512,664,r.OPTIONS[3][r.prefs[3]],17,MUTED)
	if help_left>0:
		label(802,669,"C   Camera      LEFT / RIGHT   Skip 10 s      ESC   Back",17)

func condition_bar():
	var hp=r.damage.health
	var colour=AHEAD if hp>Settings.CRASH_WARNING else SUN
	box(1012,554,238,40)
	label(1029,580,"HEALTH",15,MUTED)
	box(1097,572,93,7,Color("445962"))
	box(1097,572,93*hp*.01,7,colour)
	right(1232,581,str(ceili(hp)),17,colour)

func warnings():
	var warning="WRONG WAY" if r.wrong else ""
	if r.route.river: warning="In the river"
	if r.missed: warning="MISSED CHECKPOINT"
	if r.route.uncounted:
		box(958,78,292,46)
		label(975,108,"Lap not counted",19,PAPER)
	if r.route.rim: warning="Turn back"
	if warning:
		box(958,28,292,50)
		label(975,61,warning,21,SUN)
	elif r.flash>0:
		box(958,28,292,50)
		var split="LAP %d    "%(r.lap-1) if r.gate==1 else "CP %02d    "%(r.gate-1)
		label(975,61,split+stamp(r.run.splits[-1]-r.lap_start if r.gate!=1 else r.last_lap),22)
	if show_recover():
		var area=recover_rect()
		var y=area.get_center().y
		draw_rect(area,INK)
		box(area.position.x,area.position.y,5,area.size.y,SUN)
		pic("retry",1030,y-16,32,32)
		label(1072,y-3,"RECOVER",22,SUN)
		label(1072,y+23,"R  /  X     +%d s"%Settings.RECOVER_PENALTY,18)
		if r.missed or r.route.stuck or r.route.river:
			box(514,28,252,50)
			label(540,61,"Press R to recover",22)

func wreck():
	label(73,227,"WRECKED",42,SUN)
	var first=rows("wreck")-2
	if first:
		label(76,270,"Repair to %d health    +%d s"%[Settings.REPAIR_HEALTH,Settings.REPAIR_PENALTY],19,MUTED)
		item(0,"Return to last checkpoint","","resume")
	item(first,"Restart race","","retry")
	item(first+1,"Menu","","home")

func _draw():
	var page=r.screen
	if page in ["drive","slow","wreck","count","sweep","result","replay","pause"]:
		draw_texture_rect(shade,Rect2(-position/scale,get_viewport_rect().size/scale),false)
	if page in ["drive","count","slow"]:
		box(30,28,244,98)
		label(44,69,stamp(r.elapsed),34)
		label(45,103,"CP  %02d / %02d"%[r.gate-1,Track.checkpoints.size()-1],17,MUTED)
		if r.pb.best: label(167,103,"%+.2f"%r.diff,18,SUN if r.diff>0 else Color("84efbf"))
		box(30,126,244,66)
		label(45,149,"LAP %d / %d"%[r.lap,r.laps],18,SUN)
		right(258,149,"POS %d / %d"%[r.rank,r.rivals+1] if r.rivals else "TIME TRIAL",17)
		var best=r.best_lap if r.best_lap else r.menu_lap
		if r.laps>1: label(45,177,stamp(r.elapsed-r.lap_start),17)
		right(258,177,"Best "+(stamp(best) if best else "—"),16,MUTED)
		box(30,510,188,188)
		draw_polyline(route,MUTED,3,true)
		if r.ghost.visible: draw_circle(dot_at(r.ghost.position),5,PAPER)
		var finished=0
		for d in r.field.drivers:
			if d.total>0.:
				finished+=1
			else:
				draw_circle(dot_at(d.car.position),4,MUTED if d.car.damage.broken else PAPER)
		if finished:
			draw_circle(dot_at(Track.points[0]),5,FINISHED)
			box(30,476,188,34)
			label(45,499,"FINISHED   %d / %d"%[finished,r.rivals+1],17,FINISHED)
		draw_circle(dot_at(r.car.position),6,SUN)
		box(1012,594,238,104)
		label(1027,656,"%03d"%roundi(r.car.speed_kmh()*(.62137 if r.prefs[3] else 1.0)),52)
		label(1126,654,r.OPTIONS[3][r.prefs[3]],17)
		label(1190,649,("M" if r.car.manual else "A")+str(r.car.gear) if r.car.gear>0 else ("R" if r.car.gear<0 else "N"),25,SUN)
		box(1029,674,203,6,Color("445962"))
		box(1029,674,203*clampf(r.car.rpm/r.car.redline,0,1),6,SUN)
		condition_bar()
		if page=="drive": warnings()
		if r.false_start and r.field.clock<Settings.START_WARNING:
			box(467,272,346,45)
			label(491,302,"FALSE START     +%d seconds"%Settings.START_PENALTY,21,SUN)
		elif page=="count" and not r.auto:
			box(428,272,424,45)
			var pulled="staged_hand" in r.car and r.car.staged_hand
			label(448,301,"Release the handbrake at GO" if pulled else "Hold throttle to rev   /   Wait for GO to launch",17)
		if page=="count" or r.field.clock<.65:
			box(575,166,130,90)
			label(601 if page=="drive" else 622,235,"GO" if page=="drive" else str(ceili(r.countdown)),60,SUN)
		if hint_left>0:
			box(548,636,184,50)
			pic(VIEW_ICONS[last_mode],563,643,36,36)
			label(611,669,VIEWS[last_mode],21)
	elif page=="replay":
		replay()
	elif page!="sweep":
		if r.live():
			if r.row==1: vehicle_card()
			elif r.row==5 and Weather.mode==&"rain":
				box(1060,636,160,50)
				pic("rain_lamps",1070,643,36,36)
				label(1113,668,"Lamps on",18)
		elif page in ["menu","loading","settings"]:
			background()
		box(44,34,472,652)
		box(44,34,472,6,SUN)
		if page!="result":
			pic("web/icon.png",74,68,66,66)
			label(156,92,"SARFARANGA RALLY",30)
			draw_string(urdu,Vector2(158,128),"سرفرنگا ریلی",HORIZONTAL_ALIGNMENT_LEFT,-1,27,SUN)
		if page=="menu":
			label(74,170,"SKARDU    /    5.00 km    /    "+("RACE" if r.rivals else "TIME TRIAL"),21,MUTED)
			label(74,205,"BEST    "+(stamp(r.menu_best) if r.menu_best else "—"),18,SUN)
			label(285,205,"LAP    "+(stamp(r.menu_lap) if r.menu_lap else "—"),18,MUTED)
			item(0,"START RACE" if r.rivals else "START STAGE","","stopwatch")
			item(1,"Car",r.vehicles[r.index].name,["jeep","suv","pickup","car"][r.index%4])
			item(2,"Rivals",str(r.rivals) if r.rivals else "Time trial","car")
			item(3,"Difficulty",Settings.DIFFICULTY[r.difficulty].title,"gold")
			item(4,"Laps",str(r.laps),"stopwatch")
			item(5,"Weather",Weather.MODES[r.weather].capitalize(),"weather_"+Weather.MODES[r.weather])
			item(6,"Settings","","settings")
			label(76,602,r.vehicles[r.index].get("description",""),15,MUTED)
			label(76,628,"WASD Drive    SPACE Handbrake    C Camera",16)
			label(76,649,"M Gearbox      Q/E Shift      H Horn      R Recover",16)
		elif page=="settings":
			for i in 8:
				item(i,["Quality","Resolution","Volume","Speed","Camera shake","Ghost","FPS","Voices"][i],r.OPTIONS[i][r.prefs[i]],["","","volume","","camera","ghost","",""][i])
			item(8,"Back")
		elif page=="pause":
			label(75,216,"STAGE PAUSED",32)
			for i in 4: item(i,["Resume","Restart","Settings","Main menu"][i],"",["resume","retry","settings","home"][i])
			label(76,548,("R   Recover  +%d s      "%Settings.RECOVER_PENALTY if r.back=="drive" else "")+"Backspace   Restart",17)
		elif page=="wreck": wreck()
		elif page=="loading": label(76,348,"PREPARING STAGE",28)
		elif page=="result": result()
		label(76,669 if page in ["result","menu"] else 663,"ARROWS   Select      ENTER   Confirm      Scroll or click",15,MUTED)
	if r.prefs[6]:
		var y=132 if page=="drive" and r.route.uncounted else 90
		box(1118,y,132,36)
		label(1134,y+25,"%d FPS"%Engine.get_frames_per_second(),18,SUN)
