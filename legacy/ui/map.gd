extends Control

var world
var full := false
var center := Vector2.ZERO
var location := Vector2.ZERO
var heading := 0.0
var zoom := 1.0
var texture: Texture2D
var waypoint
var goal
var route := PackedVector3Array()
var pressed_at := Vector2.ZERO
var drag := false
var hint := ""
var hovered := ""
var next_route := 0
var last_center := Vector2.INF
var last_heading := INF
const MINT = Color("aacac3")
const GOLD = Color("d7b889")

func _ready():
	world = get_node("/root/World")
	var path := "res://world_data/map.jpg"
	if ResourceLoader.exists(path):
		texture = load(path)
	else:
		var img := Image.load_from_file(path)
		if img:
			texture = ImageTexture.create_from_image(img)
	mouse_filter = MOUSE_FILTER_IGNORE

func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func ratio() -> float:
	return zoom * minf(size.x,size.y)/16384 if full else 0.24

func screen(p: Vector2) -> Vector2:
	return size/2 + (p-center).rotated(0 if full else -heading)*ratio()

func tick(p: Vector3, destination):
	location = flat(p)
	var camera := get_viewport().get_camera_3d()
	if camera:
		heading = flat(-camera.global_basis.z).angle() + PI/2
	if not full:
		center = location
	var redraw: bool = last_center.distance_to(location)>0.35 or absf(last_heading-heading)>0.015 or goal!=destination
	goal = destination
	var end = waypoint if waypoint!=null else goal
	if end!=null and Time.get_ticks_msec()>=next_route:
		next_route = Time.get_ticks_msec()+1000
		route = world.road_path(p,end)
		redraw = true
	if redraw:
		last_center = location
		last_heading = heading
		queue_redraw()

func expand(value: bool):
	full = value
	if full:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		center = Vector2.ZERO
		zoom = 1
	else:
		set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
		offset_left = 22
		offset_right = 238
		offset_top = -238
		offset_bottom = -22
	drag = false
	hovered = ""
	mouse_filter = MOUSE_FILTER_STOP if full else MOUSE_FILTER_IGNORE
	queue_redraw()

func _gui_input(event):
	if event is InputEventMouseMotion:
		if drag:
			center -= event.relative/ratio()
		hovered = ""
		var best := 13.0
		for l in world.landmarks.values():
			var dist := screen(flat(l.pos)).distance_to(event.position)
			if dist<best:
				hovered = l.name
				best = dist
		queue_redraw()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			drag = event.pressed
			if drag:
				pressed_at = event.position
			elif pressed_at.distance_to(event.position)<5:
				var q: Vector2 = center+(event.position-size/2)/ratio()
				if world.in_bounds(q.x,q.y,0):
					waypoint = world.ground(q.x,q.y)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			waypoint = null
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var offset: Vector2 = event.position-size/2
			var anchor := center+offset/ratio()
			zoom = clampf(zoom*(1.35 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.35),1,32)
			center = anchor-offset/ratio()
		queue_redraw()

# Small shapes are collected and drawn in one go: separate draws are slow in browsers.
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _index := PackedInt32Array()

func shape(points: Array, color: Color):
	var base := _points.size()
	for p: Vector2 in points:
		_points.append(p)
		_colors.append(color)
	for i in range(2,points.size()):
		_index.append_array([base,base+i-1,base+i])

func diamond(pos: Vector2, color: Color, radius: float):
	shape([pos+Vector2.UP*radius,pos+Vector2.RIGHT*radius,pos+Vector2.DOWN*radius,pos+Vector2.LEFT*radius],color)

func disc(pos: Vector2, radius: float, color: Color):
	var ring := []
	for i in 16:
		ring.append(pos+Vector2.RIGHT.rotated(i*TAU/16)*radius)
	shape(ring,color)

func stroke(a: Vector2, b: Vector2, color: Color, width: float):
	var side := (b-a).normalized().orthogonal()
	var base := _points.size()
	var clear := Color(color,0)
	for p: Vector2 in [a,b]:
		for k in 4:
			_points.append(p+side*[-width*.5-.5,-width*.5+.5,width*.5-.5,width*.5+.5][k])
			_colors.append(clear if k in [0,3] else color)
	for k in 3:
		_index.append_array([base+k,base+k+1,base+k+4,base+k+1,base+k+5,base+k+4])

func flush():
	if _index.size():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_index,_points,_colors)
	_points.clear()
	_colors.clear()
	_index.clear()

