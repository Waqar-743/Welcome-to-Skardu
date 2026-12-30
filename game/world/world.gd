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
const DAY := Settings.DAY             ## low afternoon sun: dunes only show their shape in raking light
var time_of_day := DAY          ## hours 0..24, advanced by the sky
var day_length_minutes := 0.0  ## real minutes per game day; 0 freezes time
var quality := 1                ## 0 low, 1 medium, 2 high
var focus: Node3D
var water_level := {}             ## 32 m cells, filled by WorldView
var focus_pending := true         ## WorldView clears this and emits focus_ready once the ground is solid

var _height_tex: ImageTexture
var _fine_tex: ImageTexture
var _sun_map: PackedByteArray


func _enter_tree() -> void:
	heights = _inflate("res://world_data/height.bin", N * N * 4).to_float32_array()
	surface = _inflate("res://world_data/surface.bin", SURF_N * SURF_N)
	fine = _inflate("res://world_data/rally_height.bin", FINE_N * FINE_N * 4).to_float32_array()
	const SUN := "res://world_data/rally_sun.bin"
	if FileAccess.file_exists(SUN):
		_sun_map = _inflate(SUN, FINE_N * FINE_N)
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


## Blue is the fixed clear-sky visibility baked into the 2 m surface grid.
func sun_at(x: float, z: float) -> float:
	if Weather.wetness > 0. or Weather.snow > 0. or _sun_map.size() != FINE_N * FINE_N:
		return 1.
	var u := (x-FINE.position.x)/FINE_CELL
	var v := (z-FINE.position.y)/FINE_CELL
	if u < 0. or v < 0. or u > FINE_N-1 or v > FINE_N-1:
		return 1.
	var i := mini(int(u),FINE_N-2)
	var j := mini(int(v),FINE_N-2)
	var q := j*FINE_N+i
	var a := lerpf(_sun_map[q],_sun_map[q+1],u-i)
	var b := lerpf(_sun_map[q+FINE_N],_sun_map[q+FINE_N+1],u-i)
	return lerpf(a,b,v-j)/255.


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


# The same discs drive the tile meshes, collision spheres and spatial queries.
# Build once on first use, after Track has loaded the packed distance field.
const ROCK_CELL := 64
var _rock_cells := {}
var _rock_tiles := {}


func _place_group(rng: RandomNumberGenerator, x: float, z: float, roadside: bool) -> void:
	var h := height_at(x,z)
	var hollow := (height_at(x-16,z)+height_at(x+16,z)+height_at(x,z-16)+height_at(x,z+16))*.25-h
	if rng.randf() > clampf(.54+hollow*.28, .13, .95):
		return
	var radius := rng.randi_range(7, 12 if roadside else 16)*.1
	for j in rng.randi_range(3,6):
		var px := x if j == 0 else x+rng.randfn()*2.6
		var pz := z if j == 0 else z+rng.randfn()*2.6
		var at := Vector2(px,pz)
		if not FINE.has_point(at) or is_water(px,pz):
			continue
		if Rect2(4048,-2754,230,151).has_point(at):
			continue
		var r := radius if j == 0 else (rng.randi_range(5,8)*.1 if j == 1 else rng.randf_range(.08,.29))
		# The CPU mask rounds to a 2 m vertex. Allow its full diagonal error.
		if absf(Track.lateral_at(px,pz)) < Track.half_width+3.5+r+1.5:
			continue
		var stone := Vector3(px,r,pz)
		var tile := Vector2i((at/256.).floor())
		if not _rock_tiles.has(tile):
			_rock_tiles[tile] = PackedVector3Array()
		_rock_tiles[tile].append(stone)
		if r < .5:
			continue
		var key := Vector2i((at/ROCK_CELL).floor())
		if not _rock_cells.has(key):
			_rock_cells[key] = PackedVector3Array()
		_rock_cells[key].append(stone)


func rock_tiles() -> Dictionary:
	if _rock_tiles.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 45186
		for z in 12:
			for x in 12:
				for j in Settings.ROCK_GROUPS:
					_place_group(rng, FINE.position.x+(x+rng.randf())*256., FINE.position.y+(z+rng.randf())*256., false)
		var spacing := maxi(1,Settings.ROADSIDE_SPACING)
		for s in range(0,int(Track.length),spacing):
			var side := 1. if rng.randf()<.5 else -1.
			var p := Track.pose_at(s+rng.randf()*spacing,side*rng.randf_range(11.,38.)).origin
			_place_group(rng,p.x,p.z,true)
	return _rock_tiles


## Solid rocks with centres in the search circle, packed as (x, radius, z).
func rocks_near(x: float, z: float, radius: float) -> PackedVector3Array:
	if _rock_tiles.is_empty():
		rock_tiles()
	var found := PackedVector3Array()
	for j in range(floori((z-radius)/ROCK_CELL),floori((z+radius)/ROCK_CELL)+1):
		for i in range(floori((x-radius)/ROCK_CELL),floori((x+radius)/ROCK_CELL)+1):
			var key := Vector2i(i,j)
			if not _rock_cells.has(key):
				continue
			for p: Vector3 in _rock_cells[key]:
				var dx := x-p.x
				var dz := z-p.z
				if dx*dx+dz*dz <= radius*radius:
					found.append(p)
	return found
