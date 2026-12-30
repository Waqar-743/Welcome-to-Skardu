extends Node
## Autoload `Track`: the 5 km piste. Distance s runs 0..LENGTH from the start line in race direction; lateral is metres right of the centre.

var length := 5000.0
var half_width := 5.0
var checkpoints: PackedFloat32Array      ## distances, the first one is the start and finish line
var points: PackedVector3Array           ## every `step` metres
var curvature: PackedFloat32Array        ## 1/m, + turns right
var sand: PackedFloat32Array             ## 0 hard plain .. 1 deep dune sand
var step := 2.0
var _mask: PackedByteArray
var _mask_tex: ImageTexture
var _count := 0


func _enter_tree() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_data/rally.json"))
	length = d.length
	step = d.step
	half_width = d.half_width
	checkpoints = PackedFloat32Array(d.checkpoints)
	for p: Array in d.points:
		points.append(Vector3(p[0], p[1], p[2]))
	_count = points.size()
	curvature = PackedFloat32Array(d.curvature)
	sand = PackedFloat32Array(d.sand)
	_mask = FileAccess.get_file_as_bytes("res://world_data/rally_mask.bin").decompress(World.FINE_N * World.FINE_N * 4, FileAccess.COMPRESSION_DEFLATE)


func mask_texture() -> ImageTexture:
	if _mask_tex == null:
		_mask_tex = ImageTexture.create_from_image(Image.create_from_data(World.FINE_N, World.FINE_N, false, Image.FORMAT_RGH, _mask))
	return _mask_tex


## Metres right (+) or left (-) of the centreline, capped at 60. Cheap enough for every wheel; safe on worker threads.
func lateral_at(x: float, z: float) -> float:
	var u := (x - World.FINE.position.x) * 0.5
	var v := (z - World.FINE.position.y) * 0.5
	if u < 0.0 or v < 0.0 or u >= World.FINE_N - 1 or v >= World.FINE_N - 1:
		return 60.0
	return _mask.decode_half((int(v + 0.5) * World.FINE_N + int(u + 0.5)) * 4)   # the second half is the river level, see tools/track/pack_levels.gd


## Point on the centreline.
func pos_at(s: float) -> Vector3:
	var f := fposmod(s, length) / step
	var i := int(f) % _count
	return points[i].lerp(points[(i + 1) % _count], f - int(f))


func dir_at(s: float) -> Vector3:
	return (pos_at(s + 2.0) - pos_at(s - 2.0)).normalized()


## Standing on the ground, facing along the race (-Z forward), `right` metres right of the centre.
func pose_at(s: float, right := 0.0) -> Transform3D:
	var d := dir_at(s)
	var p := pos_at(s) + Vector3(-d.z, 0.0, d.x).normalized() * right
	p.y = World.height_at(p.x, p.z)
	var n := World.normal_at(p.x, p.z)
	return Transform3D(Basis.looking_at(d.slide(n).normalized(), n), p)


func curvature_at(s: float) -> float:
	return curvature[int(fposmod(s, length) / step) % _count]


func sand_at(s: float) -> float:
	return sand[int(fposmod(s, length) / step) % _count]


## {s, lateral, distance}. Pass the last s as `near` while driving: it only looks 60 m around it.
func locate(p: Vector3, near := -1.0) -> Dictionary:
	var best := INF
	var at := 0
	var from := 0
	var n := _count
	if near >= 0.0:
		from = int(near / step) - 30
		n = 61
	for k in n:
		var i := posmod(from + k, _count)
		var dx := points[i].x - p.x
		var dz := points[i].z - p.z
		var q := dx * dx + dz * dz
		if q < best:
			best = q
			at = i
	var d := dir_at(at * step)
	var o := p - points[at]
	var s := at * step + clampf(o.x * d.x + o.z * d.z, -step, step)
	return {s = fposmod(s, length), lateral = o.z * d.x - o.x * d.z, distance = sqrt(best)}
