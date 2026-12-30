extends Node
var r
var clips={}
var beds={}
var voice=AudioStreamPlayer.new()
var cue=AudioStreamPlayer.new()
var notes=[]
var index=0
const GROUPS=preload("res://event/event.gd").GROUPS

func _ready():
	add_child(voice)
	add_child(cue)
	if r.testing: return
	var names="theme crowd cheer2 cheer3 good_pace keep_pushing on_track well_done last_sector murmur flags river rain snow wind beep go get_ready tay_yaar shah_baash checkpoint new_record stage_complete crest bumps tightens".split(" ")
	for side in ["left_","right_"]:
		for i in range(1,7): names.append(side+str(i))
	for name in names:
		var path="res://audio/"+name+".ogg"
		if ResourceLoader.exists(path):
			clips[name]=load(path)
			if name in ["theme","crowd","cheer2","cheer3","murmur","flags","river","rain","snow","wind"]:
				var p=AudioStreamPlayer.new()
				p.stream=clips[name]
				p.stream.loop=true
				p.volume_db=-80
				add_child(p)
				beds[name]=p
	for s in range(100,4930,10):
		var k=Track.curvature_at(s)
		if abs(k)>.004 and abs(k)>=abs(Track.curvature_at(s-10)) and abs(k)>abs(Track.curvature_at(s+10)):
			if notes.is_empty() or s-notes[-1][0]>90:
				notes.append([s,("right_" if k>0 else "left_")+str(clampi(roundi(6.5-abs(k)*140),1,6))])
			elif abs(k)>abs(Track.curvature_at(notes[-1][0]))*1.6:
				notes.append([s,"tightens"])
	for s in [620,1290,1780,3560,4180]: notes.append([s,"crest"])
	for s in [980,3860]: notes.append([s,"bumps"])
	notes.sort_custom(func(a,b): return a[0]<b[0])

func seek(s):
	index=0
	while index<notes.size() and notes[index][0]<s: index+=1

func reset():
	index=0
	voice.stop()

func play(key,speech=false):
	if not clips.has(key) or (speech and not r.prefs[7]): return
	var p=voice if speech else cue
	p.stream=clips[key]
	p.volume_db=0 if speech else -12
	p.play()

func _process(dt):
	if r.testing: return
	if not r.prefs[7]: voice.stop()
	var speed=absf(r.car.speed_kmh())/3.6 if r.car else 0.0
	if r.screen=="drive" and index<notes.size() and r.progress+maxf(32,speed*3.2)>=notes[index][0]:
		if r.progress>notes[index][0]+5: index+=1
		elif not voice.playing:
			play(notes[index][1],true)
			index+=1
	var dist=5000.0
	var variant=0
	for i in GROUPS.size():
		var gap=absf(wrapf(GROUPS[i][0]-r.progress,-2500,2500))
		if gap<dist:
			dist=gap
			variant=i%3
	var near=1.0-smoothstep(10,90,dist)
	var gain={"theme":.75 if r.screen=="menu" else 0.0,"crowd":0,"cheer2":0,"cheer3":0,
		"murmur":near*.58,"flags":near*.5,"river":.75*(1-smoothstep(150,300,absf(r.progress-545))),
		"rain":Weather.wetness,"snow":Weather.snow*.76,"wind":minf(1,.18+speed*.028)}
	gain[["crowd","cheer2","cheer3"][variant]]=near*minf(1,speed*.065)
	for key in beds:
		var target=gain[key] if key=="theme" or r.screen in ["drive","sweep","count","result","replay"] else 0.0
		var p=beds[key]
		var gain_now=lerpf(db_to_linear(p.volume_db),target,minf(dt*5,1))
		p.volume_db=linear_to_db(maxf(.0001,gain_now))
		if target>0 and not p.playing: p.play()
		elif gain_now<.001 and p.playing: p.stop()

func shutdown():
	set_process(false)
	for p in get_children(): p.stop()

func _exit_tree():
	shutdown()
