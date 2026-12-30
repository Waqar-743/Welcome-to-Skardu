extends Node
const BANDS := [960,2160,3600,5040]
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
	bus = "Car"+str(get_instance_id())
	AudioServer.add_bus()
	var idx := AudioServer.bus_count-1
	AudioServer.set_bus_name(idx,bus)
	AudioServer.add_bus_effect(idx,filter)
	AudioServer.set_bus_effect_enabled(idx,0,false)
	for key in ["motor960","motor2160","motor3600","motor5040","intake","wind","gravel","skid","whine","horn","thump","crash","clunk"]:
		var p := AudioStreamPlayer.new()
		var wave: AudioStreamWAV = load("res://vehicles/"+key+".wav")
		p.stream = wave
		add_child(p)
		p.bus = bus
		voices[key] = p
		if key not in ["thump","crash","clunk"]:
			wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wave.loop_end = int(wave.get_length()*wave.mix_rate)
			p.volume_db = -80
			p.play()
	car.landed.connect(func(x): effect("thump",x*.07))
	car.hit.connect(func(x): effect("crash",x*.075))
	car.gear_changed.connect(func(_g): effect("clunk",.21))

func _exit_tree() -> void:
	if bus != &"":
		AudioServer.remove_bus(AudioServer.get_bus_index(bus))

func effect(key: String,gain: float) -> void:
	voices[key].volume_linear = minf(.78,gain)
	voices[key].play()

func mix_layer(key: String,gain: float,pitch: float) -> void:
	var player: AudioStreamPlayer = voices[key]
	player.volume_linear = clampf(gain,.0001,.68)
	player.pitch_scale = clampf(pitch,.45,2.4)

func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var inside: bool = camera != null and "mode" in camera and camera.mode in [2,4]
	if cockpit != inside:
		cockpit = inside
		filter.cutoff_hz = 1280
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(bus),0,cockpit)
	var speed: float = car.speed_kmh()/120.
	var load_factor: float = car.throttle
	for i in 4:
		var diff: float = car.rpm-BANDS[i]
		var stride: float = 1200 if i==0 or (i==1 and diff<0) else 1440
		var blend := sqrt(maxf(0,1.-absf(diff)/stride))
		mix_layer("motor"+str(BANDS[i]),blend*(.22+load_factor*.21),car.rpm/BANDS[i])
	mix_layer("intake",load_factor*.15,car.rpm/3300.)
	mix_layer("wind",speed*speed*.27,.64+speed*.59)
	mix_layer("gravel",speed*(.18+car.sand*.29) if car.on_ground else 0.,.62+speed)
	mix_layer("skid",minf(speed*3.,1.)*car.slip*.28,.79+speed*.31)
	mix_layer("whine",speed*.042,.47+speed*1.48)
	mix_layer("horn",.29 if Input.is_action_pressed("horn") else 0.,1.)
