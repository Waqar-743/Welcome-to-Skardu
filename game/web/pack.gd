extends SceneTree
## Pack only map-owned resources. Copy Godot import remaps and their actual
## outputs, avoiding a second copy of shared assets and the project settings.
var pack := PCKPacker.new()
var files := {}
var failed := false


func _initialize() -> void:
	var output := OS.get_cmdline_user_args()[0]
	if pack.pck_start(output.path_join("deosai.pck")) != OK:
		quit(1)
		return
	for folder in ["maps","event","props"]:
		_collect("res://"+folder+"/deosai")
	for path: String in files:
		if pack.add_file(path,path) != OK:
			push_error("Missing map resource "+path)
			failed=true
	if failed or pack.flush() != OK:
		quit(1)
		return
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/deosai/map.json"))
	var pck := FileAccess.open(output.path_join("deosai.pck"),FileAccess.READ)
	var card := {title=map.title, length=map.length, difficulty=map.difficulty, total=pck.get_length()}
	var meta := FileAccess.open(output.path_join("deosai.json"),FileAccess.WRITE)
	meta.store_string(JSON.stringify(card))
	print("Deosai pack ",files.size()," files ",card.total," bytes")
	quit()


func _collect(root: String) -> void:
	if not DirAccess.dir_exists_absolute(root): return
	for folder in DirAccess.get_directories_at(root):
		_collect(root.path_join(folder))
	for file in DirAccess.get_files_at(root):
		var path := root.path_join(file)
		if file=="map.jpg.import": continue
		if file.ends_with(".import"):
			var cfg := ConfigFile.new()
			if cfg.load(path) != OK or not cfg.has_section_key("deps","dest_files"):
				push_error("Could not read import for "+path)
				failed=true
				continue
			for target: String in cfg.get_value("deps","dest_files"):
				if target.contains(".etc2.") or target.contains(".astc."): continue
				files[target]=true
			files[path]=true
		elif file.get_extension() in ["bin","json","res","tres","gd","tscn","gdshader","gdshaderinc"]:
			files[path]=true
