extends SceneTree
## Build the real grid without driving. Pin the row order of event/crews.png.
const ROWS := {"Tserin":1,"Shafal":2,"Rongzin":3,"Nayal":4,"Zarmin":5}
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,what: String) -> void:
	if ok: return
	failures+=1
	push_error(what)

func check_row(mat: ShaderMaterial,row: int,tag: String) -> void:
	if not mat:
		check(false,tag+" missing material")
		return
	check(mat.get_shader_parameter("crews")==preload("res://event/crews.png"),tag+" atlas")
	check(mat.get_shader_parameter("crew_row")==float(row),tag+" strip")

func _run() -> void:
	await process_frame
	var race=load("res://race/race.tscn").instantiate()
	race.testing=true
	race.simulation=true
	root.add_child(race)
	race.rivals=ROWS.size()
	for i in race.vehicles.size():
		race.index=i
		race.start()
		race.retry()
		var player=race.car.model
		check_row(player.paint,6,"player")
		check_row(race.ghost.model.ghost_materials[0],6,"ghost")
		var seen := {}
		for d in race.field.drivers:
			var model=d.car.model
			var row: int=ROWS.get(d.driver,0)
			check(row>0 and not seen.has(row),d.driver+" duplicate or unknown")
			seen[row]=true
			check(model.crew_row!=player.crew_row,d.driver+" player name")
			check(model.cabin.material_override==model.paint,d.driver+" cabin")
			if DisplayServer.get_name()!="headless":
				check(model.driver.mesh!=player.driver.mesh,d.driver+" pilot")
			for level in [0,1,2,0]:
				model.set_detail(level)
				check_row(model.shell.get_surface_override_material(0),row,d.driver)
		check(seen.size()==ROWS.size(),"missing rivals")
		check_row(player.paint,6,"player after rivals")
	race.free()
	var camp=load("res://event/event.gd").new()
	camp.park()
	var batches := 0
	for child in camp.get_children():
		if not child is MultiMeshInstance3D: continue
		var mat := child.material_override as ShaderMaterial
		if mat and mat.shader==preload("res://vehicles/finish.gdshader"):
			check_row(mat,0,"parked")
			batches+=1
	check(batches==3,"parked jeep, pickup and tyres")
	camp.free()
	print("Name failures ",failures)
	quit(int(failures>0))
