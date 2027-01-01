class_name TileStreamer extends Node3D
## Keeps the tiles of one TileFile alive around a point. `build` runs on a worker thread, `attach` on the main thread.

var tiles: TileFile
var size: float
var radius: float
var build: Callable            ## (key, bytes) -> Array
var attach: Callable           ## (key, Array) -> Node
var budget := 1                ## tiles attached per frame
var complete := false
var live: Dictionary = {}
var _pending: Dictionary = {}
var _done: Array = []
var _mutex := Mutex.new()
var _center := Vector2i(-999, -999)
var _force := true
var _todo: Array[Vector2i] = []                  ## browser build: no threads, so tiles are built here in small slices
static var _threads := OS.has_feature("threads") or not OS.has_feature("web")
static var _frame := -1
static var _spent := 0


func setup(file: String, tile_size: float, r: float, build_fn: Callable, attach_fn: Callable) -> TileStreamer:
	name = file.to_pascal_case()
	tiles = TileFile.new(file)
	size = tile_size
	radius = r
	build = build_fn
	attach = attach_fn
	return self


func set_radius(r: float) -> void:
	radius = r
	_force = true


## True when the tile under p is in the scene, or no tile exists there.
func has_tile_at(p: Vector2) -> bool:
	var k := Vector2i(((p + Vector2.ONE * World.HALF) / size).floor())
	return live.has(k) or not tiles.index.has(k)


func _distance(key: Vector2i, p: Vector2) -> float:
	var lo := Vector2(key) * size - Vector2.ONE * World.HALF
	return p.distance_to(p.clamp(lo, lo + Vector2.ONE * size))


func update(p: Vector2) -> void:
	var c := Vector2i(((p + Vector2.ONE * World.HALF) / (size * 0.25)).floor())
	if c != _center or _force:
		_center = c
		_force = false
		_refresh(p)
	if not _threads:
		_slice()
	_mutex.lock()
	var ready_now := _done.slice(0, budget)
	_done = _done.slice(budget)
	_mutex.unlock()
	for r: Array in ready_now:
		if _threads: WorkerThreadPool.wait_for_task_completion(_pending[r[0]])
		_pending.erase(r[0])
		var node: Node = attach.call(r[0], r[1])
		live[r[0]] = node
		add_child(node)
	complete = _pending.is_empty()


func _refresh(p: Vector2) -> void:
	var reach := int(ceil(radius / size)) + 1
	var mid := Vector2i(((p + Vector2.ONE * World.HALF) / size).floor())
	var want: Array = []
	for y in range(mid.y - reach, mid.y + reach + 1):
		for x in range(mid.x - reach, mid.x + reach + 1):
			var k := Vector2i(x, y)
			if tiles.index.has(k) and not live.has(k) and not _pending.has(k):
				var d := _distance(k, p)
				if d < radius:
					want.append([d, k])
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for w: Array in want:
		_pending[w[1]] = true
		if _threads:
			_pending[w[1]] = WorkerThreadPool.add_task(_work.bind(w[1]))
		else:
			_todo.append(w[1])
	for k: Vector2i in live.keys():
		if _distance(k, p) > radius + size * 0.5:
			live[k].queue_free()
			live.erase(k)


## At most one tile per frame over all layers once the player is in the world; faster while the loading screen is up.
func _slice() -> void:
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_spent = 0
	var limit := 60000 if World.focus_pending else 3000
	while not _todo.is_empty() and _spent < limit:
		var t := Time.get_ticks_usec()
		_work(_todo.pop_front())
		_spent += Time.get_ticks_usec() - t


func _work(key: Vector2i) -> void:
	var out: Array = build.call(key, tiles.read(key))
	_mutex.lock()
	_done.append([key, out])
	_mutex.unlock()


# Finish readers of the previous mask before World or Track releases it.
func _exit_tree() -> void:
	if _threads:
		for task: int in _pending.values():
			WorkerThreadPool.wait_for_task_completion(task)
