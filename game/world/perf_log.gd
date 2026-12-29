extends Node
## Developer mode only (`--perf`, or ?a=perf in the browser): prints a line every 3 s and, in the browser, offers gd("code") in the console,
## which runs a GDScript function body with `main` and `tree` at hand and returns its result as text.
var _t := 0.0
var _n := 0
var _proc := 0.0
var _phys := 0.0
var _main: Node
var _cb: JavaScriptObject

func _init(main: Node) -> void:
	_main = main

func _ready() -> void:
	if OS.has_feature("web"):
		_cb = JavaScriptBridge.create_callback(_run)
		JavaScriptBridge.get_interface("window").gd_run = _cb
		JavaScriptBridge.eval("window.gd=c=>{window.gd_out='';gd_run(c);return window.gd_out}", true)

func _run(a: Array) -> void:
	var g := GDScript.new()
	g.source_code = "extends RefCounted\nfunc go(main: Node, tree: SceneTree):\n\t" + str(a[0]).replace("\n", "\n\t") + "\n"
	var out := "compile error"
	if g.reload() == OK:
		out = str(g.new().go(_main, get_tree()))
	JavaScriptBridge.get_interface("window").gd_out = out

func _process(dt: float) -> void:
	_t += dt
	_n += 1
	_proc += Performance.get_monitor(Performance.TIME_PROCESS)
	_phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	if _t < 3.0:
		return
	print("PERF fps=%.1f process=%.1f physics=%.1f draws=%d tris=%dk scale=%.2f q=%d" % [_n / _t, _proc / _n * 1000.0, _phys / _n * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000), get_tree().root.scaling_3d_scale, World.quality])
	_t = 0.0
	_n = 0
	_proc = 0.0
	_phys = 0.0
