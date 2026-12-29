class_name AutoResolution extends Node
## Keeps the game moving when the laptop slows itself down: first a softer 3D picture, then one less detail level
## for the rest of the session. Resolution is carefully raised again when there is room.
## The menus and text stay sharp. The player's own resolution setting is the upper limit.

const FLOOR := 0.7
const STEP := 0.1

var _top := 1.0
var _set := -1.0
var _t := 0.0
var _n := 0
var _good := 0.0
var _hold := 40.0
var _raised := false
var _slow := 0
## A browser on a small laptop cannot hold 60, so there the picture is only softened when play itself suffers.
var _wanted := 33.0 if OS.has_feature("web") else 54.0


func _process(dt: float) -> void:
	if dt > 0.25:                      # loading or alt-tab, not a slow GPU
		return
	_t += dt
	_n += 1
	if _t < 2.0:
		return
	var fps := _n / _t
	var root := get_tree().root
	if not is_equal_approx(root.scaling_3d_scale, _set):   # settings changed it
		_top = root.scaling_3d_scale
		_set = _top
	if fps < _wanted:
		if _raised:
			_hold = minf(_hold * 2.0, 320.0)
		_apply(maxf(minf(FLOOR, _top), _set - STEP * (2.0 if fps < _wanted * 0.78 else 1.0)))
		_raised = false
		_good = 0.0
		_slow = _slow + 1 if _set <= minf(FLOOR, _top) + 0.01 else 0
		if _slow >= 3 and World.quality > 0:
			World.apply_quality(World.quality - 1)
			_slow = 0
	else:
		_slow = 0
		_good += _t
		if _good > 6.0:
			_raised = false
		if _good > _hold and _set < _top:
			_apply(minf(_top, _set + STEP))
			_raised = true
			_good = 0.0
	_t = 0.0
	_n = 0


func _apply(v: float) -> void:
	_set = v
	get_tree().root.scaling_3d_scale = v
	_set = get_tree().root.scaling_3d_scale
