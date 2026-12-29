class_name TileFile extends RefCounted
## Random access to one baked, zlib-compressed tile file. Safe to call from worker threads.

var path: String
var index: Dictionary = {}


func _init(file: String) -> void:
	path = "res://world_data/%s.bin" % file
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_data/%s_index.json" % file))
	for k: String in raw:
		var p := k.split(",")
		index[Vector2i(int(p[0]), int(p[1]))] = raw[k]


func read(key: Vector2i) -> PackedByteArray:
	var e: Array = index[key]
	var f := FileAccess.open(path, FileAccess.READ)
	f.seek(int(e[0]))
	return f.get_buffer(int(e[1])).decompress(int(e[2]), FileAccess.COMPRESSION_DEFLATE)
