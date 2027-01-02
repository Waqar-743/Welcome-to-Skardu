extends Control
const INK=Color("101921db")
const DARK=Color("101921")
const ROW=Color("fdf1d718")
const TRACK=Color("fdf1d747")
const SMALL=17
const BODY=21
const TITLE=46
const LEFT=72
const WIDTH=416
const ROW_H=48
const MENU=[Rect2(72,364,402,98),Rect2(632,474,456,62),
	Rect2(390,602,232,84),Rect2(670,602,236,84),Rect2(956,602,232,84),
	Rect2(72,602,264,84),Rect2(1152,34,56,56),Rect2(968,34,168,56),Rect2(72,34,266,56)]
const REPLAY_KEYS=[KEY_C,KEY_LEFT,KEY_RIGHT,KEY_ESCAPE]
const CARS=["jeep","suv","pickup","car"]
const SETTING_ICONS=["quality","resolution","volume","speedometer","camera_shake","ghost","fps","voice"]
const MENU_KEYS=[
	["UP / DOWN","Throttle / brake (W S)","RT / LT"],["LEFT / RIGHT","Steer (A D), no drift","Left stick"],
	["SPACE + turn","Drift left / right","A + stick"],["SPACE","Handbrake","A"],
	["M","Gearbox","D-pad up"],["Q / E","Down / up a gear","LB / RB"],["C","Camera","Y"],
	["X","Look back","R3"],["H","Horn","L3"],["R","Recover","X"],
	["ESC","Pause","Start"],["BACKSPACE","Restart","Back"],["K","Controls","Y in menu"]]

const PAPER=Color("fff5dd")
const SUN=Color("ffa54e")
const MUTED=Color("d5d6ce")
const AHEAD=Color("84efbf")
const FINISHED=Color("74bef4")
const BEHIND=Color("ffac87")
const VIEWS=["Chase","Far chase","Cockpit","Bonnet","Onboard"]
const VIEW_ICONS=["view_chase","view_far","view_cockpit","view_bonnet","view_onboard"]
const SHOT_ICONS={5:"view_chase",6:"view_drone",7:"view_onboard"}
# First row, vertical pitch and row count. Drawing and pointer input share these.
const LAYOUT={"menu":[0,0,9],"maps":[0,0,3],"download":[0,0,2],"controls":[616,52,1],"settings":[168,52,9],"pause":[248,52,4],"result":[480,52,3],"wreck":[296,52,3]}
var driving
var viewport_size=Vector2.ZERO
var alerts=[]
var bold=FontVariation.new()
var plate=GradientTexture2D.new()
var cap_width={}
var photos={}
var cards=[]
var tags=PackedVector2Array()
var wash=GradientTexture2D.new()
var zoom_time=0.
var gates=[]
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
var textures={}
var route=PackedVector2Array()
var edge=GradientTexture2D.new()
var foot=GradientTexture2D.new()
var corner=GradientTexture2D.new()
var arrival=0.
var guide_left=0.
var guided=false
var help_from="menu"
var title_mark=preload("res://ui/wordmark.svg")
var start_mark=preload("res://ui/start.svg")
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
	gradient(edge,Vector2.RIGHT,[.94,.86,.76,0.])
	edge.gradient.offsets=PackedFloat32Array([0.,.38,.7,1.])
	gradient(foot,Vector2.UP,[.99,.92,.75,0.])
	gradient(corner,Vector2(1.,1.),[.98,.88,.71,0.])
	corner.fill=GradientTexture2D.FILL_SQUARE
	corner.gradient.offsets=PackedFloat32Array([0.,.48,.72,1.])
	font=load("res://fonts/Plex.ttf")
	bold.base_font=font
	bold.variation_embolden=Settings.HUD_WEIGHT
	plate.width=128
	plate.height=128
	plate.fill=GradientTexture2D.FILL_RADIAL
	plate.fill_from=Vector2(.5,.5)
	plate.fill_to=Vector2(1.,.5)
	plate.gradient=Gradient.new()
	plate.gradient.offsets=PackedFloat32Array([0.,.66,1.])
	plate.gradient.colors=PackedColorArray([DARK,INK,Color(DARK,0.)])
	wash.width=128
	wash.height=4
	wash.fill_to=Vector2(1.,0.)
	wash.gradient=Gradient.new()
	wash.gradient.offsets=PackedFloat32Array([0.,.44,.72,1.])
	wash.gradient.colors=PackedColorArray([Color(DARK,.91),Color(DARK,.6),Color(DARK,.45),Color(DARK,.3)])
	for id in World.MAPS:
		cards.append(World.card(id))
		for key in [id,"title_"+id]: load_map_icon(key)
	for key in ["map","ford","mud","boulders","altitude","narrow"]: load_map_icon("icon_"+key)
	for mode in Weather.MODES:
		var file="res://ui/stage_%s.webp"%mode
		if World.deosai: file=World.data_path("stage_%s.webp"%mode)
		if ResourceLoader.exists(file): photos[mode]=load(file)
	driving=preload("driving.gd").new()
	add_child(driving)
	driving.setup(self)
	for key in ("jeep suv pickup car start rivals difficulty_easy difficulty_medium difficulty_hard laps weather_clear weather_rain weather_snow settings "+
			"quality resolution volume speedometer camera_shake ghost fps voice back resume retry home replay gold silver bronze podium wreck repair "+
			"stopwatch checkpoint missed position health recover wrong_way river edge false_start penalty lap_invalid record keyboard gearbox horn handbrake "+
			"camera look_back view_chase view_far view_cockpit view_bonnet view_onboard view_drone rain_lamps").split(" "):
		var path="res://ui/icon_"+key+".webp"
		if ResourceLoader.exists(path): textures[key]=load(path)
	bounds=Rect2(Vector2(Track.points[0].x,Track.points[0].z),Vector2.ZERO)
	for p in Track.points: bounds=bounds.expand(Vector2(p.x,p.z))
	factor=128.0/maxf(bounds.size.x,bounds.size.y)
	for i in range(0,Track.points.size(),10): route.append(dot_at(Track.points[i]))
	route.append(route[0])
	for p in route: road.append((p-Vector2(128,600))*4.25+Vector2(866,352))
	for station in Track.checkpoints:
		gates.append((dot_at(Track.pos_at(station))-Vector2(128,600))*4.25+Vector2(866,352))

	for i in gates.size():
		if World.map_data.has("tags"):
			var offset=World.map_data.tags[i]
			tags.append(Vector2(offset[0],offset[1]))
		else:
			# Look for a clear number position, avoiding the route and earlier numbers.
			var best=0.
			var place=Vector2.RIGHT*52.
			for j in 12:
				var offset=Vector2.RIGHT.rotated(j*PI/6.)*52.
				var pt=gates[i]+offset
				if not Rect2(540,46,670,630).has_point(pt): continue
				var score=52.
				for p in road: score=minf(score,p.distance_to(pt))
				for k in tags.size(): score=minf(score,pt.distance_to(gates[k]+tags[k])*.6)
				if score>best:
					best=score
					place=offset
			tags.append(place)

