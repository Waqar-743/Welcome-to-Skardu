extends Node
## Autoload `Weather`: one of three daytime conditions on the same track. Chosen in the menu, fixed during a run.

signal changed(mode: StringName)

var _reflectors: Array[WeakRef] = []
var _vehicle_shaders: Array[Shader] = []

const MODES: Array[StringName] = [&"clear", &"rain", &"snow"]
var mode: StringName = &"clear"
var wetness := 0.0          ## 0..1, also the shader global `wetness`
var snow := 0.0             ## 0..1, also the shader global `snow_cover`


func set_mode(m: StringName) -> void:
	mode = m if m in MODES else &"clear"
	wetness = 1.0 if mode == &"rain" else 0.0
	snow = 1.0 if mode == &"snow" else 0.0
	RenderingServer.global_shader_parameter_set(&"wetness", wetness)
	RenderingServer.global_shader_parameter_set(&"snow_cover", snow)
	_update_reflections()
	changed.emit(mode)


## Tyre grip against dry sand and gravel. Damp sand packs harder, snow is slippery.
func grip() -> float:
	var coefficient: float = {&"clear": 1.0, &"rain": 0.86, &"snow": 0.58}[mode]
	if World.deosai: coefficient *= Settings.MAP_GRIP[MODES.find(mode)]
	return coefficient



func panorama(condition: StringName = mode) -> String:
	var file := "panorama_%s.webp" % condition
	if World.deosai and ResourceLoader.exists(World.data_path(file)):
		return World.data_path(file)
	return "res://world/" + file


func bind_panorama(material: ShaderMaterial) -> void:
	_reflectors.append(weakref(material))
	if ResourceLoader.exists(panorama()):
		material.set_shader_parameter("panorama_tex", load(panorama()))

func _update_reflections() -> void:
	if not ResourceLoader.exists(panorama()):
		return
	var texture := load(panorama())
	# Set a shared default for all surfaces, including parked vehicle meshes.
	if _vehicle_shaders.is_empty():
		for path in ["res://vehicles/finish.gdshader","res://vehicles/glass.gdshader"]:
			if ResourceLoader.exists(path):
				_vehicle_shaders.append(load(path))
	for shader in _vehicle_shaders:
		shader.set_default_texture_parameter("panorama_tex",texture)
	for i in range(_reflectors.size()-1,-1,-1):
		var material: ShaderMaterial = _reflectors[i].get_ref()
		if material:
			material.set_shader_parameter("panorama_tex",texture)
		else:
			_reflectors.remove_at(i)
