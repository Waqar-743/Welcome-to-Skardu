extends SceneTree
## Adds the river level as the second channel of world_data/rally_mask.bin, so the ground needs no further texture:
## browsers allow 16 per material and the engine takes four. Run after bake_track.py, which writes the first channel only.
func _initialize():
	var n := 1537
	var path := "res://world_data/rally_mask.bin"
	var packed := FileAccess.get_file_as_bytes(path)
	var mask := packed.decompress(n*n*2,FileAccess.COMPRESSION_DEFLATE)
	var stride := 2
	if mask.size()!=n*n*2 or not_plain(packed,n):
		mask = packed.decompress(n*n*4,FileAccess.COMPRESSION_DEFLATE)
		stride = 4
	var levels := Image.create(193,193,false,Image.FORMAT_RF)
	levels.fill(Color(-1000.,0,0))
	var world = load("res://world/world_view.gd").new()
	var file = load("res://world/tile_file.gd").new("water")
	for k: Vector2i in file.index:
		for v: Vector3 in world._arrays(file.read(k),false)[Mesh.ARRAY_VERTEX]:
			var cell := (Vector2(v.x,v.z)-Vector2(2816.,-5120.))/16.
			if cell.x>=0 and cell.y>=0 and cell.x<=192 and cell.y<=192: levels.set_pixel(roundi(cell.x),roundi(cell.y),Color(v.y,0,0))
	var out := PackedByteArray()
	out.resize(n*n*4)
	for y in n:
		for x in n:
			var i := y*n+x
			out.encode_half(i*4,mask.decode_half(i*stride))
			var u := x/8.
			var v := y/8.
			var a := mini(int(u),191)
			var b := mini(int(v),191)
			var top := lerpf(levels.get_pixel(a,b).r,levels.get_pixel(a+1,b).r,u-a)
			var low := lerpf(levels.get_pixel(a,b+1).r,levels.get_pixel(a+1,b+1).r,u-a)
			out.encode_half(i*4+2,lerpf(top,low,v-b))
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_buffer(out.compress(FileAccess.COMPRESSION_DEFLATE))
	f.close()
	print("LEVELS ",FileAccess.get_file_as_bytes(path).size()," bytes, stride ",stride)
	world.free()
	quit()

func not_plain(packed: PackedByteArray,n: int) -> bool:
	var wide := packed.decompress_dynamic(n*n*4+16,FileAccess.COMPRESSION_DEFLATE)
	return wide.size()==n*n*4