func load_map_icon(key):
	var path="res://ui/maps/"+key+".webp"
	if ResourceLoader.exists(path): textures[key]=load(path)

func gradient(tex,dir,alpha):
	tex.width=64
	tex.height=64
	tex.fill_from=Vector2(0,1) if dir==Vector2.UP else Vector2.ZERO
	tex.fill_to=tex.fill_from+dir
	tex.gradient=Gradient.new()
	tex.gradient.offsets=PackedFloat32Array([0.,.38,.65,1.])
	tex.gradient.colors=PackedColorArray([Color(DARK,alpha[0]),Color(DARK,alpha[1]),Color(DARK,alpha[2]),Color(DARK,alpha[3])])

func dot_at(p):
	return Vector2(128,600)+(Vector2(p.x,p.z)-bounds.get_center())*factor

func _process(dt):
	var size_px=get_viewport_rect().size
	if size_px!=viewport_size:
		viewport_size=size_px
		scale=Vector2.ONE*minf(size_px.x/1280,size_px.y/720)
		position=(size_px-Vector2(1280,720)*scale)*.5
	if r.screen=="count" and last_page not in ["count","controls","pause"]: guide_left=0.
	if r.screen!=last_page or r.opening: arrival=0.
	elif not r.pending.is_valid(): arrival+=minf(.05,dt)
	if r.screen in LAYOUT:
		if r.screen!=last_page:
			hover=-1
			pressed=-1
			press_left=0.
			focus_weights.fill(0.)
			focus_weights[r.row]=1.
		press_left=maxf(0.,press_left-dt)
		for i in rows(r.screen):
			focus_weights[i]=move_toward(focus_weights[i],1. if r.row==i else 0.,dt/maxf(.001,Settings.ROW_EASE))
	if r.screen=="loading":
		if last_page!="loading": zoom_time=0.
		if dt<.08: zoom_time+=dt
	last_page=r.screen
	hint_left=maxf(0.,hint_left-dt)
	if r.screen=="replay":
		# Seeking changes the recording clock but should not restart the key guide.
		help_left=Settings.REPLAY_GUIDE if last_shot<0 else maxf(0.,help_left-dt)
		if last_shot!=r.show.shot: hint_left=Settings.SHOT_HINT
		last_shot=r.show.shot
	else:
		last_shot=-1
		if r.screen in ["drive","count"]:
			var mode=r.camera.mode if "mode" in r.camera else 0
			if last_mode>=0 and last_mode!=mode: hint_left=Settings.CAMERA_HINT
			last_mode=mode
		else:
			last_mode=-1
			hint_left=0.
	if r.screen in ["drive","count","slow","finish"]:
		if r.screen=="drive" and not guided and not r.auto:
			guided=true
			guide_left=Settings.GUIDE_TIME
		if r.screen=="drive": guide_left=maxf(0.,guide_left-dt)
		driving.update_values(dt,size_px)
		var key=[r.screen,size_px,r.audio.hazard,r.audio.warning_range,r.dip,r.wrong,r.missed,r.route.river,r.route.uncounted,r.route.cut>=0.,r.route.rim,show_recover(),
			guide_left>0.,r.flash>0.,r.run.splits.size(),r.false_start and r.field.clock<Settings.START_WARNING,
			r.screen=="count" and "staged_hand" in r.car and r.car.staged_hand,last_mode,hint_left>0.,
			Engine.get_frames_per_second() if r.prefs[6] else -1]
		if alerts==key: return
		alerts=key
		queue_redraw()
		return
	driving.hide()
	alerts.clear()
	# The 3D scene drifts continuously. Keep the canvas draw list until a
	# value, pointer state, size or transition actually changes.
	var settled=arrival>=Settings.PAGE_STEP*5+Settings.PAGE_RISE and r.dip==0. and press_left==0.
	if r.screen in ["menu","settings","controls","pause","wreck"] and settled and not r.opening and focus_weights[r.row]==1.:
		var state=[r.screen,r.index,r.rivals,r.difficulty,r.laps,r.weather,r.row,hover,size_px,r.prefs[3],r.menu_best,r.menu_lap,
			Engine.get_frames_per_second() if r.prefs[6] else -1]
		if r.screen=="settings": state.append_array(r.prefs)
		if state==menu_state: return
		menu_state=state
	else: menu_state.clear()
	queue_redraw()

