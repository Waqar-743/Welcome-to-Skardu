extends Node
const BANDS := Settings.SOUND_DRIVE_BANDS
const MOTORS := ["motor960","motor2160","motor3600","motor5040"]
const RIVAL := "motor3600"
static var ranked := -1
var audible := true:
	set(value):
		audible = value
		if not value: _select(false,false)
var primary := false
var nearby := false
var distance_gain := 0.
var load_factor := 0.
var compression := 0.
var voices := {}
var car
var filter := AudioEffectLowPassFilter.new()
var bus: StringName
var cockpit := false

func _ready() -> void:
	car = get_parent()
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	add_to_group("car_sounds")
	if "effects_level" in car and car.effects_level<2:
		var motor := AudioStreamPlayer.new()
		var loop: AudioStreamWAV = load("res://vehicles/"+RIVAL+".wav")
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = int(loop.get_length()*loop.mix_rate)
		motor.stream = loop
		motor.volume_db = -80
		add_child(motor)
		voices[RIVAL] = motor
		return
	bus = "Car"+str(get_instance_id())
	AudioServer.add_bus()
	var idx := AudioServer.bus_count-1
	AudioServer.set_bus_name(idx,bus)
	AudioServer.add_bus_effect(idx,filter)
	AudioServer.set_bus_effect_enabled(idx,0,false)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = Settings.SOUND_DRIVE_CEILING
	AudioServer.add_bus_effect(idx,limiter)
	AudioServer.set_bus_effect_enabled(idx,1,false)
	for key in ["motor960","motor2160","motor3600","motor5040","intake","wind","gravel","skid","whine","horn","thump","crash","clunk","scrape"]:
		var p := AudioStreamPlayer.new()
		var source: String = "gravel" if key=="scrape" else key
		var wave: AudioStreamWAV = load("res://vehicles/"+source+".wav")
		p.stream = wave
		add_child(p)
		p.bus = bus
		voices[key] = p
		if key not in ["thump","crash","clunk"]:
			wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wave.loop_end = int(wave.get_length()*wave.mix_rate)
			p.volume_db = -80
	car.landed.connect(func(x: float): effect("thump",x*Settings.SOUND_DRIVE_THUMP))
	car.hit.connect(func(x: float): effect("crash",x*Settings.SOUND_DRIVE_CRASH))
	car.gear_changed.connect(func(_g: int): effect("clunk",Settings.SOUND_DRIVE_SHIFT))

func _exit_tree() -> void:
	if bus != &"":
		AudioServer.remove_bus(AudioServer.get_bus_index(bus))

func _select(full: bool,close: bool) -> void:
	if primary==full and nearby==close: return
	primary = full
	nearby = close
	if bus!=&"":
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(bus),1,full)
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(bus),0,full and cockpit)
	for key in voices:
		var p: AudioStreamPlayer = voices[key]
		if full or (close and key==RIVAL):
			if key not in ["thump","crash","clunk","scrape"] and not p.playing:
				p.volume_db = -80
				p.play()
		else:
			p.stop()

# One scan for all cars. A broadcast replay has no driving camera or command.
func _rank(camera: Camera3D) -> void:
	ranked = Engine.get_process_frames()
	var sounds := get_tree().get_nodes_in_group("car_sounds")
	var focus: Node3D = camera.target if camera and "target" in camera else null
	if not is_instance_valid(focus):
		for node in sounds:
			if node.can_process() and node.car.is_visible_in_tree() and ("command" not in node.car or node.car.command == null):
				focus = node.car
				break
	var origin := focus.global_position if is_instance_valid(focus) else (camera.global_position if camera else Vector3.ZERO)
	var first: Node
	var second: Node
	var best := Settings.SOUND_DRIVE_RANGE
	var next := best
	for node in sounds:
		if node.car==focus or not node.audible or not node.can_process() or not node.car.is_visible_in_tree(): continue
		var dist := origin.distance_to(node.car.global_position)
		node.distance_gain = 1.-smoothstep(0.,Settings.SOUND_DRIVE_RANGE,dist)
		if dist<best:
			second = first
			next = best
			first = node
			best = dist
		elif dist<next:
			second = node
			next = dist
	for node in sounds:
		node._select(node.bus!=&"" and node.audible and node.car==focus and node.can_process(),node==first or node==second)

func effect(key: String,gain: float) -> void:
	if not primary or not audible: return
	voices[key].volume_linear = minf(Settings.SOUND_DRIVE_FX,gain)*Settings.SOUND_DRIVE_GAIN
	voices[key].play()

