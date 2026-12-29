class_name VillagerGroups
extends RefCounted

## Offsets in metres from the group origin at ground level. Yaw is in radians
## about +Y, zero faces -Z. For seated entries centre a seat at y + 0.45.
static func arrangements() -> Array:
	return [
		[_at(&"elder", &"sit", -.4, 0, -.21), _at(&"elder", &"sit", .4, 0, .21)],
		[_at(&"farmer", &"talk", -.61, 0, -1.36), _at(&"guide", &"idle", .56, 0, 1.38),
			_at(&"mechanic", &"talk", .09, -.89, 3.02)],
		[_at(&"shopkeeper", &"stand_shop", 0, 0, -.15)],
		[_at(&"student", &"walk", -.42, 0, 0), _at(&"student", &"walk", .42, .26, 0)],
		[_at(&"elder", &"sit", 0, 0, .1), _at(&"farmer", &"talk", -.47, -1.29, -2.81)],
		[_at(&"guide", &"talk", -.6, .1, -1.76), _at(&"polo_player", &"idle", .6, 0, 1.37)],
		[_at(&"shopkeeper", &"stand_shop", 0, 0, .32), _at(&"student", &"talk", -.54, -1.19, -2.74)]
	]

static func _at(role: StringName, pose: StringName, x: float, z: float, yaw: float) -> Dictionary:
	return {"role": role, "pose": pose, "offset": Vector3(x, 0, z), "yaw": yaw, "needs_bench": pose == &"sit"}