func box(x,y,w,h,c=INK):
	draw_rect(Rect2(x,y,w,h),c)

func pic(name,x,y,w,h):
	if textures.has(name): draw_texture_rect(textures[name],Rect2(x,y,w,h),false)

func panel(rect):
	draw_texture_rect(plate,rect.grow_individual(60,20,60,20),false)

func masthead():
	stripes(76,105)
	label(130,119,location(),SMALL)
	if World.deosai:
		if textures.has("title_deosai"):
			pic("title_deosai",72,156,462,115.5)
		else:
			strong(72,220,"DEOSAI",82)
			strong(74,278,"PLAINS",50,SUN)
		return
	draw_texture_rect(title_mark,Rect2(72,147,462,148.5),false)

func stripes(x,y):
	for i in 3:
		var a=x+i*13
		draw_colored_polygon(PackedVector2Array([Vector2(a,y),Vector2(a+9,y),Vector2(a+4,y+14),Vector2(a-5,y+14)]),SUN)

func heading(text,y):
	stripes(76,y-76)
	label(130,y-62,location(),SMALL)
	strong(72,y,text,TITLE)

func strong(x,y,s,pt,c=PAPER):
	draw_string(bold,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,pt,c)

func centre(x,y,w,s,pt,c=PAPER):
	draw_string(bold,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_CENTER,w,pt,c)

func entering(i):
	return 1.-smoothstep(0.,maxf(.001,Settings.PAGE_RISE),arrival-i*Settings.PAGE_STEP)

func rise(i):
	draw_set_transform(Vector2(0,entering(i)*Settings.PAGE_TRAVEL))

func reset_draw():
	draw_set_transform(Vector2.ZERO)

func label(x,y,s,pt=BODY,c=PAPER):
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,pt,c)

func right(x,y,s,pt=BODY,c=PAPER):
	draw_string(font,Vector2(x-184,y),str(s),HORIZONTAL_ALIGNMENT_RIGHT,184,pt,c)

func gauge(x,y,w,f,c=SUN):
	box(x,y,w,6,TRACK)
	box(x,y,w*clampf(f,0.,1.),6,c)

func cap(key,caption,x,y,slot=0):
	if not cap_width.has(key): cap_width[key]=ceilf(font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,SMALL).x)+16
	var w=cap_width[key]
	box(x,y,w,22,ROW)
	label(x+8,y+16,key,SMALL)
	label(x+maxf(slot,w)+8,y+16,caption,SMALL)

func stamp(t):
	var h=roundi(t*100)
	return "%02d:%02d.%02d"%[h/6000,h/100%60,h%100]

func location():
	var name="D E O S A I" if World.deosai else "S K A R D U"
	return name+"     /     %.2f KM"%(Track.length*.001)

func rows(page):
	if page=="download" and not r.download_error: return 1
	if page=="wreck" and r.difficulty!=0: return 2
	if page=="result" and not r.can_replay(): return 2
	return LAYOUT[page][2]

func show_recover():
	return touch or r.missed or r.route.stuck or r.route.river or r.route.rim

func recover_rect():
	var h=maxf(96.,Settings.RECOVER_BUTTON/scale.y)
	return Rect2(928,544-h,320,h)

func row_rect(page,i):
	if page=="menu": return MENU[i]
	if page=="maps":
		if i==2: return Rect2(72,608,184,56)
		return Rect2(72+i*580,160,556,410)
	if page=="download": return Rect2(342+312*i,464,284,56)
	var layout=LAYOUT[page]
	var first=layout[0]
	if page=="result" and (r.rivals or r.laps>1): first=248+36*r.standings.size()
	return Rect2(LEFT,first+layout[1]*i,WIDTH,ROW_H)

func target(page,i):
	var rect=row_rect(page,i)
	if page==last_page and not r.testing and page not in ["maps","download"]:
		rect.position.y+=entering(group(page,i))*Settings.PAGE_TRAVEL
		if page=="menu" and i==0: rect.position.y+=push(i)
	return rect

