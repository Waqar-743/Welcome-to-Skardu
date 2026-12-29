extends RefCounted

const FILE = "user://preferences.cfg"
const RANGES = {"quality":[0,2,1,1],"scale":[0.5,1.0,0.05,1.0],"sensitivity":[0.25,3,0.05,1],"volume":[0,1,0.05,0.7],"fps":[0,1,1,0],"bob":[0,1,1,1]}

static func read() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	var data := {}
	for key in RANGES:
		var r = RANGES[key]
		var n = cfg.get_value("game",key,r[3])
		data[key] = clampf(n,r[0],r[1]) if n is float or n is int else r[3]
	return data

static func apply(tree: SceneTree, data: Dictionary, persist := false):
	var world = tree.root.get_node("World")
	if world.quality != int(data.quality):
		world.apply_quality(int(data.quality))
	tree.root.scaling_3d_scale = data.scale
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.0001,data.volume)))
	var player = tree.get_first_node_in_group("player")
	if player and "mouse_sensitivity" in player:
		player.mouse_sensitivity = data.sensitivity
	tree.set_meta("show_fps",bool(data.fps))
	tree.set_meta("camera_bob",bool(data.bob))
	tree.set_meta("mouse_sensitivity",data.sensitivity)
	if persist:
		var cfg := ConfigFile.new()
		for key in data:
			cfg.set_value("game",key,data[key])
		cfg.save(FILE)
