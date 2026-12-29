extends Node
## Mono buffers are synthesized once. Gameplay only changes mix and playback rate.
const RATE = 12000
var rng := RandomNumberGenerator.new()
var voices := {}
var world
var player
var wait := 0.0
var foot := 0.0
var water_wait := 0.0
var river := 0.0
var bazaar: Vector3

func _ready():
	add_to_group("audio_director")
	world = get_node("/root/World")
	bazaar = world.landmark("skardu_bazaar").pos
	rng.seed = 8328
	for key in ["wind","river","market","jeep","bike","theme","click","road","sand","grass","gravel","rock","water"]:
		var loop: bool = key in ["wind","river","market","jeep","bike","theme"]
		var duration := 12.0 if key=="theme" else (2.0 if loop else 0.16)
		var voice := AudioStreamPlayer.new()
		voice.stream = synth(key,duration,loop)
		voice.volume_db = -60 if loop else -16
		voice.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(voice)
		voices[key] = voice
		if loop:
			voice.play()
	process_mode = Node.PROCESS_MODE_ALWAYS

func synth(key: String, duration: float, loop: bool) -> AudioStreamWAV:
	var total := roundi(RATE*duration)
	var bytes := PackedByteArray()
	bytes.resize(total*2)
	var filtered := 0.0
	var notes := [0,7,9,4,2,7,12,9,7,4,2,0]
	var grain: float = {"sand":0.1,"grass":0.23,"rock":0.9,"road":0.68,"water":0.36}.get(key,0.48)
	for i in total:
		var t := float(i)/RATE
		var a := TAU*t
		var noise := rng.randf_range(-1,1)
		var sample := 0.0
		match key:
			"wind":
				filtered = lerpf(filtered,noise,0.045)
				sample = filtered*(1.6+0.7*sin(a*0.5))
			"river":
				filtered = lerpf(filtered,noise,0.4)
				sample = filtered*0.7+noise*0.15
			"market":
				filtered = lerpf(filtered,noise,0.17)
				for j in 4:
					var phase := a*(117+j*35)+3*sin(a*(j+1.5))
					sample += (sin(phase)+0.35*sin(phase*3))*(1+sin(a*(j+2.5)))*0.044
				sample += filtered*0.6
			"bike","jeep":
				var phase := a*(32 if key=="jeep" else 51)
				sample = 0.32*sin(phase)+0.24*sin(phase*2)+0.12*sin(phase*4)+noise*(0.08+0.06*sin(phase))
			"theme":
				# Overlapping plucks with a lightly detuned second string.
				for j in 3:
					var age := fmod(t,1.0)+j
					var n: int = notes[(int(t)-j+12)%12]
					var phase := TAU*age*220*pow(2.0,n/12.0)
					var env := (1-exp(-age*80))*exp(-age*1.9)
					sample += env*(0.35*sin(phase)+0.18*sin(phase*1.003)+0.11*sin(phase*2)*exp(-age*4))
			"click":
				sample = sin(a*760)*exp(-t*85)
			_:
				filtered = lerpf(filtered,noise,grain)
				sample = (0.4*sin(a*92)+filtered)*exp(-t*26)*(1-exp(-t*600))
		if key in ["wind","river","market"]:
			sample *= minf(1,minf(t,duration-t)*40)
		bytes.encode_s16(i*2,roundi(clampf(sample,-1,1)*32767))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = total
	return wav

func click():
	voices.click.play()

func mix_level(key, gain):
	var voice = voices[key]
	voice.volume_linear = lerpf(voice.volume_linear,gain,0.32)
	voice.stream_paused = gain==0 and voice.volume_linear<0.001

func _process(delta):
	wait -= delta
	if wait>0:
		return
	wait = 0.1
	var menu = get_tree().get_first_node_in_group("main_menu")
	var title: bool = is_instance_valid(menu) and menu.visible
	mix_level("theme",0.36 if title else 0.0)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	if title or not is_instance_valid(player) or get_tree().paused:
		for key in ["wind","river","market","bike","jeep"]:
			mix_level(key,0.0)
		return
	var p: Vector3 = player.body_position()
	water_wait -= wait
	if water_wait<=0:
		water_wait = 0.5
		river = 0.0
		for radius in [0,12,32,60,100]:
			for j in 12:
				var q: Vector3 = p+Vector3.RIGHT.rotated(Vector3.UP,j*TAU/12)*radius
				if world.is_water(q.x,q.z):
					river = 0.32*(1-radius/120.0)
					break
			if river>0:
				break
	mix_level("wind",clampf(0.09+p.y*0.00062,0.06,0.44))
	mix_level("river",river)
	mix_level("market",0.34*clampf(1-p.distance_to(bazaar)/165,0,1))
	var speed: float = absf(player.speed_kmh())
	var jeep: bool = player.vehicle!=null and (player.vehicle.get("four")==true or player.vehicle.get("jeep")==true)
	for key in ["bike","jeep"]:
		var active: bool = player.vehicle!=null and (key=="jeep")==jeep
		mix_level(key,0.24 if active else 0.0)
		if active:
			voices[key].pitch_scale = clampf(0.85+speed*0.027,0.85,3)
	foot -= wait
	if not player.vehicle and speed>1 and foot<=0 and (not player is CharacterBody3D or player.is_on_floor()):
		var surface := str(world.surface_at(p.x,p.z))
		var voice = voices.get(surface,voices.gravel)
		voice.pitch_scale = rng.randf_range(0.91,1.09)
		voice.play()
		foot = clampf(3.8/speed,0.24,0.56)
