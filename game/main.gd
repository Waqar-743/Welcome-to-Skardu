extends Node3D
## Assembles the game. Missing parts are skipped, so it always runs while others work.
## Flags after `--`: --shot=<s> (metres along the track) --right --up --yaw --dist | --bench | --weather=clear|rain|snow --quality=0..2 --out=<png> --autoplay --perf

var view: WorldView
var sky: GameSky
var args := {}


var race
var cover: CanvasLayer
var changing := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("quality"):
		World.quality = int(args.quality)
	if args.has("time"):
		World.time_of_day = float(args.time)
	var desired: String = args.get("map","sarfaranga")
	if not args.has("map") and not args.has("shot") and not args.has("bench") and not args.has("race") and not args.has("autoplay"):
		var cfg := ConfigFile.new()
		if cfg.load("user://rally.cfg")==OK:
			desired = str(cfg.get_value("last","map","sarfaranga"))
	if desired != World.map_id and World.installed(desired):
		World.load_map(desired)
		Track.load_map()
	_build(desired == "deosai" and not World.deosai)
	if args.has("perf"):
		add_child(load("res://world/perf_log.gd").new(self))


func _build(request := false) -> void:
	view = WorldView.new()
	add_child(view)
	sky = GameSky.new()
	add_child(sky)
	for part: String in ["res://world/weather_view.tscn", "res://event/event.tscn"]:
		if ResourceLoader.exists(part):
			add_child(load(part).instantiate())
	Weather.set_mode(StringName(args.get("weather", "clear")))
	if args.has("shot") or args.has("bench"):
		add_child(load("res://world/dev_camera.gd").new(args))
	elif ResourceLoader.exists("res://race/race.tscn"):
		race = load("res://race/race.tscn").instantiate()
		race.request_map = request
		add_child(race)


# The old world remains available throughout the download, including on failure.
# Mask the one-time resource swap and shader warm-up with a persistent canvas.
func change_map(id: String) -> void:
	if changing or not World.installed(id) or World.map_id == id: return
	changing = true
	cover = CanvasLayer.new()
	cover.layer = 50
	add_child(cover)
	var background := ColorRect.new()
	background.color = Color("101921")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(background)
	var caption := Label.new()
	caption.text = "Preparing " + str(World.card(id).title)
	caption.add_theme_font_override("font",load("res://fonts/Plex.ttf"))
	caption.add_theme_font_size_override("font_size",28)
	caption.add_theme_color_override("font_color",Color("fff5dd"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(caption)
	await get_tree().process_frame
	await get_tree().process_frame
	for child in get_children():
		if child is Node3D:
			child.free()
	race = null
	preload("res://vehicles/splash.gd").clear_maps()
	preload("res://vehicles/effects.gd").light_material = null
	World.load_map(id)
	Track.load_map()
	_build()
	while race and race.opening:
		await get_tree().process_frame
	await get_tree().process_frame
	cover.queue_free()
	cover = null
	changing = false
	print("MAP ready ",World.map_id)
