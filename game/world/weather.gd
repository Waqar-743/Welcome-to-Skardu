extends Node
## Autoload `Weather`: one of three daytime conditions on the same track. Chosen in the menu, fixed during a run.

signal changed(mode: StringName)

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
	changed.emit(mode)


## Tyre grip against dry sand and gravel. Damp sand packs harder, snow is slippery.
func grip() -> float:
	return {&"clear": 1.0, &"rain": 0.86, &"snow": 0.58}[mode]
