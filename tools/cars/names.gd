extends SceneTree
## --path game -s ../tools/cars/names.gd -- FOLDER [jeep|wagon|pickup|compact] [rain|snow] [lod|far] [damage] [left] [extra]
class Grid:
	extends Node3D
	var car
	var vehicles
	var rivals := 5
	var difficulty := 1
	var index := 0

var eye := Camera3D.new()
var out := ""
var failed := false

func _initialize() -> void:
	run.call_deferred()

func shot(tag: String,t: Transform3D,at: Vector3,offset: Vector3) -> void:
	eye.look_at_from_position(t*(at+offset),t*at,t.basis.y)
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var path := out.path_join(tag+".jpg")
	var pic := root.get_texture().get_image()
	if not pic or pic.save_jpg(path,.96)!=OK:
		push_error("Could not save "+path)
		failed=true
	else: print("SHOT ",path)

func views(tag: String,t: Transform3D,id: StringName,left: bool) -> void:
	var rear: float={"jeep":2.22,"compact":2.04,"wagon":2.35,"pickup":2.57}[id]
	var side := -1. if left else 1.
	await shot(tag+"_rear",t,Vector3(0,1.,rear),Vector3(.13,.24,2.65))
	await shot(tag+"_side",t,Vector3(.8*side,1.19,.28 if id==&"jeep" else 0.),Vector3(2.7*side,.16,-.32))
	await shot(tag+"_front",t,Vector3(.1,1.22,-1.15),Vector3(.35,.69,-3.65))

func run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0])!=OK:
		push_error("Pass a writable output folder after --")
		quit(1)
		return
	out=args[0]
	var options := args.slice(1)
	var weather=root.get_node("Weather")
	for mode in weather.MODES:
		if String(mode) in options: weather.set_mode(mode)
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	root.add_child(eye)
	eye.fov=32
	eye.far=40000
	eye.current=true
	var grid := Grid.new()
	root.add_child(grid)
	grid.vehicles=load("res://vehicles/rally_car.gd").list()
	for i in grid.vehicles.size():
		if String(grid.vehicles[i].id) in options: grid.index=i
	grid.car=load("res://vehicles/rally_car.tscn").instantiate()
	grid.car.setup(grid.vehicles[grid.index].id)
	grid.car.freeze=true
	grid.add_child(grid.car)
	var field=load("res://race/field.gd").new()
	field.prepare(grid)
	for i in grid.rivals: field.add_driver(grid)
	var stage: Transform3D=root.get_node("Track").pose_at(75)
	eye.look_at_from_position(stage*Vector3(0,1.5,6),stage.origin)
	root.get_node("World").set_focus(grid.car)
	for car in field.traffic:
		car.hide()
		car.place(stage,75.)
	for i in 45: await physics_frame
	for i in field.traffic.size():
		var car=field.traffic[i]
		var tag: String="player" if not i else field.drivers[i-1].driver.to_lower()
		if "lod" in options or "far" in options: car.model.set_detail(2 if "far" in options else 1)
		if "damage" in options:
			var side := -1. if "left" in options else 1.
			car.damage.multiplier=.5
			car.damage.strike(52.,Vector3(.9*side,.3,-.9),Vector3.LEFT*side)
		car.show()
		var t: Transform3D=car.model.shell.global_transform
		await views(tag,t,car.id,"left" in options)
		if "extra" in options:
			eye.fov=94
			eye.near=.018
			await shot(tag+"_seat",t,Vector3(.391,1.384,.68),Vector3(0,0,.129))
			eye.fov=32
			car.model.shell.hide()
			await shot(tag+"_pilot",t,Vector3(.39,1.39,.25),Vector3(.54,.16,-1.36))
			car.model.shell.show()
		car.hide()
	if "extra" in options:
		var ghost=load("res://vehicles/ghost_car.tscn").instantiate()
		ghost.setup(grid.car.id)
		root.add_child(ghost)
		ghost.show_state(grid.car.ghost_state())
		eye.fov=14
		await shot("ghost_rear",ghost.model.shell.global_transform,Vector3(0,1.,2.),Vector3(.2,.32,5.))
		await shot("ghost_side",ghost.model.shell.global_transform,Vector3(.8,1.1,.18),Vector3(6.,.2,-.5))
		eye.fov=32
		ghost.free()
	var event=load("res://event/event.tscn").instantiate()
	root.add_child(event)
	await views("parked",event.parked[2][0],&"jeep","left" in options)
	quit(int(failed))