func _draw():
	var origin := size/2
	var font := ThemeDB.fallback_font
	var dark := Color("11191e")
	if full:
		draw_rect(Rect2(Vector2.ZERO,size),dark)
		if texture:
			draw_texture_rect(texture,Rect2(screen(Vector2(-8192,-8192)),Vector2.ONE*16384*ratio()),false)
	else:
		draw_circle(origin,106,dark)
		var poly := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 64:
			var offset := Vector2.RIGHT.rotated(i*TAU/64)*91
			poly.append(origin+offset)
			uv.append((center+offset.rotated(heading)/ratio())/16384+Vector2.ONE*0.5)
		if texture:
			draw_polygon(poly,PackedColorArray([Color.WHITE]),uv,texture)
		for i in 32:
			var dir := Vector2.UP.rotated(i*TAU/32-heading)
			if i%8==0:
				draw_string(font,origin+dir*98+Vector2(-5,5),"NESW"[i/8],HORIZONTAL_ALIGNMENT_LEFT,-1,13,GOLD)
			else:
				stroke(origin+dir*92,origin+dir*96,MINT,1.5)
	for i in range(1,route.size()):
		var a := screen(flat(route[i-1]))
		var b := screen(flat(route[i]))
		if full or (a.distance_to(origin)<91 and b.distance_to(origin)<91):
			stroke(a,b,MINT,3)
	for l in world.landmarks.values():
		var point := screen(flat(l.pos))
		if full or point.distance_to(origin)<84:
			diamond(point,dark,8)
			diamond(point,Color.WHITE,5)
	for pin in [goal,waypoint]:
		if pin!=null:
			var pos := screen(flat(pin))
			if not full:
				pos = origin+(pos-origin).limit_length(82)
			diamond(pos,dark,11)
			diamond(pos,GOLD if pin==goal else MINT,8)
	for v in get_tree().get_nodes_in_group("vehicle"):
		var spot := screen(flat(v.global_position))
		if not full and spot.distance_to(origin)>78:
			continue
		var jeep: bool = v.get("four")==true or v.get("jeep")==true
		disc(spot,11,dark)
		stroke(spot+Vector2(-6,1),spot+Vector2(6,1),MINT,3)
		for side in [-5,5]:
			disc(spot+Vector2(side,4),2.5,MINT)
		if jeep:
			shape([spot+Vector2(-5,-5),spot+Vector2(4,-5),spot+Vector2(4,0),spot+Vector2(-5,0)],MINT)
		else:
			stroke(spot+Vector2(5,1),spot+Vector2(2,-6),MINT,2)
	flush()
	if full:                                  # place names, skipping any that would overlap
		var used: Array[Rect2] = [Rect2(0,size.y-44,size.x,44),Rect2(0,0,300,48),Rect2(screen(location)-Vector2.ONE*14,Vector2.ONE*28)]
		for pin in [goal,waypoint]:
			if pin!=null: used.append(Rect2(screen(flat(pin))-Vector2.ONE*12,Vector2.ONE*24))
		for landmark in world.landmarks.values():
			used.append(Rect2(screen(flat(landmark.pos))-Vector2.ONE*8,Vector2.ONE*16))
		for vehicle in get_tree().get_nodes_in_group("vehicle"):
			used.append(Rect2(screen(flat(vehicle.global_position))-Vector2.ONE*11,Vector2.ONE*22))
		for l in world.landmarks.values():
			var at := screen(flat(l.pos))
			var width := font.get_string_size(l.name,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
			for offset in [Vector2(13,5),Vector2(-13-width,5),Vector2(-width/2,-15),Vector2(-width/2,25),Vector2(19,32),Vector2(-width-19,-26)]:
				var box := Rect2(at+offset-Vector2(3,15),Vector2(width+6,20))
				if not Rect2(Vector2.ZERO,size).encloses(box): continue
				if used.any(func(r: Rect2) -> bool: return r.intersects(box)):
					continue
				used.append(box)
				draw_string_outline(font,at+offset,l.name,HORIZONTAL_ALIGNMENT_LEFT,-1,15,5,dark)
				draw_string(font,at+offset,l.name,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
				break
	var here := screen(location)
	var dir := Vector2.UP.rotated(heading if full else 0)
	draw_colored_polygon(PackedVector2Array([here+dir*12,here+dir.rotated(2.4)*10,here+dir.rotated(-2.4)*10]),Color.WHITE)
	if full:
		draw_rect(Rect2(0,size.y-44,size.x,44),dark)
		draw_string(font,Vector2(18,size.y-15),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,17,GOLD)
		draw_string(font,Vector2(16,36),hovered,HORIZONTAL_ALIGNMENT_LEFT,-1,21)
