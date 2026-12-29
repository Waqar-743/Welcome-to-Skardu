extends Node3D
## Assembles the game. Missing parts are skipped, so it always runs while others work.
## Flags after `--`: --shot=<s> (metres along the track) --right --up --yaw --dist | --bench | --weather=clear|rain|snow --quality=0..2 --out=<png> --autoplay --perf

var view: WorldView
var sky: GameSky
var args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("quality"):
		World.quality = int(args.quality)
	if args.has("time"):
		World.time_of_day = float(args.time)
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
		add_child(load("res://race/race.tscn").instantiate())
	if args.has("perf"):
		add_child(load("res://world/perf_log.gd").new(self))
