extends Camera3D
## Free camera, landmark screenshots and the repeatable benchmark route.

var _a: Dictionary
var _t := 0.0
var _ms: PackedFloat32Array = []
var _busy := false


func _init(args: Dictionary = {}) -> void:
	_a = args


func _ready() -> void:
	far = 45000.0
	near = 0.3
	fov = 62.0
	current = true
	if _a.has("shot"):                                    # --shot=2300 --right=-6 --up=1.6 --yaw=20 --pitch=-4 ; --at=x,z replaces the track position
		var t := Track.pose_at(float(_a.shot), float(_a.get("right", "0")))
		var e := t.origin
		if _a.has("at"):
			var c: PackedStringArray = _a.at.split(",")
			e = World.ground(float(c[0]), float(c[1]))
		e.y += float(_a.get("up", "1.6"))
		var d := (-t.basis.z).rotated(Vector3.UP, -deg_to_rad(float(_a.get("yaw", "0"))))      # + yaw looks right
		d.y = tan(deg_to_rad(float(_a.get("pitch", "-3"))))
		look_at_from_position(e, e + d)
	else:
		if _a.has("autores"):
			add_child(AutoResolution.new())
		global_position = Track.pos_at(0) + Vector3.UP * 2.2


func _process(dt: float) -> void:
	_t += dt
	if _a.has("shot") and _t > float(_a.get("wait", "6")) and not _busy:
		_busy = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_a.get("out", "user://shot.png"))
		print("SHOT fps=", Engine.get_frames_per_second(), _stats())
		get_tree().quit()
	elif _a.has("bench"):
		_bench(dt)


func _stats() -> String:
	return " scale=%.2f draws=%d tris=%d vram_mb=%d mem_mb=%d" % [
		get_tree().root.scaling_3d_scale,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		int(OS.get_static_memory_usage() / 1048576.0)]


func _bench(dt: float) -> void:
	if _t < 8.0:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		look_at(Track.pos_at(20.0) + Vector3.UP * 2)
		return
	_ms.append(dt * 1000.0)
	var s := (_t - 8.0) * 22.0                               # 80 km/h round the track
	var p := Track.pos_at(s) + Vector3.UP * 2.2
	global_position = p
	look_at(Track.pos_at(s + 24.0) + Vector3.UP * 1.6)
	if _t > 8.0 + float(_a.get("secs", "60")):
		var a := Array(_ms)
		a.sort()
		var sum := 0.0
		for m: float in a:
			sum += m
		var n := a.size()
		print("BENCH quality=%d frames=%d avg_fps=%.1f median_ms=%.1f p95_ms=%.1f p99_ms=%.1f max_ms=%.0f" % [World.quality, n, 1000.0 * n / sum, a[int(n * 0.5)], a[int(n * 0.95)], a[int(n * 0.99)], a[-1]], _stats())
		get_tree().quit()
