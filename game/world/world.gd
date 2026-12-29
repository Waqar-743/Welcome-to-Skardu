extends Node
## World API. Every system asks this node about the real map; see docs/ARCHITECTURE.md.
## 1 unit = 1 m, +X east, +Z south, Y = elevation - 2180 m.

signal focus_ready              ## ground collision exists under the focus node
signal quality_changed(level: int)

const N := 2049
const CELL := 8.0
const HALF := 8192.0
const BASE := 2180.0
const SURF_N := 4096
const FINE_N := 1537            ## the race area has its own 2 m grid, baked by tools/track/bake_track.py
const FINE_CELL := 2.0
const FINE := Rect2(2816.0, -5120.0, 3072.0, 3072.0)
const SURFACES: Array[StringName] = [&"gravel", &"gravel", &"grass", &"sand", &"rock", &"road", &"dirt_road", &"water"]

var heights: PackedFloat32Array
var surface: PackedByteArray
var fine: PackedFloat32Array
var info: Dictionary
var landmarks: Dictionary = {}
const DAY = 15.75             ## low afternoon sun: dunes only show their shape in raking light
var time_of_day := DAY          ## hours 0..24, advanced by the sky
var day_length_minutes := 0.0  ## real minutes per game day; 0 freezes time
var quality := 1                ## 0 low, 1 medium, 2 high
var focus: Node3D
var water_level := {}             ## 32 m cells, filled by WorldView
var focus_pending := true         ## WorldView clears this and emits focus_ready once the ground is solid

var _height_tex: ImageTexture
var _fine_tex: ImageTexture


func _enter_tree() -> void:
	heights = _inflate("res://world_data/height.bin", N * N * 4).to_float32_array()
	surface = _inflate("res://world_data/surface.bin", SURF_N * SURF_N)
	fine = _inflate("res://world_data/rally_height.bin", FINE_N * FINE_N * 4).to_float32_array()
	info = JSON.parse_string(FileAccess.get_file_as_string("res://world_data/world.json"))
	for l: Dictionary in info.landmarks:
		l["pos"] = Vector3(l.x, l.y, l.z)
		landmarks[StringName(l.id)] = l


func _inflate(path: String, size: int) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path).decompress(size, FileAccess.COMPRESSION_DEFLATE)


func height_texture() -> ImageTexture:
	if _height_tex == null:
		_height_tex = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, heights.to_byte_array()))
	return _height_tex


func fine_texture() -> ImageTexture:
	if _fine_tex == null:
		_fine_tex = ImageTexture.create_from_image(Image.create_from_data(FINE_N, FINE_N, false, Image.FORMAT_RF, fine.to_byte_array()))
	return _fine_tex


## Ground height, exact for the triangles that are drawn and collided with. Ignores bridges and buildings.
func height_at(x: float, z: float) -> float:
	var fu := (x - FINE.position.x) * 0.5
	var fv := (z - FINE.position.y) * 0.5
	if fu >= 0.0 and fv >= 0.0 and fu < FINE_N - 1 and fv < FINE_N - 1:
		var q := int(fv) * FINE_N + int(fu)
		var fa := fu - int(fu)
		var fb := fv - int(fv)
		var p := fine[q + 1]
		var r := fine[q + FINE_N]
		if fa + fb < 1.0:
			return fine[q] + (p - fine[q]) * fa + (r - fine[q]) * fb
		var t := fine[q + FINE_N + 1]
		return t + (r - t) * (1.0 - fa) + (p - t) * (1.0 - fb)
	var u := clampf((x + HALF) / CELL, 0.0, N - 1.001)
	var v := clampf((z + HALF) / CELL, 0.0, N - 1.001)
	var j := int(u)
	var i := int(v)
	var a := u - j
	var b := v - i
	var k := i * N + j
	var h10 := heights[k + 1]
	var h01 := heights[k + N]
	if a + b < 1.0:
		var h00 := heights[k]
		return h00 + (h10 - h00) * a + (h01 - h00) * b
	var h11 := heights[k + N + 1]
	return h11 + (h01 - h11) * (1.0 - a) + (h10 - h11) * (1.0 - b)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height_at(x, z), z)


func normal_at(x: float, z: float) -> Vector3:
	if FINE.has_point(Vector2(x, z)):
		return Vector3(height_at(x - 1, z) - height_at(x + 1, z), 2.0, height_at(x, z - 1) - height_at(x, z + 1)).normalized()
	return Vector3(height_at(x - 4, z) - height_at(x + 4, z), 8.0, height_at(x, z - 4) - height_at(x, z + 4)).normalized()


## One of: road, dirt_road, gravel, grass, sand, rock, water
func surface_at(x: float, z: float) -> StringName:
	var c := clampi(int((x + HALF) * 0.25), 0, SURF_N - 1)
	var r := clampi(int((z + HALF) * 0.25), 0, SURF_N - 1)
	return SURFACES[surface[r * SURF_N + c]]


func is_water(x: float, z: float) -> bool:
	return surface_at(x, z) == &"water"


## Height of the river or lake surface near here, or a very low number on dry land.
func water_y(x: float, z: float) -> float:
	return water_level.get(Vector2i(floori(x / 32.0), floori(z / 32.0)), -1000.0)


func in_bounds(x: float, z: float, margin := 150.0) -> bool:
	return absf(x) < HALF - margin and absf(z) < HALF - margin


func landmark(id: StringName) -> Dictionary:
	return landmarks.get(id, {})


## Good within a few metres over this map.
func geo_to_world(lat: float, lon: float) -> Vector3:
	# affine fit of UTM 43N around the map centre
	var de := lon - 75.668
	var dn := lat - 35.295
	var x := de * 90925.0 - dn * 747.0 - 3.0
	var z := -(dn * 110904.0 + de * 617.0) - 2.8
	return ground(x, z)


func world_to_geo(p: Vector3) -> Vector2:
	var dn := -p.z / 110904.0
	var de := p.x / 90925.0
	return Vector2(35.295 + dn, 75.668 + de)


func set_focus(node: Node3D) -> void:
	focus = node
	focus_pending = true


func apply_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	quality_changed.emit(quality)
