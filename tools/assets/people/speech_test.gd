extends SceneTree
var completed := 0
func _initialize():
	run.call_deferred()

func run():
	var camera := Camera3D.new()
	root.add_child(camera)
	var v = load("res://props/characters/villager.tscn").instantiate()
	root.add_child(v)
	v.position = Vector3(0, 0, -2)
	v.play(&"sit")
	v.said.connect(func(): completed += 1)
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 16000
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	var bytes := PackedByteArray()
	bytes.resize(64000)
	for frame in range(3200, 11200):
		bytes.encode_s16(4 * frame + 2, int(15000 * sin(frame * TAU * 274 / wav.mix_rate)))
	wav.data = bytes
	v.say(wav)
	var peak := 0.
	var tail := 1.
	for i in 150:
		await physics_frame
		peak = maxf(peak, v.person.mouth)
		if v.voice.get_playback_position() > .87:
			tail = minf(tail, v.person.mouth)
		if completed:
			break
	print("PCM envelope ",v.voice.analysis.bins.size()," peak ",peak," quiet ",tail," final ",v.person.mouth," signals ",completed)
	var passed: bool = completed == 1 and peak > .7 and tail < .08 and v.person.mouth == 0.
	var first = v.voice.analysis
	v.say(wav)
	passed = passed and first == v.voice.analysis
	v.voice.stop()
	var narrow := AudioStreamWAV.new()
	narrow.format = AudioStreamWAV.FORMAT_8_BITS
	narrow.mix_rate = 8000
	bytes.resize(8000)
	for frame in 8000:
		bytes.encode_s8(frame, int(78 * sin(frame * TAU * 440 / 8000)) if frame >= 4000 else 0)
	narrow.data = bytes
	v.say(narrow)
	for i in 4:
		v.voice.analysis.advance()
	print("8-bit mono silence ",v.voice.analysis.bins[5]," tone ",v.voice.analysis.bins[45])
	passed = passed and v.voice.analysis.bins[5] == 0. and v.voice.analysis.bins[45] > .23
	v.voice.stop()
	if not passed:
		push_error("Speech failed")
	quit(0 if passed else 1)