func group(page,i):
	if page=="menu": return [1,2,3,3,3,3,4,4,0][i]
	return 1+mini(i,4)

func hit(page,p):
	for i in rows(page):
		if target(page,i).has_point(p): return i
	return -1

func previous(p):
	var rect=row_rect(r.screen,r.row)
	if r.screen=="settings": return p.x>=rect.end.x-200 and p.x<rect.end.x-144
	return p.x<rect.get_center().x

func weather_at(p):
	return clampi(floori((p.x-MENU[5].position.x)*3./MENU[5].size.x),0,2)

func replay_rect(i):
	return Rect2(702+i*127,598,120,82)

func press(i):
	pressed=i
	press_left=Settings.ROW_EASE

func push(i):
	return Settings.START_PRESS*smoothstep(0.,maxf(.001,Settings.ROW_EASE),press_left) if pressed==i else 0.

func arrow(x,y,side,c):
	var at=Vector2(x,y)
	draw_polyline(PackedVector2Array([at+Vector2(-5*side,-9),at+Vector2(4*side,0),at+Vector2(-5*side,9)]),c,3,true)

func item(i,text,value,icon):
	var rect=target(r.screen,i)
	var y=rect.position.y
	var f=smoothstep(0.,1.,focus_weights[i])
	if f>0.:
		draw_rect(rect,Color(PAPER,.13*f))
		draw_colored_polygon(PackedVector2Array([Vector2(LEFT+9,y+3),Vector2(LEFT+15,y+3),
			Vector2(LEFT+6,y+45),Vector2(LEFT,y+45)]),Color(SUN,f))
	elif value!="": box(LEFT,y+ROW_H,WIDTH,1,Color(PAPER,.12))
	var x=LEFT+16+8*f
	pic(icon,x,y+9,30,30)
	strong(x+46,y+32,text,22,PAPER.lerp(SUN,f))
	if value!="":
		arrow(316,y+24,-1,PAPER)
		arrow(464,y+24,1,PAPER)
		centre(331,y+32,118,value,BODY)

func car_icon():
	return CARS[r.index%4]

func weather_icon():
	return "weather_"+str(Weather.MODES[r.weather])

func difficulty_icon():
	return ["difficulty_easy","difficulty_medium","difficulty_hard"][r.difficulty]

func start_button():
	var rect=target("menu",0)
	var x=rect.position.x
	var y=rect.position.y
	var f=smoothstep(0.,1.,focus_weights[0])
	var shape=PackedVector2Array([Vector2(x+18,y),Vector2(x+402,y),Vector2(x+384,y+98),Vector2(x,y+98)])
	var top=SUN.lerp(PAPER,.23*f+(.14 if hover==0 else 0.))
	draw_polygon(shape,PackedColorArray([top,top,SUN,Color("ed833c")]))
	draw_line(shape[0],shape[1],Color(PAPER,.45+.5*f),3,true)
	if f>0.:
		draw_line(shape[3]+Vector2(0,7),shape[2]+Vector2(0,7),Color(PAPER,f),3,true)
	draw_texture_rect(start_mark,Rect2(x+44,y+25,157.5,48),false,DARK)
	draw_rect(Rect2(x+266,y+33,88,32),DARK,false,2.)
	centre(x+266,y+55,88,"ENTER",SMALL,DARK)
	for i in 2: arrow(x+228+i*12,y+49,1,Color(DARK,.32+.48*i))

func vehicle_card():
	var v=r.vehicles[r.index]
	var rect=MENU[1]
	var f=focus_weights[1]
	centre(rect.position.x,518,rect.size.x,v.name.to_upper(),40,PAPER.lerp(SUN,f))
	for side in [-1,1]:
		var x=rect.get_center().x+side*198
		box(x-26,480,52,50,Color(PAPER,.1+.16*f))
		arrow(x,505,side,PAPER.lerp(SUN,f))
	if not v.has("stats"): return
	for i in 3:
		var x=610+175*i
		var val=v.stats[["power","grip","weight"][i]]
		label(x,562,["Power","Grip","Mass"][i],SMALL,MUTED)
		right(x+148,562,str(val)+[" hp",""," kg"][i],SMALL)
		gauge(x,573,148,float(val)/[210,108,2250][i])

func strip():
	box(72,602,1136,1,TRACK)
	var weather=MENU[5]
	for i in 3:
		var x=weather.position.x+i*88
		var selected=i==r.weather
		box(x+2,632,84,47,Color(PAPER,.19 if selected else .055))
		pic("weather_"+str(Weather.MODES[i]),x+27,638,34,34)
		if selected: box(x+2,676,84,3,SUN)
	centre(72,626,264,str(Weather.MODES[r.weather]).to_upper(),SMALL,SUN if r.row==5 else MUTED)
	var values=[str(r.rivals) if r.rivals else "Time trial",Settings.DIFFICULTY[r.difficulty].title,str(r.laps)]
	for i in 3:
		var rect=MENU[i+2]
		var x=rect.position.x
		var w=rect.size.x
		var c=PAPER.lerp(SUN,focus_weights[i+2])
		box(x-25,621,1,56,TRACK)
		centre(x,627,w,["RIVALS","DIFFICULTY","LAPS"][i],SMALL,MUTED)
		centre(x,671,w,values[i],30,c)
		arrow(x+22,660,-1,c)
		arrow(x+w-22,660,1,c)
	if r.row in [2,3,4,5]:
		var rect=MENU[r.row]
		box(rect.position.x,601,rect.size.x,3,SUN)

