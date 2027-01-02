extends Node
## Autoload `Track`: the active piste. Distance s runs 0..LENGTH from the start line in race direction; lateral is metres right of the centre.

var length: float
var half_width: float
var checkpoints: PackedFloat32Array      ## distances, the first one is the start and finish line
var points: PackedVector3Array           ## every `step` metres
var curvature: PackedFloat32Array        ## 1/m, + turns right
var sand: PackedFloat32Array             ## 0 hard plain .. 1 deep dune sand
var step := 2.0
var _mask: PackedByteArray
var _mask_tex: ImageTexture
var _count := 0
var baked_jumps: Array
# One precomputed sample per baked point. A ford stores depth, not just wet/dry.
var fords := PackedFloat32Array()
var peat := PackedByteArray()
var corrugations := PackedByteArray()
var limit := PackedFloat32Array()
var passable := PackedByteArray()
var contact := PackedByteArray() # Places where a shove cannot throw a car off the shelf or into a stream.
var warnings: Array = []
var pilot_speed := PackedFloat32Array()
var _planned_grip := -1.



func _enter_tree() -> void:
	load_map()


func load_map() -> void:
	points.clear()
	_mask_tex = null
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(World.data_path("rally.json")))
	baked_jumps = d.get("jumps",World.map_data.crests)
	length = d.length
	step = d.step
	half_width = d.half_width
	checkpoints = PackedFloat32Array(d.checkpoints)
	for p: Array in d.points:
		points.append(Vector3(p[0], p[1], p[2]))
	_count = points.size()
	curvature = PackedFloat32Array(d.curvature)
	sand = PackedFloat32Array(d.sand)
	_mask = FileAccess.get_file_as_bytes(World.data_path("rally_mask.bin")).decompress(World.FINE_N * World.FINE_N * 4, FileAccess.COMPRESSION_DEFLATE)


	_hazards()


func _hazards() -> void:
	warnings.clear()
	_planned_grip = -1.
	for array in [fords,peat,corrugations,limit,passable,contact]:
		array.resize(_count)
		array.fill(0)
	if not World.deosai: return
	limit.fill(Settings.MAP_CRUISE)
	passable.fill(1)
	contact.fill(1)
	for key in ["fords","mud","boulders","exposed","washboard","hairpins","crests"]:
		for area in World.map_data.get(key,[]):
			var start: float = area.s0 if area is Dictionary else area
			var end: float = area.s1 if area is Dictionary else area
			var speed := Settings.MAP_ROUGH_SPEED
			var note: String = {"fords":"ford","mud":"mud","boulders":"rocks","washboard":"bumps","exposed":"narrow","crests":"crest","hairpins":"hairpin"}[key]
			match key:
				"hairpins":
					speed = Settings.MAP_HAIRPIN_SPEED
					note += "_right" if curvature_at(start)>0. else "_left"
				"fords": speed = Settings.MAP_FORD_SPEED
				"crests": speed = Settings.MAP_CREST_SPEED
			warnings.append([start,note])
			for j in range(floori((start-Settings.DRIVE_APPROACH)/step),ceili((end+Settings.DRIVE_RUNOUT)/step)):
				var i := posmod(j,_count)
				passable[i] = 0
				var at := j*step
				if key not in ["mud","washboard"] and at>=start-Settings.MAP_TRUCE and at<=end+Settings.MAP_TRUCE: contact[i] = 0
				if at>=start-step and at<=end+step:
					if key=="fords": fords[i] = area.depth
					if key=="mud": peat[i] = 1
					if key=="washboard": corrugations[i] = 1
				if at>=start-speed*Settings.DRIVE_MARGIN and at<=end+speed:
					limit[i] = minf(limit[i],speed)
	for i in _count:
		if absf(curvature[i])>.015: passable[i]=0
		if absf(curvature[i])>Settings.MAP_TRUCE_BEND: contact[i]=0
	warnings.sort_custom(func(a,b): return a[0]<b[0])


func index(s: float) -> int:
	return posmod(roundi(s/step),_count)


func preview(v: float) -> float:
	return Settings.MAP_PREVIEW+v*Settings.MAP_LOOK if World.deosai else Settings.DRIVE_PREVIEW+v*Settings.DRIVE_LOOK


# Work backwards from each speed restriction, reserving grip for steering
# and extra room when the road descends. Reuse until the weather changes.
func speed_plan(grip: float) -> PackedFloat32Array:
	if _planned_grip==grip: return pilot_speed
	_planned_grip=grip
	pilot_speed=limit.duplicate()
	var corner := (Settings.MAP_CORNER+Settings.DRIVE_ICE_CORNER*Weather.snow)*grip
	for i in _count:
		pilot_speed[i]=minf(pilot_speed[i],sqrt(corner/maxf(.001,absf(curvature[i]))))
	for j in range(_count+ceili(Settings.DRIVE_PLAN/step),-1,-1):
		var i := j%_count
		var next := (i+1)%_count
		var v := pilot_speed[next]
		var slope := minf(0.,(points[next].y-points[i].y)/step)
		var turn := minf(1.,v*v*absf(curvature[i])/corner)
		var braking := Settings.MAP_STOP*grip*sqrt(1.-Settings.RIVAL_ICE_RESERVE*turn*turn)
		braking = maxf(braking*.45,braking+9.81*slope)
		pilot_speed[i]=minf(pilot_speed[i],sqrt(v*v+2.*step*braking))
	return pilot_speed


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
