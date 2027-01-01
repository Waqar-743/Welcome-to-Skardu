class_name WorldView extends Node3D
## Draws and collides the real map around the camera / focus.

const PATCH := 32
const SECTORS := 8
const PEBBLES := 200.0          ## loose rocks are not drawn beyond this distance
const Q := [
	{flora = 300.0, flora_near = 40.0, roads = 700.0, split = .76},
	{flora = 520.0, flora_near = 70.0, roads = 1100.0, split = .79},
	{flora = 850.0, flora_near = 140.0, roads = 1700.0, split = 1.9},
]
const AROUND: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const FLORA := [["poplar", 16.0], ["apricot", 5.0], ["willow", 7.0], ["rock_a", 0.8], ["rock_b", 0.8]]

var _patch: ArrayMesh
var _terrain_mat: ShaderMaterial
var _road_mat: ShaderMaterial
var _sectors: Array[MultiMeshInstance3D] = []      ## ground patches grouped by direction from the camera
var _minmax: Array[PackedVector2Array] = []
var _last := Vector3.INF
var _roads: TileStreamer
var _flora: TileStreamer
var far_detail := 1.0           ## less than 1 draws distant ground with bigger triangles
var near_detail := 1.0
var _warm: Node3D
var _warm_frames := 0
var _ground: Dictionary = {}
var _meshes: Array = []
var _trunk := CylinderShape3D.new()
var _stones := {}
var _boulders := {}
var _trees: Array[MultiMeshInstance3D] = []        ## detailed trees around the player; the tiles hold flat far copies
var _trees_at := Vector2.INF


# Keep the shared vehicle contact untouched. Vegetation uses the same
# receiver batch with much lower opacity than the chassis.
class GroundContacts extends "res://world/contact.gd":
	func _put(slot: int, at: Vector3, yaw: float, size: Vector2, plant := false) -> void:
		if plant and not World.deosai and size.x<1.6 and Weather.wetness+Weather.snow<=0. and World.sun_at(at.x,at.z)>.5:
			# The low sun draws a long shadow behind every shrub.
			var away := -GameSky.sun_flat(World.time_of_day)
			at += Vector3(away.x,0.,away.y)*size.x*2.7
			at.y = World.height_at(at.x,at.z)
			yaw = atan2(away.x,away.y)
			size = Vector2(1.35,3.9)*size.x
		super._put(slot,at,yaw,size,plant)
		if plant:
			multimesh.set_instance_custom_data(slot,Color(.013,Settings.PLANT_CONTACT,0.))


var _contact := GroundContacts.new()


