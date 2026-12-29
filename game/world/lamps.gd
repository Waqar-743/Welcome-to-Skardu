extends RefCounted
## Three headlight slots read by lamps.gdshaderinc: 0 is the player's vehicle, 1 and 2 the nearest traffic.

static var _lit := [false, false, false]


static func put(slot: int, at: Transform3D, reach: float, angle: float) -> void:
	_lit[slot] = true
	var o := at.origin
	var d := -at.basis.z.normalized()
	RenderingServer.global_shader_parameter_set("lamp_at_%d" % slot, Vector4(o.x, o.y, o.z, reach))
	RenderingServer.global_shader_parameter_set("lamp_dir_%d" % slot, Vector4(d.x, d.y, d.z, cos(deg_to_rad(angle))))


static func off(slot: int) -> void:
	if _lit[slot]:
		_lit[slot] = false
		RenderingServer.global_shader_parameter_set("lamp_at_%d" % slot, Vector4.ZERO)
