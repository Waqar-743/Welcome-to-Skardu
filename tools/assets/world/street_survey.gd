extends SceneTree
## On Colab: run with --script /content/p/tools/assets/world/street_survey.gd
## -- --fly --quality=1 --time=10. Set SURVEY_DIR and optionally VIEWS.
## The first camera reproduces the actual starting street and heading.


func _initialize():
	run.call_deferred()


func run():
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	var w = root.get_node("World")
	var cam = root.get_camera_3d()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sites
	for node in main.get_children():
		if node is Landmarks:
			sites = node
	# LIVE=1 adds the same moving crowds and traffic as GameFlow. Leave
	# these out by default to keep before and after comparisons repeatable.
	main.add_child(GroundCover.new())
	var live := OS.get_environment("LIVE") == "1"
	if live:
		w.set_focus(cam)
		main.add_child(load("res://world/street_life.gd").new())
		main.add_child(load("res://world/street_groups.gd").new(main.street))
		main.add_child(load("res://props/traffic/traffic.gd").new())
	var chowk = w.landmark("yadgar_chowk").pos
	var road = w.road_path(chowk, w.landmark("city_park").pos)
	var i = 1
	var d = 0.
	while i < road.size() - 1 and d < 130.:
		d += road[i].distance_to(road[i - 1])
		i += 1
	var along = (road[maxi(i - 3, 0)] - road[i]).normalized()
	var near = w.landmark("skardu_bazaar").pos
	sites.stream(near)
	var bazaar = sites.active["skardu_bazaar"].transform
	var fort = sites.active["kharpocho_fort"].transform
	var first = road[i]
	var market = w.nearest_road_point(near)
	var frames = {
		"spawn": [first, first + along * 22., 2.15],
		"shoulder": [road[i / 2], chowk, 3.1],
		"kerb": [market.pos - market.dir * 4., market.pos + market.dir * 6. + market.dir.cross(Vector3.UP) * 6., 1.5],
		"kerb2": [market.pos - market.dir * 4., market.pos + market.dir * 6. - market.dir.cross(Vector3.UP) * 6., 1.5],
		"kerb3": [road[i / 2], road[i / 2] + along * 7. + along.cross(Vector3.UP) * 7., 1.5],
		"kerb4": [road[i / 2], road[i / 2] + along * 7. - along.cross(Vector3.UP) * 7., 1.5],
		"reverse": [market.pos, market.pos - market.dir * 20., 1.68],
		"front": [near + Vector3.FORWARD * 18., near, 2.5],
		"gate": [chowk + Vector3(-19,0,-7), chowk + Vector3(-21,0,8), 1.7],
		"garden": [road[i/2] + Vector3(14,0,-10), road[i/2] + Vector3(22,0,-16), 1.6],
		"orchard": [road[i/2] + Vector3(10,0,2), road[i/2] + Vector3(12,0,-10), 2.0],
		"plots": [road[i/2], road[i/2] + Vector3(15,0,-11), 2.5],
		"start": [first, first + along * 22., 2.15],
		"walk": [road[i / 2], chowk, 3.1],
		"chowk": [chowk + Vector3(9, 0, 11), chowk, 4.52],
		"east": [chowk + Vector3(-8, 0, 12), chowk, 4.4],
		"shops": [bazaar * Vector3(10, 0, 10), bazaar * Vector3(-6, 0, 2.6), 2.43],
		"bazaar": [bazaar * Vector3(-11, 0, 8.3), bazaar * Vector3(2, 0, 2.), 2.21],
		"fort": [fort * Vector3(-33, 0, 35), fort * Vector3(-1, 0, 26), 5.3],
		"approach": [fort * Vector3(-4, 0, 30.25), fort * Vector3(-17, 0, 26), 4.6],
		"trees": [w.landmark("hussainabad").pos, w.landmark("hussainabad").pos + Vector3(18, 0, 5), 2.52]
	}
	var selected = OS.get_environment("VIEWS").split(",")
	if "wires0" in selected:
		for j in 4:
			var offset = bazaar.basis.x * (.37*j)
			frames["wires"+str(j)] = [frames.bazaar[0]+offset, frames.bazaar[1]+offset, 2.21]
	var actor
	for key in frames:
		if selected[0] and key not in selected:
			continue
		var f = frames[key]
		var eye = w.ground(f[0].x, f[0].z) + Vector3.UP * 1.68
		var aim = w.ground(f[1].x, f[1].z) + Vector3.UP * f[2]
		if key in ["fort", "approach"]:
			aim = f[1] + Vector3.UP * 4.
		if key in ["spawn", "shoulder"]:
			if not actor:
				actor = load("res://actors/player/player.tscn").instantiate()
				main.add_child(actor)
				actor.camera.far = 45000.
				actor.camera.near = .12
				actor.set_process_unhandled_input(false)
			actor.teleport(eye - Vector3.UP * 1.28, atan2(eye.x-aim.x, eye.z-aim.z))
			actor.camera.make_current()
		else:
			if actor:
				actor.queue_free()
				actor = null
				w.set_focus(cam)
			cam.look_at_from_position(eye, aim)
		sites.stream(eye)
		for step in 225:
			await process_frame
			if (
				step < (160 if live else 36)
				or not main.view._near.complete
				or not main.view._far.complete
				or not main.view._roads.complete
				or not main.view._flora.complete
			):
				continue
			var busy = false
			for child in main.street.get_children():
				if "_queue" in child and (child._building or not child._queue.is_empty()):
					busy = true
			if not busy:
				break
		await RenderingServer.frame_post_draw
		var file = OS.get_environment("SURVEY_DIR").path_join(key + ".jpg")
		root.get_texture().get_image().save_jpg(file, .94)
		print("EYE ", key, " ", eye, " -> ", aim, cam._stats())
	quit()
