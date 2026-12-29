extends CanvasLayer

var state
var player
var world
var base := Control.new()
var map = preload("map.gd").new()
var objective: Label
var stats: Label
var prompt: Label
var speed: Label
var toast: Label
var panel := PanelContainer.new()
var lines := VBoxContainer.new()
var wait := 0.0
var messages := []
var delay := 0.0
var prior_mouse
var choices := 0
var voice := AudioStreamPlayer.new()
var capture_hint: Label
var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://missions/text.json")).ui

func _ready():
	layer = 10
	add_child(voice)
	world = get_node("/root/World")
	add_child(base)
	add_to_group("journey_hud")
	base.theme = preload("walnut.tres")
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective = badge(Control.PRESET_TOP_LEFT,Vector2(22,22))
	stats = badge(Control.PRESET_TOP_RIGHT,Vector2(-22,22))
	prompt = badge(Control.PRESET_CENTER_BOTTOM,Vector2(0,-96))
	key_prompt()
	speed = badge(Control.PRESET_BOTTOM_RIGHT,Vector2(-24,-42))
	toast = badge(Control.PRESET_CENTER_TOP,Vector2(0,138))
	capture_hint = badge(Control.PRESET_CENTER,Vector2.ZERO)
	base.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.position.y -= 16
	panel.add_child(lines)
	lines.custom_minimum_size.x = 670
	panel.hide()
	base.add_child(map)
	map.hint = t.map
	map.expand(false)
	bind_nodes()

func show_overlay(on: bool):
	base.visible = on
	write(capture_hint,"")

func badge(preset, offset: Vector2) -> Label:
	var holder := PanelContainer.new()
	base.add_child(holder)
	holder.set_anchors_and_offsets_preset(preset)
	holder.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_TOP_RIGHT,Control.PRESET_BOTTOM_RIGHT] else (Control.GROW_DIRECTION_END if preset==Control.PRESET_TOP_LEFT else Control.GROW_DIRECTION_BOTH)
	holder.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_BOTTOM_RIGHT,Control.PRESET_CENTER_BOTTOM] else Control.GROW_DIRECTION_END
	holder.position += offset
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	holder.add_child(l)
	holder.hide()
	return l

func mark(p: Vector3):
	map.waypoint = p
	map.next_route = 0
	messages.append(t.marked)

# The prompt shows a real key cap, large enough to notice.
func key_prompt():
	var holder: PanelContainer = prompt.get_parent()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("11191ee6")
	style.set_corner_radius_all(6)
	style.set_content_margin_all(13)
	style.content_margin_left = 62
	style.content_margin_right = 22
	holder.add_theme_stylebox_override("panel",style)
	prompt.add_theme_font_size_override("font_size",23)
	var cap := StyleBoxFlat.new()
	cap.bg_color = Color("f4d9a4")
	cap.set_corner_radius_all(5)
	holder.draw.connect(func():
		var y := holder.size.y*.5
		holder.draw_style_box(cap,Rect2(15,y-17,34,34))
		holder.draw_string(base.get_theme_default_font(),Vector2(15,y+9),"E",HORIZONTAL_ALIGNMENT_CENTER,34,23,Color("11191e")))

func write(l: Label, value: String):
	if l.text!=value:
		l.text = value
		l.get_parent().visible = value!=""
		l.get_parent().reset_size()

func bind_nodes():
	if not is_instance_valid(state):
		state = get_tree().get_first_node_in_group("game_state")
		if state:
			state.toast.connect(func(message): messages.append(message))
			state.dialogue.connect(speak)
			state.closed.connect(close_dialogue)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player:
			player.prompt_changed.connect(func(s): write(prompt,s))
			preload("settings.gd").apply(get_tree(),preload("settings.gd").read())

func _process(delta):
	delay -= delta
	if delay>0:
		return
	delay = 0.1
	bind_nodes()
	if not is_instance_valid(player):
		return
	if OS.has_feature("web"):
		var unlocked = player.input_enabled and not panel.visible and not map.full and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
		write(capture_hint,"Click to play" if unlocked else "")
	var p: Vector3 = player.body_position()

	var text := ""
	if state:
		text += "Rs %d" % state.money
		write(objective,"%s\n%s    %d m" % [state.words.titles[state.active_mission],state.objective(),roundi(p.distance_to(state.target))])
	if get_tree().get_meta("show_fps",false):
		text += "    %d FPS" % Engine.get_frames_per_second()
	write(stats,text)
	write(speed,"%d km/h" % roundi(player.speed_kmh()) if player.vehicle else "")
	map.tick(p,state.target if state else null)
	wait -= 0.1
	if wait<=0:
		if messages.is_empty():
			write(toast,"")
		else:
			write(toast,messages.pop_front())
			wait = 4

func speak(speaker, english, local, options):
	voice.stop()
	var path: String = state.voice_path
	if path != "" and ResourceLoader.exists(path,"AudioStream"):
		var clip = load(path)
		var speaker_model = state.speaker_model()
		if is_instance_valid(speaker_model) and speaker_model.has_method("say"):
			speaker_model.say(clip)
		else:
			voice.stream = clip
			voice.play()
	if not panel.visible:
		prior_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for c in lines.get_children():
		lines.remove_child(c)
		c.queue_free()
	for s in [speaker,local,english]:
		if s=="":
			continue
		var l := Label.new()
		l.text = s
		l.custom_minimum_size.x = 670
		l.size.x = 670
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if s==speaker:
			l.add_theme_color_override("font_color",Color("d7b889"))
		if s==local:
			var font := preload("Naskh.ttf")
			l.add_theme_font_override("font",font)
			l.add_theme_font_size_override("font_size",26)
			l.language = "ur"
			l.text_direction = Control.TEXT_DIRECTION_RTL
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lines.add_child(l)
	choices = options.size()
	for i in maxi(choices,1):
		var button := Button.new()
		button.text = options[i] if choices else t.advance
		button.pressed.connect(answer.bind(i))
		lines.add_child(button)
	map.hide()
	prompt.get_parent().hide()
	panel.show()
	if choices:
		lines.get_child(-choices).grab_focus()
	panel.reset_size()
	panel.reset_size.call_deferred()

func answer(i):
	get_tree().call_group("audio_director","click")
	state.advance(i)

func close_dialogue():
	voice.stop()
	map.show()
	prompt.get_parent().visible = prompt.text!=""
	panel.hide()
	Input.mouse_mode = prior_mouse
	# Let the interaction that closed the box clear before Player polls input.
	player.input_enabled = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_instance_valid(player) and not map.full and not panel.visible:
		player.input_enabled = true

func _input(event):
	if not is_instance_valid(player):
		return
	if OS.has_feature("web") and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if player.input_enabled and not panel.visible and not map.full and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and player.input_enabled and not "mouse_sensitivity" in player:
		event.relative *= float(get_tree().get_meta("mouse_sensitivity",1.0))
	if panel.visible:
		if not event is InputEventMouseButton and event.is_action_pressed("interact"):
			var focused := get_viewport().gui_get_focus_owner()
			var selected := 0
			if choices and focused and focused.get_parent()==lines:
				selected = focused.get_index()-lines.get_child_count()+choices
			answer(selected)
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("map") or (map.full and event.is_action_pressed("pause")):
		if not map.full and not player.input_enabled:
			return
		if not map.full:
			prior_mouse = Input.mouse_mode
		map.expand(not map.full)
		player.input_enabled = not map.full
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if map.full else prior_mouse
		get_viewport().set_input_as_handled()