func _ready() -> void:
	var detail: Texture2D = load(World.data_path("detail.png"))
	_terrain_mat = _mat("terrain", {
		asphalt_lightness = Settings.ASPHALT_LIGHTNESS, road_dust = Settings.ROAD_DUST, sand_drifts = Settings.SAND_DRIFTS,
		snow_press = Settings.SNOW_PRESS, sand_contrast = Settings.SAND_CONTRAST, dune_waves = Settings.DUNE_WAVES, sand_glow = Settings.SAND_GLOW,
		bounce = Vector3(.30,.205,.105)*Settings.SAND_BOUNCE, sun_flat = GameSky.sun_flat(World.time_of_day),
		ripple_strength = Settings.RIPPLE_STRENGTH, tyre_strength = Settings.TYRE_STRENGTH, paint_strength = Settings.PAINT_STRENGTH,
		gravel = load(World.data_path("gravel.png")),
		drift = load(World.data_path("drift.png")), height_tex = World.height_texture(), color_tex = load(World.data_path("ground_color.webp")),
		data_tex = load(World.data_path("terrain_data.png")), splat_tex = load(World.data_path("splat.png")),
		detail_tex = detail})
	if World.deosai:
		_terrain_mat.set_shader_parameter("alpine", true)
		_terrain_mat.set_shader_parameter("sea_level", World.base)
		_terrain_mat.set_shader_parameter("verge", Track.half_width)
		_terrain_mat.set_shader_parameter("alpine_snow", Settings.DEOSAI_SNOW)
		_terrain_mat.set_shader_parameter("sand_glow", 0.)
		_terrain_mat.set_shader_parameter("bounce", Vector3(.023,.03,.01))
	_terrain_mat.set_shader_parameter("fine_tex", World.fine_texture())
	_terrain_mat.set_shader_parameter("rally_surface", load(World.data_path("rally_surface.png")))
	_terrain_mat.set_shader_parameter("rally_mask", Track.mask_texture())
	_road_mat = _mat("road", {detail_tex = detail})
	# Car, people and props first, then ground, then far mountains, so covered ground is never shaded.
	_terrain_mat.render_priority = 10
	var water_mat := _mat("water", {detail_tex = detail})
	if World.deosai:
		water_mat.set_shader_parameter("alpine", true)
		water_mat.set_shader_parameter("shallow", Color("407478"))
		water_mat.set_shader_parameter("deep", Color("1d4158"))
		water_mat.set_shader_parameter("solar", GameSky.solar_vector(World.time_of_day))
	Weather.bind_panorama(water_mat)
	water_mat.render_priority = 11
	Weather.bind_panorama(_terrain_mat)
	_build_patch()
	_build_minmax()
	_add_horizon()
	add_child(_contact)
	for n: Array in FLORA:
		var near_mesh: Mesh = load("res://props/nature/%s.res" % n[0])
		var far_path := "res://props/nature/%s_far.res" % n[0]
		_meshes.append([near_mesh, load(far_path) if ResourceLoader.exists(far_path) else near_mesh])
	for t in 3:
		var m := MultiMeshInstance3D.new()
		m.multimesh = MultiMesh.new()
		m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		m.multimesh.use_colors = true
		m.multimesh.mesh = _meshes[t][0]
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(m)
		_trees.append(m)
	if not World.deosai:
		_scatter()
		_prepare_plants()
	_trunk.radius = 0.28
	_trunk.height = 4.0
	_roads = TileStreamer.new().setup("roads", 512, Q[1].roads, _build_road, _attach_mesh.bind(_road_mat))
	_add_water(water_mat)
	if World.deosai:
		_scatter_stones(RandomNumberGenerator.new())
		if ResourceLoader.exists("res://props/deosai/meadow.gd"):
			add_child(load("res://props/deosai/meadow.gd").new())
	_flora = TileStreamer.new().setup("flora", 256, Q[1].flora, _build_flora, _attach_flora)
	for s: TileStreamer in [_roads, _flora]:
		add_child(s)
	World.quality_changed.connect(_on_quality)
	_on_quality(World.quality)


func _on_quality(q: int) -> void:
	_flora.set_radius(Q[q].flora)
	_roads.set_radius(Q[q].roads)
	far_detail = [.6, .8, 1.0][q]
	near_detail = [.7, 1.0, 1.0][q]
	if World.deosai and q<=1:
		# The plateau exposes more distant terrain than the dunes.
		far_detail *= .59
	_terrain_mat.set_shader_parameter("fine", 1.0 if q > 0 else 0.0)
	_last = Vector3.INF
	_trees_at = Vector2.INF


## Trees first appear at the river bend. Draw one of each behind the loading card, or the browser stops there for a second.
func _prepare_plants() -> void:
	_warm = Node3D.new()
	_warm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_warm)
	for pair: Array in _meshes:
		for mesh: Mesh in pair:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			mm.set_instance_color(0, Color.WHITE)
			var one := MultiMeshInstance3D.new()
			one.multimesh = mm
			_warm.add_child(one)


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _warm:
		_warm.global_position = cam.global_position - cam.global_basis.z * 9.0 - Vector3.UP
		_warm_frames += 1
		if _warm_frames > 12:
			_warm.queue_free()
			_warm = null
	var eye := cam.global_position
	var f := World.focus.global_position if is_instance_valid(World.focus) else eye
	var p := Vector2(f.x, f.z)
	for s: TileStreamer in [_roads, _flora]:
		s.update(p)
	if eye.distance_squared_to(_last) > 24.0 * 24.0:
		_last = eye
		_update_terrain(eye)
	_update_ground(p)
	_update_flora_lod(p)