func lower_edge(window,top):
	top-=.65*(window.end.y-720)
	draw_texture_rect(foot,Rect2(window.position.x,top,window.size.x,window.end.y-top),false)

func menu(window):
	draw_texture_rect(edge,Rect2(window.position,Vector2(760-window.position.x,window.size.y)),false)
	lower_edge(window,366)
	rise(0)
	masthead()
	reset_draw()
	start_button()
	rise(1)
	pic("record",84,505,26,26)
	label(120,526,"Best  "+(stamp(r.menu_best) if r.menu_best else "—"),BODY)
	pic("laps",274,505,26,26)
	label(310,526,"Lap  "+(stamp(r.menu_lap) if r.menu_lap else "—"),BODY)
	if r.row==1:
		var spec=r.vehicles[r.index]
		label(84,557,spec.get("description",""),SMALL,MUTED)
		if spec.has("stats"):
			var top=roundi(spec.stats.top_speed*(.62137 if r.prefs[3] else 1.))
			label(84,581,"Top speed    %d %s"%[top,r.OPTIONS[3][r.prefs[3]]],SMALL)
	elif r.row==3:
		var hints=["Slower rivals, lighter damage and repairs","Rivals block and bump. No repairs","Fast rivals can box you in. Heavy damage"]
		label(84,564,hints[r.difficulty],SMALL,SUN)
	elif r.row==5 and Weather.mode==&"rain":
		pic("rain_lamps",84,550,26,26)
		label(120,572,"Lamps on",SMALL)
	else:
		label(84,564,"Arrows / WASD steer cleanly. SPACE + left / right to drift.",SMALL)
	rise(2)
	vehicle_card()
	rise(3)
	strip()
	rise(4)
	for i in [6,7,8]:
		draw_rect(MENU[i],DARK.lerp(Color("694427"),focus_weights[i]))
		if r.row==i: box(MENU[i].position.x,87,MENU[i].size.x,3,SUN)
	pic("icon_map" if textures.has("icon_map") else "checkpoint",84,46,32,32)
	label(126,69,"Change map     M",19)
	arrow(312,62,1,SUN)
	pic("settings",1163,45,34,34)
	pic("keyboard",980,46,32,32)
	label(1020,69,"Controls   K",19)
	reset_draw()

func maps(window):
	draw_rect(window,Color(DARK,.92))
	stripes(80,92)
	strong(136,114,"CHOOSE MAP",TITLE)
	for i in cards.size():
		var card=cards[i]
		var id=World.MAPS[i]
		var rect=target("maps",i)
		var x=rect.position.x
		var selected=r.row==i
		var active=World.map_id==id
		draw_rect(rect,Color("1a2d39"))
		var photo=textures.get(id,photos.get(&"clear"))
		if photo:
			draw_texture_rect(photo,Rect2(x,160,556,313),false)
			draw_texture_rect(foot,Rect2(x,253,556,220),false)
		if active:
			box(x+18,178,124,32,DARK)
			centre(x+18,201,124,"CURRENT",SMALL,SUN)
		elif id=="deosai" and not World.installed(id) and OS.has_feature("web"):
			var mb=JavaScriptBridge.get_interface("window").rallyMap.total/1000000.
			box(x+18,178,176,32,DARK)
			centre(x+18,201,176,"GET  %.1f MB"%mb,SMALL)
		if textures.has("title_"+id):
			pic("title_"+id,x+24,364,372,93)
		else:
			strong(x+24,438,str(card.title).to_upper(),42)
		strong(x+24,507,"%.2f KM"%(card.length*.001),24)
		label(x+168,506,str(card.difficulty).to_upper(),20,SUN if id=="deosai" else AHEAD)
		var best=r.records.get_value("records",r.save_path(id).get_file(),Vector2.ZERO).x
		if active: best=r.menu_best
		pic("record",x+24,520,26,26)
		label(x+62,542,"Best  "+(stamp(best) if best else "--:--.--"),20,MUTED)
		if selected:
			draw_rect(rect,SUN,false,4)
			arrow(x+520,519,1,SUN)
	var back=target("maps",2)
	draw_rect(back,ROW if r.row!=2 else TRACK)
	pic("back",86,620,32,32)
	label(132,645,"Back",BODY,SUN if r.row==2 else PAPER)
	cap("ARROWS","Select map",802,630,80)
	cap("ENTER","Confirm",1024,630,80)