func mix_layer(key: String,gain: float,pitch: float) -> void:
	var player: AudioStreamPlayer = voices[key]
	player.volume_linear = clampf(gain,.0001,Settings.SOUND_DRIVE_MAX)*Settings.SOUND_DRIVE_GAIN
	player.pitch_scale = clampf(pitch,Settings.SOUND_DRIVE_LOW,Settings.SOUND_DRIVE_HIGH)

func _process(dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if ranked!=Engine.get_process_frames(): _rank(camera)
	if nearby:
		mix_layer(RIVAL,distance_gain*Settings.SOUND_DRIVE_RIVAL,car.rpm/BANDS[2])
	if not primary: return
	var rub: float = car.damage.scrape if "damage" in car and car.controls_enabled else 0.
	var scrape: AudioStreamPlayer = voices.scrape
	if rub>0.:
		mix_layer("scrape",rub*Settings.SCRAPE_GAIN,Settings.SCRAPE_PITCH+rub)
		if not scrape.playing: scrape.play()
	elif scrape.playing: scrape.stop()
	var inside: bool = camera != null and "mode" in camera and camera.mode in [2,4]
	if cockpit != inside:
		cockpit = inside
		filter.cutoff_hz = Settings.SOUND_DRIVE_CABIN
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(bus),0,cockpit)
	var speed: float = car.speed_kmh()/Settings.SOUND_DRIVE_SPEED
	load_factor = lerpf(load_factor,car.throttle,1.-exp(-dt*Settings.SOUND_DRIVE_LOAD))
	var shift: float = car.shift_timer/Settings.DRIVE_SHIFT if "shift_timer" in car else 0.
	var coast := (1.-load_factor)*minf(1.,speed)*Settings.SOUND_DRIVE_RUMBLE
	var level := Settings.SOUND_DRIVE_BASE+load_factor*Settings.SOUND_DRIVE_PULL+coast
	level *= 1.-shift*Settings.SOUND_DRIVE_DIP
	for i in 4:
		var diff: float = car.rpm-BANDS[i]
		var j := clampi(i if diff>=0. else i-1,0,2)
		var stride: float = BANDS[j+1]-BANDS[j]
		var blend := sqrt(maxf(0.,1.-absf(diff)/stride))
		mix_layer(MOTORS[i],blend*level,car.rpm/BANDS[i])
	mix_layer("intake",load_factor*Settings.SOUND_DRIVE_INTAKE*(1.-shift),car.rpm/Settings.SOUND_DRIVE_INTAKE_RPM)
	mix_layer("wind",speed*speed*Settings.SOUND_DRIVE_WIND,Settings.SOUND_DRIVE_WIND_PITCH+speed*Settings.SOUND_DRIVE_WIND_RISE)
	var dirt: float = car.surface if "surface" in car else smoothstep(Track.half_width-Settings.DRIVE_EDGE,Track.half_width+Settings.DRIVE_EDGE,absf(Track.lateral_at(car.position.x,car.position.z)))
	var roll := lerpf(Settings.SOUND_DRIVE_ROLL,Settings.SOUND_DRIVE_GRAVEL,dirt)
	var squeal := lerpf(Settings.SOUND_DRIVE_SKID,Settings.SOUND_DRIVE_SKID_SOFT,dirt)
	mix_layer("gravel",speed*roll if car.on_ground else 0.,lerpf(Settings.SOUND_DRIVE_ROAD_PITCH,Settings.SOUND_DRIVE_SAND_PITCH,dirt)+speed)
	mix_layer("skid",car.slip*squeal if car.on_ground else 0.,lerpf(Settings.SOUND_DRIVE_SKID_PITCH,Settings.SOUND_DRIVE_SOFT_PITCH,dirt)+speed*Settings.SOUND_DRIVE_SKID_RISE)
	mix_layer("whine",speed*Settings.SOUND_DRIVE_WHINE,Settings.SOUND_DRIVE_WHINE_PITCH+speed*Settings.SOUND_DRIVE_WHINE_RISE)
	mix_layer("horn",Settings.SOUND_DRIVE_HORN if Input.is_action_pressed("horn") else 0.,1.)
	var travel: PackedFloat32Array = car.travel
	var bump := maxf(maxf(travel[0],travel[1]),maxf(travel[2],travel[3]))
	if bump>Settings.SOUND_DRIVE_BUMP and compression<=Settings.SOUND_DRIVE_BUMP and not voices["thump"].playing:
		effect("thump",bump*Settings.SOUND_DRIVE_PUNCH)
	compression = bump