# --- terrain ---------------------------------------------------------------
func _build_patch() -> void:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var w := PATCH + 1
	for z in w:
		for x in w:
			v.append(Vector3(x, 0, z))
	for z in PATCH:
		for x in PATCH:
			var a := z * w + x
			idx.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	for side in 4:                                    # skirts hide cracks between detail levels
		for k in PATCH:
			var c: Array = [
				[Vector3(k, 0, 0), Vector3(k + 1, 0, 0)], [Vector3(k + 1, 0, PATCH), Vector3(k, 0, PATCH)],
				[Vector3(0, 0, k + 1), Vector3(0, 0, k)], [Vector3(PATCH, 0, k), Vector3(PATCH, 0, k + 1)]][side]
			var o := v.size()
			v.append_array([c[0], c[1], c[0] + Vector3.UP, c[1] + Vector3.UP])
			idx.append_array([o, o + 2, o + 1, o + 1, o + 2, o + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	_patch = ArrayMesh.new()
	_patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


func _build_minmax() -> void:
	var base := PackedVector2Array()
	base.resize(64 * 64)
	# The high dunes can exceed the old map's 30 m margin. Sample the same
	# 32 m lattice on the grid the patch actually draws.
	var first := Vector2i((World.FINE.position + Vector2.ONE * World.HALF) / 256.)
	var tiles := Rect2i(first, Vector2i(World.FINE.size / 256.))
	for bz in 64:
		for bx in 64:
			var lo := INF
			var hi := -INF
			var tile := Vector2i(bx,bz)
			var inside := tiles.has_point(tile)
			var h := World.fine if inside else World.heights
			var stride := World.FINE_N if inside else World.N
			var step := 16 if inside else 4
			var origin := (tile-first if inside else tile)*8*step
			for z in 9:
				var row := (origin.y+z*step)*stride + origin.x
				for x in 9:
					var y := h[row + x*step]
					lo = minf(lo, y)
					hi = maxf(hi, y)
			base[bz * 64 + bx] = Vector2(lo - 30.0, hi + 30.0)
	_minmax = [base]
	var n := 64
	for l in 3:
		n >>= 1
		var up := PackedVector2Array()
		up.resize(n * n)
		var src := _minmax[l]
		for z in n:
			for x in n:
				var m := Vector2(INF, -INF)
				for k in 4:
					var s := src[(z * 2 + (k >> 1)) * n * 2 + x * 2 + (k & 1)]
					m = Vector2(minf(m.x, s.x), maxf(m.y, s.y))
				up[z * n + x] = m
		_minmax.append(up)


func _update_terrain(eye: Vector3) -> void:
	var want := {}
	for z in 8:
		for x in 8:
			_visit(3, x, z, eye, want)
	var rows: Array[PackedFloat32Array] = []
	var boxes: Array[AABB] = []
	rows.resize(SECTORS)
	boxes.resize(SECTORS)
	# Nearest patches first: the graphics chip then skips the costly sand shader wherever a dune hides the ground behind it.
	var order := []
	for k: Vector3i in want:
		var size := World.CELL * pow(2.0, k.z) * PATCH
		var corner := Vector2(k.x * size - World.HALF, k.y * size - World.HALF)
		var at := Vector2(eye.x, eye.z)
		order.append([at.distance_squared_to(at.clamp(corner, corner + Vector2(size, size))), k])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry: Array in order:
		var k: Vector3i = entry[1]
		var step := World.CELL * pow(2.0, k.z)
		var w := step * PATCH
		var o := Vector2(k.x * w - World.HALF, k.y * w - World.HALF)
		var up := maxi(0, -k.z)
		var l := maxi(0, k.z)
		var mm := _minmax[l][(k.y >> up) * (64 >> l) + (k.x >> up)]
		var box := AABB(Vector3(o.x, mm.x - step * 5, o.y), Vector3(w, mm.y - mm.x + step * 5, w))
		var s := posmod(int(floor((Vector2(o.x + w * 0.5 - eye.x, o.y + w * 0.5 - eye.z).angle() / TAU) * SECTORS)), SECTORS)
		boxes[s] = box if rows[s].is_empty() else boxes[s].merge(box)
		rows[s].append_array([step, 0, 0, o.x, 0, 1, 0, 0, 0, 0, step, o.y])
	for s in SECTORS:
		if _sectors.size() <= s:
			_sectors.append(_new_sector())
		var m := _sectors[s]
		@warning_ignore("integer_division")
		var n := rows[s].size() / 12
		m.visible = n > 0
		if n > 0:
			m.multimesh.instance_count = n
			m.multimesh.buffer = rows[s]
			m.custom_aabb = boxes[s]


func _new_sector() -> MultiMeshInstance3D:
	var m := MultiMeshInstance3D.new()
	m.multimesh = MultiMesh.new()
	m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	m.multimesh.mesh = _patch
	m.material_override = _terrain_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m)
	return m


func _visit(level: int, x: int, z: int, eye: Vector3, want: Dictionary) -> void:
	var s := 256.0 * pow(2.0, level)
	var up := maxi(0, -level)
	var l := maxi(0, level)
	var mm := _minmax[l][(z >> up) * (64 >> l) + (x >> up)]
	var lo := Vector3(x * s - World.HALF, mm.x, z * s - World.HALF)
	var d := eye.distance_to(eye.clamp(lo, Vector3(lo.x + s, mm.y, lo.z + s)))
	if (level > 0 or (level > -2 and World.FINE.encloses(Rect2(lo.x, lo.z, s, s)))) and d < s * Q[World.quality].split * (far_detail if level > 0 else near_detail):
		for k in 4:
			_visit(level - 1, x * 2 + (k & 1), z * 2 + (k >> 1), eye, want)
	else:
		want[Vector3i(x, z, level)] = true


func _add_horizon() -> void:
	var f := FileAccess.get_file_as_bytes(World.data_path("horizon.bin"))
	var b := f.slice(4).decompress(f.decode_s32(0), FileAccess.COMPRESSION_DEFLATE)
	var mat := _mat("horizon", {detail_tex = load(World.data_path("detail.png"))})
	if World.deosai:
		mat.set_shader_parameter("alpine", true)
		mat.set_shader_parameter("sea_level", World.base)
	mat.render_priority = 20
	var o := 0
	while o < b.size():                               # one piece per direction, so the mountains behind you are skipped
		var n := b.decode_s32(o)
		var ni := b.decode_s32(o + 4)
		o += 8
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.slice(o, o + n * 12).to_vector3_array()
		o += n * 12
		arr[Mesh.ARRAY_NORMAL] = b.slice(o, o + n * 12).to_vector3_array()
		o += n * 12
		arr[Mesh.ARRAY_COLOR] = b.slice(o, o + n * 16).to_color_array()
		o += n * 16
		arr[Mesh.ARRAY_INDEX] = b.slice(o, o + ni * 4).to_int32_array()
		o += ni * 4
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		add_child(_attach_mesh(Vector2i.ZERO, [mesh, null], mat))


# --- mesh tiles (build functions run on worker threads) ----------------------
func _arrays(b: PackedByteArray, has_uv: bool, has_plane := false) -> Array:
	var n := b.decode_s32(0)
	var ni := b.decode_s32(4)
	var o := 8
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.slice(o, o + n * 12).to_vector3_array()
	o += n * 12
	if has_uv:
		arr[Mesh.ARRAY_TEX_UV] = b.slice(o, o + n * 8).to_vector2_array()
		o += n * 8
	arr[Mesh.ARRAY_CUSTOM0] = b.slice(o, o + n * 4)
	o += n * 4
	if has_plane:
		arr[Mesh.ARRAY_CUSTOM1] = b.slice(o, o + n * 4)
		o += n * 4
	arr[Mesh.ARRAY_INDEX] = b.slice(o, o + ni * 4).to_int32_array()
	return arr


func _to_mesh(arr: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	var fmt := Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if arr[Mesh.ARRAY_CUSTOM1] != null:
		fmt |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	return m


func _solid(faces: PackedVector3Array) -> ConcavePolygonShape3D:
	var s := ConcavePolygonShape3D.new()
	s.backface_collision = true
	s.set_faces(faces)
	return s


## The whole river and lake surface is small enough to keep.
func _add_water(mat: Material) -> void:
	mat.set_shader_parameter("bed", World.fine_texture())
	mat.render_priority = -1 # draw the blended river before spray and precipitation
	var file := TileFile.new("water")
	for k: Vector2i in file.index:
		var arrays := _arrays(file.read(k), false)
		var mesh := _to_mesh(arrays)
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			World.water_level[Vector2i(floori(v.x / 32.0), floori(v.z / 32.0))] = v.y
		add_child(_attach_mesh(k, [mesh, null], mat))


func _build_road(_k: Vector2i, b: PackedByteArray) -> Array:
	var bridge := b.decode_s32(8)
	var body := b.slice(0, 8)
	body.append_array(b.slice(12))
	var shape: ConcavePolygonShape3D = null
	if bridge > 0:
		shape = _solid(b.slice(b.size() - bridge * 12).to_vector3_array())
	return [_to_mesh(_arrays(body, true)), shape]


func _attach_mesh(_k: Vector2i, built: Array, mat: Material) -> Node:
	var m := MeshInstance3D.new()
	m.mesh = built[0]
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if built[1]:
		m.add_child(_body(2, built[1]))
	return m


func _body(layer: int, shape: Shape3D = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	if shape:
		var c := CollisionShape3D.new()
		c.shape = shape
		body.add_child(c)
	return body


# --- trees and rocks -------------------------------------------------------
func _build_flora(_k: Vector2i, b: PackedByteArray) -> Array:
	var out := []
	var o := 20
	for t in 5:
		var n := b.decode_s32(t * 4)
		out.append(_reseat(b.slice(o, o + n * 64).to_float32_array(), t))
		o += n * 64
	return out


## Trees and stones were placed on the 8 m ground: put them on the 2 m ground and keep them off the piste.
func _reseat(a: PackedFloat32Array, kind: int) -> PackedFloat32Array:
	if a.is_empty() or not World.FINE.grow(256.0).has_point(Vector2(a[3], a[11])):
		return a
	var out := PackedFloat32Array()
	for i in range(0, a.size(), 16):
		if World.FINE.has_point(Vector2(a[i + 3], a[i + 11])):
			if kind >= 3 or absf(Track.lateral_at(a[i + 3], a[i + 11])) < 22.0:
				continue
			a[i + 7] = World.height_at(a[i + 3], a[i + 11]) - 0.05
		out.append_array(a.slice(i, i + 16))
	return out


func _attach_flora(k: Vector2i, built: Array) -> Node:
	var root := Node3D.new()
	var trunks := PackedFloat32Array()
	var ends := []
	for t in 5:
		var buf: PackedFloat32Array = built[t]
		if t < 3:
			trunks.append_array(buf)
			ends.append(trunks.size())
		if buf.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes[t][1]
		@warning_ignore("integer_division")
		mm.instance_count = buf.size() / 16
		mm.buffer = buf
		var i := MultiMeshInstance3D.new()
		i.multimesh = mm
		i.set_meta("kind", t)
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		root.add_child(i)
	var body := _body(2)
	root.add_child(body)
	var stones := PackedFloat32Array()
	stones.append_array(built[3])
	stones.append_array(built[4])
	root.set_meta("stones", [stones, built[3].size()])
	root.set_meta("trunks", trunks)
	root.set_meta("ends", ends)
	root.set_meta("body", body)
	root.set_meta("near", false)
	root.set_meta("pebbles", true)
	root.set_meta("center", (Vector2(k) + Vector2(0.5, 0.5)) * 256.0 - Vector2.ONE * World.HALF)
	return root


## Rocks a wheel cannot roll over stop the car. Smaller ones stay scenery.
func _add_stone(rid: RID, kind: int, t: Transform3D) -> void:
	var box: AABB = (_meshes[kind][1] as Mesh).get_aabb()
	var size := box.size * t.basis.get_scale()
	if size.y < 0.42:
		return
	var i := clampi(roundi((size.x + size.z) * 0.25 / 0.2), 2, 12)
	if not _stones.has(i):
		_stones[i] = SphereShape3D.new()
		_stones[i].radius = i * 0.2
	var p := t * box.get_center()
	# The top reaches the chassis, which rides 0.37 m above the ground.
	p.y = maxf(p.y + size.y * 0.42, World.height_at(p.x, p.z) + 0.56) - i * 0.2
	PhysicsServer3D.body_add_shape(rid, _stones[i].get_rid(), Transform3D(Basis(), p))


func _update_flora_lod(p: Vector2) -> void:
	for k: Vector2i in _flora.live:
		var root: Node3D = _flora.live[k]
		var off: Vector2 = (root.get_meta("center") - p).abs()
		var gap := maxf(off.x, off.y) - 128.0
		var near: bool = gap < Q[World.quality].flora_near
		var pebbles := gap < PEBBLES
		if pebbles != root.get_meta("pebbles"):
			root.set_meta("pebbles", pebbles)
			for c in root.get_children():
				if c is MultiMeshInstance3D and c.get_meta("kind") > 2:
					c.visible = pebbles
		if near == root.get_meta("near"):
			continue
		root.set_meta("near", near)
		_trees_at = Vector2.INF
		var rid: RID = root.get_meta("body").get_rid()
		PhysicsServer3D.body_clear_shapes(rid)
		if near:
			var b: PackedFloat32Array = root.get_meta("trunks")
			for i in range(0, b.size(), 16):
				PhysicsServer3D.body_add_shape(rid, _trunk.get_rid(), Transform3D(Basis(), Vector3(b[i + 3], b[i + 7] + 2.0, b[i + 11])))
			var pack: Array = root.get_meta("stones")
			b = pack[0]
			for i in range(0, b.size(), 16):
				_add_stone(rid, 3 if i < pack[1] else 4, Transform3D(Basis(Vector3(b[i], b[i + 4], b[i + 8]), Vector3(b[i + 1], b[i + 5], b[i + 9]), Vector3(b[i + 2], b[i + 6], b[i + 10])), Vector3(b[i + 3], b[i + 7], b[i + 11])))


	if not World.deosai and p.distance_squared_to(_trees_at) > 100.0:
		_trees_at = p
		_update_trees(p, Q[World.quality].flora_near)


func _update_trees(p: Vector2, reach: float) -> void:
	var rows: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for k: Vector2i in _flora.live:
		var root: Node3D = _flora.live[k]
		if not root.get_meta("near"):
			continue
		var b: PackedFloat32Array = root.get_meta("trunks")
		var ends: Array = root.get_meta("ends")
		var i := 0
		for t in 3:
			while i < ends[t]:
				var dx := b[i + 3] - p.x
				var dz := b[i + 11] - p.y
				if dx * dx + dz * dz < reach * reach:
					rows[t].append_array(b.slice(i, i + 16))
				i += 16
	_contact.trees = rows
	for t in 3:
		_trees[t].visible = not rows[t].is_empty()
		if _trees[t].visible:
			@warning_ignore("integer_division")
			_trees[t].multimesh.instance_count = rows[t].size() / 16
			_trees[t].multimesh.buffer = rows[t]
		(_meshes[t][1] as Mesh).surface_get_material(0).set_shader_parameter("swapped", Vector3(p.x, p.y, reach))


# One existing rock mesh per 256 m tile. Reuse this batch for the loose
# pebbles as well. Only the larger stones have a collision sphere.
func _scatter_stones(rng: RandomNumberGenerator) -> void:
	var granite: ShaderMaterial
	if World.deosai:
		rng.seed = 31498
		granite = ShaderMaterial.new()
		granite.shader = load("res://props/deosai/granite.gdshader")
		granite.set_shader_parameter("detail_tex", load(World.data_path("detail.png")))
		granite.set_shader_parameter("stone", load(World.data_path("gravel.png")))
	var tiles := World.rock_tiles()
	for key: Vector2i in tiles:
		var group: PackedVector3Array = tiles[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[rng.randi_range(3,4)][0]
		mm.instance_count = group.size()
		var body := _body(2)
		add_child(body)
		for i in group.size():
			var stone := group[i]
			var r := stone.y
			var p := World.ground(stone.x,stone.z)
			var b := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(1.08,rng.randf_range(.92,1.23),1.)*r)
			# Fit the footprint to the ground. Sink the base farther on a convex crest.
			var reach := r*.73
			var west := World.height_at(p.x-reach,p.z)
			var east := World.height_at(p.x+reach,p.z)
			var north := World.height_at(p.x,p.z-reach)
			var south := World.height_at(p.x,p.z+reach)
			var up := Vector3(west-east,2.*reach,north-south).normalized()
			var dip := clampf(p.y-.5*minf(west+east,north+south),0.,.18*r)
			var seat := p-Vector3.UP*(r*(.186 if World.deosai else .10)+dip)
			b = Basis(Quaternion(Vector3.UP,up))*b
			mm.set_instance_transform(i,Transform3D(b,seat))
			if r < .5:
				continue
			_contact.add_plant(p,r*.4)
			var slot := roundi(r*10.)
			if not _boulders.has(slot):
				var sphere := SphereShape3D.new()
				sphere.radius = r
				_boulders[slot] = sphere
			PhysicsServer3D.body_add_shape(body.get_rid(),_boulders[slot].get_rid(),Transform3D(Basis(),p-Vector3.UP*.10*r))
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mm
		if granite:
			batch.material_override = granite
		batch.visibility_range_end = PEBBLES+88.
		batch.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(batch)


# The root edge follows the slope. The stems stay vertical through chase
# angles and turn towards the image plane only for overhead cameras.
const SCRUB_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
global uniform float wetness;
global uniform float snow_cover;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying float height;
varying float brightness;
varying float coverage;
varying float loose;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 eye = CAMERA_POSITION_WORLD-root;
	float dist = max(.01,length(eye));
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z)+vec3(.0001,0.,0.));
	vec3 up = mix(vec3(0.,1.,0.),INV_VIEW_MATRIX[1].xyz,smoothstep(.72,.99,eye.y/dist));
	height = 1.-UV.y;
	float seed = INSTANCE_CUSTOM.g;
	float tile = floor(INSTANCE_CUSTOM.r+.01);
	float shaded = (INSTANCE_CUSTOM.r-tile)*1.25*(1.-clamp(wetness+snow_cover,0.,1.));
	float h = length(MODEL_MATRIX[1].xyz);
	vec3 offset = right*VERTEX.x*length(MODEL_MATRIX[0].xyz);
	vec3 p = root+offset+up*(height*h);
	p.y += dot(offset.xz,INSTANCE_CUSTOM.ba*2.-1.)*(1.-height);
	p.x += h*height*(.016+.008*sin(TIME*2.+seed*12.+root.z));
	UV = .5*(vec2(mod(tile,2.),floor(tile*.5))+vec2(seed>.5 ? 1.-UV.x : UV.x,UV.y));
	brightness = (.40+.24*seed)*(1.-.52*shaded);
	loose = smoothstep(7.,24.,dist);
	coverage = tile==0. ? .42 : .30;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
}