func download(window):
	draw_rect(window,Color(DARK,.96))
	stripes(346,220)
	strong(402,244,"DEOSAI PLAINS",TITLE)
	var error=r.download_error
	var ratio=float(r.download_bytes)/maxi(1,r.download_size)
	if error:
		strong(342,316,"Download interrupted",28,SUN)
		draw_multiline_string(font,Vector2(342,364),error,HORIZONTAL_ALIGNMENT_LEFT,596,BODY,3,PAPER)
	else:
		var loading=r.mounting or ratio>=1.
		label(342,334,"Preparing the map" if loading else "Downloading map")
		if r.download_size and not loading:
			right(938,334,"%.1f / %.1f MB"%[r.download_bytes*1e-6,r.download_size*1e-6],BODY)
		gauge(342,364,596,1. if loading else ratio)
	if r.mounting: return
	for i in rows("download"):
		var rect=target("download",i)
		draw_rect(rect,SUN if i==r.row else ROW)
		centre(rect.position.x,501,284,"Retry" if error and i==0 else "Cancel",BODY,DARK if i==r.row else PAPER)

func controls():
	heading("CONTROLS",116)
	for i in MENU_KEYS.size():
		rise(1+i/3)
		var key=MENU_KEYS[i]
		var y=163+i*34
		cap(key[0],key[1],72,y-16,122)
		right(488,y,key[2],SMALL,MUTED)
	reset_draw()
	item(0,"Back","","back")

func stage_background(window):
	var photo=photos.get(Weather.MODES[r.weather])
	if not photo:
		draw_rect(window,Color("061a25"))
		return
	var k=maxf(window.size.x/photo.get_width(),window.size.y/photo.get_height())
	k*=1.+Settings.STAGE_ZOOM*smoothstep(0.,maxf(.001,Settings.STAGE_DRIFT),zoom_time)
	var crop=window.size/k
	draw_texture_rect_region(photo,window,Rect2((photo.get_size()-crop)*.5,crop))
	draw_texture_rect(wash,window,false)

func stage_card():
	rise(0)
	var progress=r.stage_progress
	var step=(road.size()-1)*progress
	var end=mini(floori(step),road.size()-2)
	var at=road[end].lerp(road[end+1],step-end)
	draw_polyline(road,DARK,12,true)
	draw_polyline(road,PAPER,6,true)
	if step>0.:
		var travelled=road.slice(0,end+1)
		if travelled[-1]!=at: travelled.append(at)
		if travelled.size()>1: draw_polyline(travelled,SUN,7,true)
	for i in gates.size():
		var p=gates[i]
		var tag=p+tags[i]
		draw_line(p,tag,DARK,3,true)
		draw_circle(p,8,DARK)
		draw_circle(p,5,SUN if progress>=Track.checkpoints[i]/Track.length else PAPER)
		draw_circle(tag,17,DARK,true,-1.,true)
		draw_string(bold,tag+Vector2(-16,7),str(i) if i else "S",HORIZONTAL_ALIGNMENT_CENTER,32,BODY,PAPER)
	draw_circle(at,24,DARK,true,-1.,true)
	draw_arc(at,23,0,TAU,32,SUN,3,true)
	pic(car_icon(),at.x-17,at.y-17,34,34)
	rise(1)
	stripes(80,184)
	strong(136,198,World.map_data.title.to_upper(),BODY)
	strong(72,302,"%.2f"%(Track.length*.001),108)
	strong(312,302,"KM",42,SUN)
	rise(2)
	box(76,336,414,1,TRACK)
	pic(weather_icon(),76,360,32,32)
	label(122,385,Weather.MODES[r.weather].capitalize(),24)
	pic("rivals",284,360,32,32)
	label(330,385,"%d %s"%[r.rivals,"rival" if r.rivals==1 else "rivals"],24)
	rise(3)
	label(76,482,"Ready" if progress>=1. else "Preparing stage",BODY)
	right(490,482,"%d%%"%floori(progress*100),32,SUN)
	gauge(76,500,414,progress)
	if not OS.has_feature("web"): box(76+20*(1.-cos(r.stage_time*2.)),530,12,12,SUN)
	reset_draw()
	cap("ENTER","Skipping" if r.skip_dolly else "Skip intro",76,628)

func gap_color(t):
	var hundredths=roundi(t*100)
	return AHEAD if hundredths<0 else (BEHIND if hundredths>0 else MUTED)

func gap(t):
	return "%+.2f"%t if roundi(t*100)!=0 else "0.00"

func result_actions():
	item(0,"Restart","","retry")
	if r.can_replay(): item(1,"Watch replay","","replay")
	item(rows("result")-1,"Menu","","home")
	var y=target("result",rows("result")-1).end.y+16
	cap("ARROWS","Select",72,y,80)
	cap("ENTER","Confirm",288,y,80)

