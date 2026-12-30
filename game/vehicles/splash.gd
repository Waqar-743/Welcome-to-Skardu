extends Node3D
## Water thrown up by the car: puddles on the piste and the river. Child of the driven car and of the replay car.
## Filled in by the water job (docs/briefs/fx_water.md); see effects.gd for how the dust does it.
var car

func _ready() -> void:
	car = get_parent()
