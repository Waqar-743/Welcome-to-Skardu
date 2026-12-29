extends RefCounted

static func ensure() -> void:
	var keys := {
		accelerate= [KEY_W,KEY_UP], brake= [KEY_S,KEY_DOWN], steer_left= [KEY_A,KEY_LEFT], steer_right= [KEY_D,KEY_RIGHT],
		handbrake= [KEY_SPACE], shift_up= [KEY_E], shift_down= [KEY_Q], toggle_gearbox= [KEY_M],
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

