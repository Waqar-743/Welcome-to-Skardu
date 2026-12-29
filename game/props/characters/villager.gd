extends CharacterBody3D

signal said
const Voice = preload("voice.gd")
const DYES = ["c7bda9","9a9b95","a0b1ac","807773","ae9984","8195a2","d5cfc3"]
const STYLES = {&"elder":[1,1], &"auntie":[8,5], &"shopkeeper":[2,6], &"mechanic":[3,4], &"student":[7,6],
	&"farmer":[4,5], &"guide":[2,6], &"polo_player":[3,7]}
var action := &"idle"
var person := preload("res://actors/player/rider.gd").new()
var voice: Voice
var elapsed := 0.
var until_pose := 0.
var stagger := 0.
var last := Vector3.ZERO

func _ready():
	if not person.get_parent():
		setup(0, &"farmer")
	last = global_position

func setup(person_seed: int, role: StringName):
	var style: int = STYLES.get(role, [2,4])[posmod(person_seed, 2)]
	var dyes := DYES
	if style in [5,6,8]:
		dyes = ["dc9965","6b9997","d9ae9a","aa7081","c59aba","9cabbc"]
	elif style == 7:
		dyes = ["5496a4","d6a252","6c8cb1","c48066"]
	person.build(style, Color(dyes[posmod(person_seed * 5 + style, dyes.size())]))
	person.scale = Vector3.ONE * ([1.,.96,1.02,1.,.98,.94,.92,.84,.915][style] if role != &"student" else (.725 if style == 7 else .795) + .024 * posmod(person_seed, 5))
	person.time = posmod(person_seed, 13) * 1.37
	stagger = fposmod(person_seed * .618034, 1.)
	if not person.get_parent():
		add_child(person)

func play(state: StringName):
	if action != state:
		until_pose = 0.
	action = state

func set_mouth(amount: float):
	person.set_mouth(amount)

func say(stream: AudioStream) -> void:
	if not voice:
		var head := BoneAttachment3D.new()
		person.rig.add_child(head)
		head.bone_name = "Head"
		voice = Voice.new()
		head.add_child(voice)
		voice.position = Vector3(0, .08, -.11)
		voice.finished.connect(_said)
	voice.speak(stream)

func _said() -> void:
	set_mouth(0.)
	said.emit()

func _process(dt: float):
	elapsed += dt
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_squared_to(global_position) if cam else 0.
	if d > 12100 or not is_visible_in_tree():
		return
	var far := d > 625
	# Nearby speakers and walkers keep full frame rate. Stagger background
	# updates by seed and advance their gait by all distance since the last pose.
	until_pose -= dt
	if d > 25. and until_pose > 0. and not (voice and voice.playing):
		return
	var interval := .16 if far else (.083 if d > 196. else (.05 if d > 25. else 0.))
	until_pose = interval * (1. - stagger) + (until_pose if until_pose > -dt else 0.)
	stagger = 0.
	var target := person.distant if far else (person.near_mesh if d <= 36. else person.mid_mesh)
	if person.view.mesh != target:
		person.view.mesh = target
		person.cloth.set_shader_parameter("blink", 0.)
		if not far:
			person.set_mouth(person.mouth)
	if voice and voice.playing and not far:
		set_mouth(lerpf(person.mouth, voice.openness(), 1. - exp(-34. * elapsed)))
	person.action = action
	person.gaze = 0.
	if action == &"talk" or (voice and voice.playing) or (d < 16. and action in [&"idle", &"sit"]):
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player:
			var p := to_local(player.global_position)
			if p.length_squared() < 25. and p.z < .15:
				person.gaze = clampf(atan2(-p.x, -p.z), -.85, .85) * (1. if action == &"talk" else .67)
	var delta := global_position - last
	var speed := Vector2(delta.x, delta.z).length() / elapsed / person.scale.x
	person.pose(elapsed, minf(8., speed) if action == &"walk" or action == &"run" else 0., false, false, false)
	last = global_position
	elapsed = 0.
