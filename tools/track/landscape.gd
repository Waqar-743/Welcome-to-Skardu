extends SceneTree
## Isolate the landscape for comparisons when event and race scenes are installed.
func _initialize() -> void:
	_start.call_deferred()

func _start() -> void:
	await process_frame
	var args := {}
	for flag in OS.get_cmdline_user_args():
		var pair := flag.trim_prefix("--").split("=",true,1)
		args[pair[0]] = pair[1] if pair.size() > 1 else "1"
	root.get_node("World").quality = int(args.get("quality","1"))
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	root.add_child(load("res://world/weather_view.tscn").instantiate())
	root.get_node("Weather").set_mode(args.get("weather","clear"))
	root.add_child(load("res://world/dev_camera.gd").new(args))
