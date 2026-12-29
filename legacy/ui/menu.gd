extends CanvasLayer

signal start_new
signal continue_game
signal resume
@export var pause_mode := false
const Prefs = preload("settings.gd")
var data := Prefs.read()
var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://missions/text.json")).ui
var box: VBoxContainer
var page := ""
var prior_mouse
var had_lock := false
var released := 0

func _ready():
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu" if pause_mode else "main_menu")
	var bg = preload("lattice.gd").new()
	bg.theme = preload("walnut.tres")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	bg.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	box = VBoxContainer.new()
	box.custom_minimum_size.x = 420
	panel.add_child(box)
	Prefs.apply(get_tree(),data)
	visible = not pause_mode
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	build()

func _process(_delta):
	# Browsers can consume Escape before the engine sees the key event.
	if not pause_mode or not OS.has_feature("web"):
		return
	var player = get_tree().get_first_node_in_group("player")
	if visible or not player or not player.input_enabled:
		had_lock = false
		return
	var locked := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if had_lock and not locked:
		released = Time.get_ticks_msec()
		open_pause()
	had_lock = locked

func label(s: String, pixels := 18) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",pixels)
	l.add_theme_color_override("font_color",Color("e0d5c0"))
	box.add_child(l)
	return l

func button(key: String, action: Callable):
	var b := Button.new()
	b.text = t[key]
	b.pressed.connect(func():
		get_tree().call_group("audio_director","click")
		action.call())
	box.add_child(b)
	return b

func build(view := ""):
	page = view
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	if view == "":
		label(t.pause if pause_mode else t.title,40)
		if pause_mode:
			button("resume",unpause)
			button("save",save)
		else:
			label(t.subtitle,23)
			var start = button("new",launch.bind(false))
			if OS.has_feature("web"):
				start.text = "Click to play  ·  " + t.new
			var probe = preload("res://missions/game_state.gd").new()
			button("continue",launch.bind(true)).disabled = probe.read_save()==null
			probe.free()
		button("controls",build.bind("controls"))
		button("settings",build.bind("settings"))
		button("credits",build.bind("credits"))
		if OS.has_feature("web"):
			label("Click Resume to look around" if pause_mode else "Esc releases the mouse and pauses the game",16)
		else:
			button("quit",get_tree().quit)
	else:
		label(t[view],28)
		if view == "controls":
			for pair in [["W A S D","Move or drive"],["Mouse","Look around"],["Shift / Ctrl","Sprint / walk"],["Space","Jump or brake"],["E / Left click","Talk, interact, enter or exit"],["V","Switch camera"],["R / H","Reset vehicle / horn"],["M","Open or close map"],["Esc","Pause and release mouse"]]:
				var row := HBoxContainer.new()
				box.add_child(row)
				for col in 2:
					var l := Label.new()
					l.text = pair[col]
					l.custom_minimum_size.x = 164 if col==0 else 250
					if not col: l.add_theme_color_override("font_color",Color("d7b889"))
					row.add_child(l)
		elif view == "credits":
			var credits := label(t.credit_text)
			credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			credits.custom_minimum_size.x = 600
		else:
			for key in Prefs.RANGES:
				setting(key)
		button("back",build.bind(""))

func setting(key: String):
	var row := HBoxContainer.new()
	box.add_child(row)
	var name_label := Label.new()
	name_label.text = t[key]
	name_label.custom_minimum_size.x = 200
	row.add_child(name_label)
	if key=="quality":
		var select := OptionButton.new()
		for level in t.levels:
			select.add_item(level)
		select.select(int(data[key]))
		select.item_selected.connect(update_value.bind(key))
		row.add_child(select)
	elif key in ["fps","bob"]:
		var toggle := CheckButton.new()
		toggle.button_pressed = bool(data[key])
		toggle.toggled.connect(update_value.bind(key))
		row.add_child(toggle)
	else:
		var slider := HSlider.new()
		var r = Prefs.RANGES[key]
		slider.min_value = r[0]
		slider.max_value = r[1]
		slider.step = r[2]
		slider.value = data[key]
		slider.custom_minimum_size = Vector2(155,35)
		var number := Label.new()
		number.text = str(slider.value)
		slider.value_changed.connect(func(n):
			number.text = str(n)
			update_value(n,key))
		row.add_child(slider)
		row.add_child(number)

func update_value(n,key):
	data[key] = float(n)
	Prefs.apply(get_tree(),data,true)

func launch(load_existing: bool):
	hide()
	if OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if load_existing:
		continue_game.emit()
	else:
		start_new.emit()

func save():
	var state = get_tree().get_first_node_in_group("game_state")
	if state:
		var ok = state.save_game()
		unpause()
		state.toast.emit(t.saved if ok else t.error)

func unpause():
	had_lock = false
	hide()
	get_tree().call_group("journey_hud","show_overlay",true)
	get_tree().paused = false
	Input.mouse_mode = prior_mouse if prior_mouse!=null and not OS.has_feature("web") else Input.MOUSE_MODE_CAPTURED
	resume.emit()

func open_pause():
	prior_mouse = Input.mouse_mode
	get_tree().call_group("journey_hud","show_overlay",false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	data = Prefs.read()
	build()
	show()

func _input(event):
	if not event.is_action_pressed("pause"):
		return
	# Some browsers release the mouse and also deliver the same Escape press: that must not resume at once.
	if visible and Time.get_ticks_msec()-released<600:
		return
	var main = get_tree().get_first_node_in_group("main_menu")
	if not visible and (not pause_mode or (main and main.visible) or get_tree().paused):
		return
	if visible and page!="":
		build()
	elif pause_mode:
		if visible:
			unpause()
		else:
			var player = get_tree().get_first_node_in_group("player")
			if player and not player.input_enabled:
				return
			open_pause()
	get_viewport().set_input_as_handled()
