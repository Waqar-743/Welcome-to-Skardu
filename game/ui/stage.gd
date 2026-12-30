extends Control
const INK=Color("092331f2")
const PAPER=Color("fff2d9")
const SUN=Color("ff9b49")
const MUTED=Color("aac2c4")
# First row, vertical pitch and row count. Drawing and pointer input share these.
const LAYOUT={"menu":[310,55,4],"settings":[165,53,9],"pause":[260,54,4],"result":[504,49,3]}
var r
var font
var urdu
var textures={}
var route=PackedVector2Array()
var shade=GradientTexture2D.new()
var bounds: Rect2
var factor: float

func _ready():
	if r.testing:
		set_process(false)
		hide()
		return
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
	for key in "weather_clear weather_rain weather_snow settings jeep pickup suv car camera gearbox ghost volume gold silver bronze stopwatch".split(" "):
		var path="res://ui/icon_"+key+".webp"
		if ResourceLoader.exists(path): textures[key]=load(path)
	bounds=Rect2(Vector2(Track.points[0].x,Track.points[0].z),Vector2.ZERO)
	for p in Track.points: bounds=bounds.expand(Vector2(p.x,p.z))
	factor=154.0/maxf(bounds.size.x,bounds.size.y)
	for i in range(0,Track.points.size(),6): route.append(dot_at(Track.points[i]))
	route.append(route[0])

func dot_at(p):
	return Vector2(124,603)+(Vector2(p.x,p.z)-bounds.get_center())*factor

func _process(_dt):
	var size_px=get_viewport_rect().size
	scale=Vector2.ONE*minf(size_px.x/1280,size_px.y/720)
	position=(size_px-Vector2(1280,720)*scale)*.5
	queue_redraw()

func box(x,y,w,h,c=INK):
	draw_rect(Rect2(x,y,w,h),c)

func pic(name,x,y,w,h):
	if textures.has(name): draw_texture_rect(textures[name],Rect2(x,y,w,h),false)

func label(x,y,s,pt=20,c=PAPER):
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,pt,c)

func stamp(t):
	var h=roundi(t*100)
	return "%02d:%02d.%02d"%[h/6000,h/100%60,h%100]

func hit(page,p):
	var layout=LAYOUT[page]
	for i in layout[2]:
		if Rect2(74,layout[0]+layout[1]*i,412,46).has_point(p): return i
	return -1

func previous(p):
	return p.x>=298 and p.x<356

func item(i,text,value="",icon=""):
	var layout=LAYOUT[r.screen]
	var y=layout[0]+i*layout[1]
	var selected=r.row==i
	box(74,y,412,46,SUN if selected else Color("193c4a"))
	pic(icon,86,y+7,32,32)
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