func classification():
	var bottom=row_rect("result",0).position.y-8

	var best=false
	var penalties=false
	var estimates=false
	for entry in r.standings:
		if entry.best>0.: best=true
		if entry.penalty: penalties=true
		if entry.estimate: estimates=true
	var medal=["gold","silver","bronze"][r.rank-1] if r.rank in [1,2,3] else "podium"
	pic("record" if r.record else "podium",72,56,32,32)
	label(120,80,"NEW RECORD" if r.record else "RACE COMPLETE",BODY,SUN)
	pic(medal,72,104,40,40)
	strong(120,136,"%d / %d"%[r.rank,r.standings.size()],TITLE)
	pic("stopwatch",264,104,40,40)
	strong(300,136,stamp(r.elapsed),TITLE)
	pic("laps",528,56,32,32)
	label(568,80,"%d %s"%[r.laps,"lap" if r.laps==1 else "laps"])
	pic(difficulty_icon(),680,56,32,32)
	label(720,80,Settings.DIFFICULTY[r.difficulty].title)
	pic(weather_icon(),528,104,32,32)
	label(568,128,Weather.MODES[r.weather].capitalize())
	box(64,161,800,1,TRACK)
	var extra=(int(not best)+int(not penalties))*48
	var car_x=344+extra
	var best_x=592 if penalties else 672
	label(80,192,"POS",SMALL,MUTED)
	label(136,192,"DRIVER",SMALL,MUTED)
	label(car_x,192,"CAR",SMALL,MUTED)
	if best: right(best_x,192,"BEST LAP",SMALL,MUTED)
	if penalties: right(688,192,"PEN",SMALL,MUTED)
	right(848,192,"TOTAL",SMALL,MUTED)
	for i in r.standings.size():
		var entry=r.standings[i]
		var y=226+i*36
		var ink=DARK if entry.player else (FINISHED if not entry.estimate and is_finite(entry.total) else PAPER)
		if entry.player: box(64,y-25,800,36,SUN)
		elif i%2: box(64,y-25,800,36,Color("ffffff09"))
		label(80,y,i+1,BODY,ink)
		label(136,y,entry.driver,BODY,ink)
		label(car_x,y,entry.model,BODY,ink)
		if best: right(best_x,y,stamp(entry.best) if entry.best else "—",BODY,ink)
		if penalties: right(688,y,"+%ds"%entry.penalty if entry.penalty else "—",SMALL,ink)
		var total=stamp(entry.total) if is_finite(entry.total) else "DNF"
		right(848,y,("~ " if entry.estimate else "")+total,BODY,ink)
	var notes=[]
	if estimates: notes.append("~ Estimated finish")
	if penalties: notes.append("Totals include penalties")
	label(72,bottom-12,"     /     ".join(notes),SMALL,MUTED)
	reset_draw()
	result_actions()

func result():
	rise(0)
	if r.rivals or r.laps>1:
		classification()
		return
	var best=r.pb.best>0
	pic("record" if r.record else "podium",72,56,32,32)
	label(120,80,"NEW RECORD" if r.record else "STAGE COMPLETE",BODY,SUN)
	pic("stopwatch",72,104,32,32)
	strong(120,132,stamp(r.elapsed),TITLE)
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
	box(64,187,432,1,TRACK)
	label(72,216,"SPLIT",SMALL,MUTED)
	right(248,216,"TIME",SMALL,MUTED)
	right(368,216,"PREV BEST" if r.record else "BEST",SMALL,MUTED)
	right(488,216,"GAP (s)",SMALL,MUTED)
	var count=r.run.splits.size()
	for i in count:
		var y=248+23*i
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
	reset_draw()
	result_actions()

func replay(window):
	var show=r.show
	var speed=roundi(show.car.speed_kmh()*(.62137 if r.prefs[3] else 1.0))
	lower_edge(window,470)
	rise(0)
	pic("replay",72,588,30,30)
	strong(114,612,"REPLAY",BODY,SUN)
	label(224,612,r.vehicles[r.index].name+"    /    "+Weather.MODES[r.weather].capitalize(),BODY)
	if hint_left>0:
		pic(SHOT_ICONS.get(show.shot,"camera"),484,588,30,30)
		label(526,612,show.NAMES[show.shot])
	strong(72,665,stamp(show.clock),40)
	strong(286,665,"%03d"%speed,40)
	label(372,665,r.OPTIONS[3][r.prefs[3]],BODY,MUTED)
	gauge(72,689,1136,show.clock/maxf(.01,show.length))
	reset_draw()
	for i in 4:
		var rect=replay_rect(i)
		draw_rect(rect,ROW)
		centre(rect.position.x,634,rect.size.x,["Camera","-10 s","+10 s","Back"][i],BODY)
		if help_left>0: centre(rect.position.x,662,rect.size.x,["C","LEFT","RIGHT","ESC"][i],SMALL,SUN)

func warning_bar(icon,text,y=32):
	panel(Rect2(944,y,304,56))
	pic(icon,960,y+12,32,32)
	label(1000,y+36,text,BODY,SUN)

