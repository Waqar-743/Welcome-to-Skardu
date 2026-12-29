extends SceneTree
## Sample the small market group between two existing roadside canopies.
## The deployment data is in props/street/plots.json.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var world := root.get_node("World")
	var path := "res://props/street/plots.json"
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for spec in [["tea_table",-3269.3,-603.27,2.86],["handcart",-3271.6,-603.96,1.29]]:
		var p: Vector3 = world.ground(spec[1],spec[2])
		var row := [spec[0],spec[1],snappedf(p.y,.01),spec[2],spec[3]]
		var nearest := INF
		for item in layout.props:
			nearest = minf(nearest,Vector2(p.x-item[1],p.z-item[3]).length())
		print("MARKET ",JSON.stringify(row)," nearest other plot prop ",nearest," ground ",world.surface_at(p.x,p.z))
		if nearest>2. and world.surface_at(p.x,p.z)!=&"road":
			layout.props.append(row)
	if "--write" in OS.get_cmdline_user_args():
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string(JSON.stringify(layout,"",false))
		file.close()
	quit()