func _draw():
	var page=r.screen
	if page in ["drive","count","sweep","result","replay","pause"]:
		draw_texture_rect(shade,Rect2(-position/scale,get_viewport_rect().size/scale),false)
	if page in ["drive","count"]:
		box(30,28,244,98)
		label(44,69,stamp(r.elapsed),34)
		label(45,103,"CP  %02d / %02d"%[r.gate-1,Track.checkpoints.size()-1],17,MUTED)
		if r.pb.best: label(167,103,"%+.2f"%r.diff,18,SUN if r.diff>0 else Color("84efbf"))
		box(30,510,188,188)
		draw_polyline(route,MUTED,3,true)
		if r.ghost.visible: draw_circle(dot_at(r.ghost.position),5,PAPER)
		draw_circle(dot_at(r.car.position),6,SUN)
		box(1012,594,238,104)
		label(1027,656,"%03d"%roundi(r.car.speed_kmh()*(.62137 if r.prefs[3] else 1.0)),52)
		label(1126,654,r.OPTIONS[3][r.prefs[3]],17)
		label(1190,649,("M" if r.car.manual else "A")+str(r.car.gear) if r.car.gear>0 else ("R" if r.car.gear<0 else "N"),25,SUN)
		box(1029,674,203,6,Color("445962"))
		box(1029,674,203*clampf(r.car.rpm/r.car.redline,0,1),6,SUN)
		var warning=("Off course    Press R  (+5 s)" if r.off_course else "Missed gate    Press R  (+5 s)") if r.missed else ("WRONG WAY" if r.wrong else ("RETURN TO COURSE" if r.outside>0 else ""))
		if r.in_river: warning="In the river    Press R  (+5 s)"
		elif page=="drive" and r.car.basis.y.y<.3 and r.car.speed_kmh()<15: warning="Rolled over    Press R  (+5 s)"
		if warning:
			box(958,28,292,50)
			label(975,61,warning,20,SUN)
		elif r.flash>0:
			box(958,28,292,50)
			label(975,61,"CP %02d    "%(r.gate-1)+stamp(r.run.splits[-1]),22)
		if page=="count" or r.elapsed<.65:
			box(575,166,130,90)
			label(601 if page=="drive" else 622,235,"GO" if page=="drive" else str(ceili(r.countdown)),60,SUN)
	elif page=="replay":
		var wide=get_viewport_rect().size.x/scale.x
		var tall=get_viewport_rect().size.y/scale.y
		var left=-position.x/scale.x
		var over=-position.y/scale.y
		box(left,over,wide,46,Color.BLACK)
		box(left,over+tall-46,wide,46,Color.BLACK)
		draw_circle(Vector2(40,over+23),6,Color("d8412f"))
		label(56,over+30,"REPLAY    "+stamp(r.show.clock)+"    "+r.vehicles[r.index].name,18)
		label(1040,over+30,r.show.NAMES[r.show.choice if r.show.choice else 0],18,MUTED)
		label(40,over+tall-16,"C   Camera        LEFT / RIGHT   10 seconds        ESC   Back",16,MUTED)
	elif page!="sweep":
		if page=="menu" and r.preview and r.row in [1,2]:
			if r.row==1: vehicle_card()
		elif page in ["menu","loading","settings"]:
			box(-2000,-2000,5280,4720)
			pic("web/loading.jpg",0,0,1280,720)
		box(44,34,472,652)
		box(44,34,472,6,SUN)
		pic("web/icon.png",74,68,66,66)
		label(156,92,"SARFARANGA RALLY",30)
		draw_string(urdu,Vector2(158,128),"سرفرنگا ریلی",HORIZONTAL_ALIGNMENT_LEFT,-1,27,SUN)
		if page=="menu":
			label(76,210,"SKARDU     /     COLD DESERT",19,MUTED)
			label(73,259,"5.00 km    TIME TRIAL",32)
			label(76,289,"BEST    "+(stamp(r.menu_best) if r.menu_best else "—"),18,SUN)
			item(0,"START STAGE","","stopwatch")
			item(1,"Vehicle",r.vehicles[r.index].name,["jeep","suv","pickup","car"][r.index%4])
			item(2,"Weather",Weather.MODES[r.weather].capitalize(),"weather_"+Weather.MODES[r.weather])
			item(3,"Settings","","settings")
			label(76,552,r.vehicles[r.index].get("description",""),15,MUTED)
			label(76,582,"WASD   Drive      SPACE   Handbrake",18)
			label(76,611,"C  Camera     M  Gearbox     Q/E  Shift     H  Horn",17)
		elif page=="settings":
			for i in 8:
				item(i,["Quality","Resolution","Volume","Speed","Camera shake","Ghost","FPS","Voices"][i],r.OPTIONS[i][r.prefs[i]],["","","volume","","camera","ghost","",""][i])
			item(8,"Back")
		elif page=="pause":
			label(75,216,"STAGE PAUSED",32)
			for i in 4: item(i,["Resume","Restart","Settings","Main menu"][i])
			label(76,548,"R   Recover  +5 s      Backspace   Restart",17)
		elif page=="loading": label(76,348,"PREPARING STAGE",28)
		else:
			pic("gold" if r.record else "silver",398,157,76,76)
			label(74,187,"NEW RECORD" if r.record else "STAGE COMPLETE",26,SUN)
			label(74,235,stamp(r.elapsed),41)
			if r.pb.best: label(284,231,"%+.2f s"%r.diff,23)
			for i in r.run.splits.size():
				label(76,266+22*i,"CP %02d"%(i+1) if i<9 else "FINISH",17,MUTED)
				label(200,266+22*i,stamp(r.run.splits[i]),18)
				if r.pb.best: label(345,266+22*i,"%+.2f"%(r.run.splits[i]-r.pb.splits[i]),17,SUN)
			label(76,490,"Penalty   +%d s"%r.penalty,17)
			item(0,"Retry")
			item(1,"Watch replay","","camera")
			item(2,"Main menu")
		label(76,663,"ARROWS   Select      ENTER   Confirm      Scroll or click",15,MUTED)
	if r.prefs[6]:
		box(1118,90,132,36)
		label(1134,115,"%d FPS"%Engine.get_frames_per_second(),18,SUN)
