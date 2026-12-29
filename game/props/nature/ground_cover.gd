class_name GroundCover extends Node3D
## Three draw calls. A wrapping 11 x 11 grid avoids rebuilding the interior
## when crossing a tile boundary. Only the entering strip is rewritten.
const N := 11
const SIZE := 10
const DENSITY := [53,15,16]
const PLANES := [3,4,1]
const DIR := "res://props/nature/"
const EMPTY := Transform3D(Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO),Vector3.ZERO)
var _batches: Array[MultiMesh] = []
var _blocked: PackedByteArray
var _rng := RandomNumberGenerator.new()
var _center := Vector2i(-10000,-10000)
var _order: Array[Vector2i] = []
var _slots: Array[Vector2i] = []
var _index := 0
var _kind := 0
var _item := 0
var _cluster := Vector2.ZERO
@onready var world := get_node("/root/World")

func _ready() -> void:
	_blocked = FileAccess.get_file_as_bytes(DIR+"exclude.bin").decompress(2097152,FileAccess.COMPRESSION_DEFLATE)
	for z in range(-5,6):
		for x in range(-5,6):
			_order.append(Vector2i(x,z))
	_slots.resize(N*N)
	_slots.fill(_center)
	_order.sort_custom(func(a:Vector2i,b:Vector2i): return a.length_squared()<b.length_squared())
	for k in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh(k)
		mm.instance_count = N*N*DENSITY[k]
		_batches.append(mm)
		var m := MultiMeshInstance3D.new()
		m.multimesh = mm
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(m)
	visible = world.quality>0

func _mesh(k: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in PLANES[k]:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,PI*j/PLANES[k])
		var u := dir * float([.285,.49,.257][k])
		var v := Vector3.UP * (.47 if k==0 else .91)
		var base := Vector3.DOWN*.045
		if k==2:
			base = Vector3(0,.018,-.29)
			v = Vector3.BACK*.58
		elif k==1:
			base += dir.cross(Vector3.UP)*(.127 if j%2 else -.118)
			v *= .83+.17*cos(j*2.53)
			v += dir*.14
		else:
			v *= .8+.2*sin(j*2.81)
			v += dir*.091
		var points := [base-u,base+u,base+u+v,base-u+v]
		for n in [0,1,2,0,2,3]:
			st.set_uv([Vector2.DOWN,Vector2.ONE,Vector2.RIGHT,Vector2.ZERO][n])
			st.set_normal(Vector3.UP)
			st.add_vertex(points[n])
	var mat := ShaderMaterial.new()
	mat.shader = load(DIR+"cover.gdshader")
	mat.set_shader_parameter("atlas",load(DIR+"cover.png"))
	mat.set_shader_parameter("kind",k)
	st.set_material(mat)
	return st.commit()

func _allowed(x: float,z: float, dry := false) -> bool:
	if not world.in_bounds(x,z,1.0): return false
	var ground: StringName = world.surface_at(x,z)
	if ground != &"grass" and not (dry and ground == &"gravel"): return false
	var bit := int((x+8192)*.25)+4096*int((z+8192)*.25)
	return (_blocked[bit>>3] & (1<<(bit&7)))==0

func _tile(cell: Vector2i, slot: int, limit: int) -> bool:
	# Hedgerow boundaries and parallel rows in level irrigated plots.
	# Use the same deterministic mask when resuming a partially filled slot.
	var middle := (Vector2(cell)+Vector2(.5,.5))*SIZE
	var planted:bool = hash(cell)%3!=0 and _allowed(middle.x,middle.y) and world.normal_at(middle.x,middle.y).y>.997
	if _kind==0 and _item==0:
		_rng.seed = hash(cell)
	for k in range(_kind,3):
		var count: int = DENSITY[k]
		var mm := _batches[k]
		for i in range(_item,count):
			if i%8==0 and Time.get_ticks_usec()>=limit:
				_kind = k
				_item = i
				return false
			var index := slot*count+i
			# Grass spreads in loose tussocks around a parent plant.
			if k!=0 or i%4==0:
				_cluster = (Vector2(cell)+Vector2(_rng.randf(),_rng.randf()))*SIZE
			var x := _cluster.x+_rng.randf_range(-.54,.54)
			var z := _cluster.y+_rng.randf_range(-.54,.54)
			if planted and k!=2:
				var local := Vector2((i%9)*.94-3.76,floori(i/9.)*1.18-3.03)
				if k==1: local = Vector2(i*.65-4.55,4.38)
				local=local.rotated(.13*sin(floor(cell.y/4.)))
				x = middle.x+local.x+_rng.randf_range(-.13,.13)
				z = middle.y+local.y+_rng.randf_range(-.13,.13)
			# Windblown litter and isolated tussocks on bare plots. Keep
			# the same road, landmark and footprint exclusions as fields.
			var sparse := (k == 2 or (k == 0 and i < 9)) and not planted
			if not _allowed(x,z,sparse):
				mm.set_instance_transform(index,EMPTY)
				continue
			var scale_ := _rng.randf_range(.42,1.14)
			if sparse and k == 0 and world.surface_at(x,z) == &"gravel": scale_ *= .64
			if planted and k!=2: scale_ = _rng.randf_range(.97,1.32)
			var rot := Basis(Vector3.UP,_rng.randf()*TAU)
			if k==2:
				# Match the exact terrain triangle beneath the leaf litter.
				var h: float = world.height_at(x,z)
				var up := Vector3(h-world.height_at(x+.08,z),.08,h-world.height_at(x,z+.08)).normalized()
				rot = Basis(Quaternion(Vector3.UP,up))*rot
			var tr := Transform3D(rot.scaled(Vector3.ONE*scale_),world.ground(x,z))
			mm.set_instance_transform(index,tr)
		_item = 0
	_kind = 0
	return true

func _process(_dt: float) -> void:
	if world.quality==0:
		if visible: hide()
		return
	if not visible: show()
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	_update(camera.global_position)

func _update(at: Vector3) -> void:
	var cell := Vector2i(floori(at.x/SIZE),floori(at.z/SIZE))
	if cell!=_center:
		_center = cell
		_index = 0
		_kind = 0
		_item = 0
	if _index>=_order.size(): return
	var limit := Time.get_ticks_usec()+650
	while _index<_order.size():
		var q := _center+_order[_index]
		var slot := posmod(q.x,N)+posmod(q.y,N)*N
		if _slots[slot]!=q:
			# A teleport can interrupt a partially written slot.
			_slots[slot] = Vector2i(-10000,-10000)
			if not _tile(q,slot,limit): return
			_slots[slot] = q
		_index += 1