void fragment() {
	vec4 leaf = texture(atlas,UV);
	ALPHA = leaf.a;
	// Far away the gaps between twigs are smaller than a pixel. A fixed limit grows a solid ball,
	// so let the share of drawn pixels follow the average coverage instead.
	float grain = fract(52.9829*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	ALPHA_SCISSOR_THRESHOLD = mix(coverage,.14+.62*grain,loose);
	NORMAL = VIEW_MATRIX[1].xyz;
	vec3 dry = leaf.rgb*brightness;
	ALBEDO = mix(dry*(1.-wetness*.28),vec3(.78,.80,.82),snow_cover*smoothstep(.41,.98,height)*.57);
}
"""


func _sprig(tile: int, seed: float, p: Vector3) -> Color:
	var n := World.normal_at(p.x,p.z)
	var slope := -.5/maxf(n.y,.5)
	# The fraction of the tile number carries how much a dune shades this plant.
	return Color(float(tile)+.8*(1.-World.sun_at(p.x,p.z)),seed,.5+n.x*slope,.5+n.z*slope)


func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9507
	var shrub := QuadMesh.new()
	var sprigs := ShaderMaterial.new()
	sprigs.shader = Shader.new()
	sprigs.shader.code = SCRUB_SHADER
	sprigs.set_shader_parameter("atlas", preload("res://props/nature/scrub.png"))
	shrub.material = sprigs
	for start in range(0,ceili(Track.length),100):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = shrub
		var instances: Array[Transform3D] = []
		var cards: Array[Color] = []
		for sapling: Array in World.map_data.get("saplings", []):
			var tree := Vector3(sapling[0],sapling[1],sapling[2])
			if tree.x < start or tree.x >= start+100:
				continue
			var base := Track.pose_at(tree.x, tree.y).origin
			instances.append(Transform3D(Basis.from_scale(Vector3(tree.z*.82,tree.z,tree.z*.82)),base))
			cards.append(_sprig(3,rng.randf(),base))
			_contact.add_plant(base,tree.z*.13)
		for group in 70:
			var s := start + rng.randf()*100.
			if rng.randf() < .69 * Track.sand_at(s):
				continue
			var side := -1. if rng.randf()<.5 else 1.
			var t := Track.pose_at(s, (9. + 55.*pow(rng.randf(),1.55)) * side)
			for j in rng.randi_range(2,7):
				var p := t.origin + Vector3(rng.randfn()*2.5,0,rng.randfn()*2.5)
				if absf(Track.lateral_at(p.x,p.z)) < 8. or World.is_water(p.x,p.z):
					continue
				p.y = World.height_at(p.x,p.z)
				var tile := mini(2,rng.randi_range(0,4))
				# Many small ones and a few large ones, as on the real plain.
				var h := lerpf(.24,.82,pow(rng.randf(),1.6)) if tile == 2 else lerpf(.26,1.2,pow(rng.randf(),2.))
				h *= Settings.SCRUB_HEIGHT
				var w := h*rng.randf_range(.85,1.28)
				instances.append(Transform3D(Basis.from_scale(Vector3(w,h,w)),p-Vector3.UP*(h*.035)))
				cards.append(_sprig(tile,rng.randf(),p))
				if tile != 2:
					_contact.add_plant(p,w*.19)
		mm.instance_count = instances.size()
		for i in instances.size():
			mm.set_instance_transform(i,instances[i])
			mm.set_instance_custom_data(i,cards[i])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mm
		batch.extra_cull_margin = 3.
		batch.visibility_range_end = 169.
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
	_scatter_stones(rng)


# --- ground collision ------------------------------------------------------
func _update_ground(p: Vector2) -> void:
	var c := Vector2i(((p + Vector2.ONE * World.HALF) / 256.0).floor())
	for o: Vector2i in AROUND:                        # own tile first, then one neighbour per frame
		var k := c + o
		if k.x < 0 or k.y < 0 or k.x > 63 or k.y > 63 or _ground.has(k):
			continue
		_ground[k] = _fine_ground(k) if World.FINE.encloses(Rect2(Vector2(k) * 256.0 - Vector2.ONE * World.HALF, Vector2(256, 256))) else _body(1, _solid(_ground_faces(k)))
		add_child(_ground[k])
		break
	for k: Vector2i in _ground.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > 2:
			_ground[k].queue_free()
			_ground.erase(k)
	if World.focus_pending and is_instance_valid(World.focus) and _roads.has_tile_at(p):
		World.focus_pending = false
		World.focus_ready.emit()


## 2 m height field. Its diagonals can differ from the drawn ones by a few centimetres, so wheels must use World.height_at.
func _fine_ground(k: Vector2i) -> StaticBody3D:
	var shape := HeightMapShape3D.new()
	shape.map_width = 129
	shape.map_depth = 129
	var corner := Vector2(k) * 256.0 - Vector2.ONE * World.HALF
	var o := Vector2i((corner - World.FINE.position) / World.FINE_CELL)
	var data := PackedFloat32Array()
	for z in 129:
		var row := (o.y + z) * World.FINE_N + o.x
		data.append_array(World.fine.slice(row, row + 129))
	shape.map_data = data
	var body := _body(1, shape)
	(body.get_child(0) as Node3D).scale = Vector3(World.FINE_CELL, 1.0, World.FINE_CELL)
	body.position = Vector3(corner.x + 128.0, 0.0, corner.y + 128.0)
	return body


## Triangles rather than HeightMapShape3D, so the diagonals match the drawn terrain exactly.
func _ground_faces(k: Vector2i) -> PackedVector3Array:
	var f := PackedVector3Array()
	f.resize(32 * 32 * 6)
	var h := World.heights
	var n := World.N
	var ox := k.x * 256.0 - World.HALF
	var oz := k.y * 256.0 - World.HALF
	var w := 0
	for z in 32:
		var row := (k.y * 32 + z) * n + k.x * 32
		for x in 32:
			var i := row + x
			var x0 := ox + x * 8.0
			var z0 := oz + z * 8.0
			var b := Vector3(x0 + 8.0, h[i + 1], z0)
			var d := Vector3(x0, h[i + n], z0 + 8.0)
			f[w] = Vector3(x0, h[i], z0)
			f[w + 1] = b
			f[w + 2] = d
			f[w + 3] = b
			f[w + 4] = Vector3(x0 + 8.0, h[i + n + 1], z0 + 8.0)
			f[w + 5] = d
			w += 6
	return f


# --- helpers ---------------------------------------------------------------
func _mat(shader: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/%s.gdshader" % shader)
	if shader in ["terrain", "road"]:
		m.set_shader_parameter("scan_color", load("res://materials/scan_color.png"))
		m.set_shader_parameter("scan_normal", load("res://materials/scan_normal.png"))
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m
