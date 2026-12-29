extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var actor = load("res://actors/player/rider.gd").new()
	root.add_child(actor)
	assert(actor.near_mesh.surface_get_array_index_len(0) <= 60000)
	for speed: float in [.55, 1.25, 1.8, 3.5, 5.5, 7.]:
		var worst := 0.
		var ground_error := 0.
		var last := Vector3.ZERO
		var planted := false
		var stance := lerpf(.505, .215, smoothstep(1.85, 5.6, speed))
		for i in 240:
			actor.position.z -= speed / 60.
			actor.pose(1./60., speed, false, false, false)
			var foot: Vector3 = actor.rig.get_bone_global_pose(11).origin + actor.position
			if actor.phase <= stance:
				if planted:
					worst = maxf(worst, foot.distance_to(last))
				ground_error = maxf(ground_error, absf(foot.y - .08))
				last = foot
			planted = actor.phase <= stance
		print("m/s ",speed," slip mm/frame ",worst*1000.," height error mm ",ground_error*1000.)
		if worst > .002 or ground_error > .004:
			quit(1)
			return
	quit()