func warnings():
	if r.audio.hazard:
		var icon={"ford":"ford","mud":"mud","rocks":"boulders","hairpin_left":"narrow","hairpin_right":"narrow","narrow":"narrow","crest":"altitude","bumps":"boulders"}[r.audio.hazard]
		warning_bar("icon_"+icon,r.audio.warning,166)
	if r.route.uncounted: warning_bar("lap_invalid","Lap not counted",96)
	if r.route.rim: warning_bar("edge","Turn back")
	elif r.missed: warning_bar("missed","Shortcut. Go back" if r.route.cut>=0. else "Missed checkpoint")
	elif r.route.river: warning_bar("river","In the river")
	elif r.wrong: warning_bar("wrong_way","Wrong way")
	elif r.flash>0 and not r.run.splits.is_empty():
		var split="Lap %d    "%(r.lap-1) if r.gate==1 else "CP %02d    "%(r.gate-1)
		warning_bar("laps" if r.gate==1 else "checkpoint",split+stamp(r.last_lap if r.gate==1 else r.run.splits[-1]-r.lap_start))
	if show_recover():
		var area=recover_rect()
		var y=area.get_center().y
		panel(area)
		pic("recover",960,y-16,32,32)
		label(1016,y-4,"RECOVER",BODY,SUN)
		label(1016,y+24,"R  /  X     +%d s"%Settings.RECOVER_PENALTY,BODY)

func wreck():
	rise(0)
	pic("wreck",72,192,48,48)
	strong(136,232,"WRECKED",TITLE,SUN)
	reset_draw()
	var first=rows("wreck")-2
	if first:
		label(72,272,"Repair to %d health    +%d s"%[Settings.REPAIR_HEALTH,Settings.REPAIR_PENALTY],BODY,MUTED)
		item(0,"Return to last checkpoint","","repair")
	item(first,"Restart race","","retry")
	item(first+1,"Menu","","home")

func notices(page):
	if hint_left>0. and last_mode>=0:
		panel(Rect2(536,632,208,56))
		pic(VIEW_ICONS[last_mode],552,644,32,32)
		label(600,668,VIEWS[last_mode])
	elif page=="drive" and guide_left>0.:
		panel(Rect2(358,630,564,58))
		centre(358,666,564,"Arrows / WASD   Drive     SPACE + left / right   Drift",BODY)
	if r.false_start and r.field.clock<Settings.START_WARNING:
		panel(Rect2(456,248,368,56))
		pic("false_start",472,260,32,32)
		label(520,284,"FALSE START     +%d seconds"%Settings.START_PENALTY,BODY,SUN)
	elif page=="count" and not r.auto:
		var pulled="staged_hand" in r.car and r.car.staged_hand
		panel(Rect2(408,248,464,48))
		pic("handbrake" if pulled else "start",424,256,32,32)
		label(464,280,"Release the handbrake at GO" if pulled else "Hold throttle to rev   /   Launch at GO")

func _draw():
	var page="drive" if r.screen=="finish" else r.screen
	var window=Rect2(-position/scale,get_viewport_rect().size/scale)
	if r.opening and r.warm_menu==1:
		for icon in textures: pic(icon,72,64,32,32)
		for texture in photos.values(): draw_texture_rect(texture,Rect2(72,64,32,32),false)
		for texture in [plate,wash,edge,foot,corner,title_mark,start_mark]: draw_texture_rect(texture,Rect2(72,64,32,32),false)
		for pt in [24,32,36,40,46,56,108]:
			strong(72,120,"01235.GO" if pt==108 else "0123456789:.AMRN",pt)
	if r.opening and not OS.has_feature("web"):
		stage_background(window)
		masthead()
		return
	if page in ["settings","pause","wreck","result","controls"]:
		var wide=page=="result" and (r.rivals or r.laps>1)
		var end=1200 if wide else 760
		draw_texture_rect(edge,Rect2(window.position,Vector2(end-window.position.x,window.size.y)),false)
	match page:
		"menu": menu(window)
		"maps": maps(window)
		"download": download(window)
		"loading":
			stage_background(window)
			stage_card()
		"drive","count","slow":
			if page=="drive": warnings()
			notices(page)
		"replay": replay(window)
		"settings":
			rise(0)
			heading("SETTINGS",116)
			reset_draw()
			for i in 8:
				item(i,["Quality","Resolution","Volume","Speed","Camera shake","Ghost","FPS","Voices"][i],r.OPTIONS[i][r.prefs[i]],SETTING_ICONS[i])
			item(8,"Back","","back")
		"controls": controls()
		"pause":
			rise(0)
			heading("STAGE PAUSED",210)
			reset_draw()
			for i in 4: item(i,["Resume","Restart","Settings","Main menu"][i],"",["resume","retry","settings","home"][i])
			cap("BACKSPACE","Restart",72,488)
			if r.back=="drive": cap("R","Recover  +%d s"%Settings.RECOVER_PENALTY,288,488)
			cap("K","Controls",72,530)
		"wreck": wreck()
		"result": result()
	if page in ["settings","pause","wreck"]:
		cap("ARROWS","Select",72,660,80)
		cap("ENTER","Confirm",288,660,80)
	if r.prefs[6] and page!="loading":
		var y=160 if page=="drive" and r.route.uncounted else (122 if page=="menu" else 96)
		box(1096,y,152,40)
		pic("fps",1104,y+4,32,32)
		label(1144,y+28,"%d FPS"%Engine.get_frames_per_second())
	if r.dip>0.: draw_rect(window,Color(DARK,smoothstep(0.,1.,r.dip)))
