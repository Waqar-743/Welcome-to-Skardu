extends RefCounted

const ACTIONS := [&"steer_left",&"steer_right",&"accelerate",&"brake",&"handbrake"]
var held: Dictionary[int,int] = {}
var pending := 0
var hand := false

# Keep physical presses in order, including two bindings of the same action.
# A press and release delivered together still get one physics tick.
func record(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or key.echo: return
	var code: int = key.physical_keycode if key.physical_keycode else key.keycode
	if not key.pressed:
		held.erase(code)
		return
	if held.has(code): return
	var index: int
	match code:
		KEY_A,KEY_LEFT: index = 0
		KEY_D,KEY_RIGHT: index = 1
		KEY_W,KEY_UP: index = 2
		KEY_S,KEY_DOWN: index = 3
		KEY_SHIFT,KEY_SPACE: index = 4
		_: return
	held[code] = index
	if index<4: pending &= ~(1<<(index^1))
	pending |= 1<<index

func clear_keys() -> void:
	held.clear()
	pending = 0
	hand = false

func sample() -> Vector3:
	var mask := 0
	for code: int in held:
		var index: int = held[code]
		if index<4: mask &= ~(1<<(index^1))
		mask |= 1<<index
	if pending&3: mask &= ~3
	if pending&12: mask &= ~12
	mask |= pending
	pending = 0
	hand = (mask&16)!=0 or Input.is_action_pressed("handbrake")
	var turn := Input.get_axis("steer_left","steer_right")
	if mask&3: turn = -1. if mask&1 else 1.
	if mask&12: return Vector3(turn,1. if mask&4 else 0.,1. if mask&8 else 0.)
	return Vector3(turn,Input.get_action_strength("accelerate"),Input.get_action_strength("brake"))

static func ensure() -> void:
	var keys := {
		accelerate= [KEY_W,KEY_UP], brake= [KEY_S,KEY_DOWN], steer_left= [KEY_A,KEY_LEFT], steer_right= [KEY_D,KEY_RIGHT],
		handbrake= [KEY_SPACE,KEY_SHIFT], shift_up= [KEY_E], shift_down= [KEY_Q], toggle_gearbox= [KEY_M],
		camera_next= [KEY_C], look_back= [KEY_X], reset_car= [KEY_R], restart= [KEY_BACKSPACE], horn= [KEY_H], pause= [KEY_ESCAPE]}
	var buttons := [JOY_BUTTON_A,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_DPAD_UP,JOY_BUTTON_Y,JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_X,JOY_BUTTON_BACK,JOY_BUTTON_LEFT_STICK,JOY_BUTTON_START]
	for i in keys.size():
		var action: String = keys.keys()[i]
		if not InputMap.has_action(action): InputMap.add_action(action,0.14)
		for code in keys[action]:
			var k := InputEventKey.new()
			k.physical_keycode = code
			if not InputMap.action_has_event(action,k): InputMap.action_add_event(action,k)
		var pad: InputEvent
		if i < 4:
			var axis := InputEventJoypadMotion.new()
			axis.axis = [JOY_AXIS_TRIGGER_RIGHT,JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_X][i]
			axis.axis_value = -1 if i == 2 else 1
			pad = axis
		else:
			var b := InputEventJoypadButton.new()
			b.button_index = buttons[i-4]
			pad = b
		pad.device = -1
		if not InputMap.action_has_event(action,pad): InputMap.action_add_event(action,pad)

