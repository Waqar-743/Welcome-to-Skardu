extends Node3D
## Finds what the E key can do here: talk to any person, enter any motorcycle, car or van.
## Street people carry the group "talkable". Parked and stopped cars are scenery until someone enters them.

const PEOPLE := 3.2          ## metres
const REACH := 2.1           ## metres from the side of a vehicle, not from its middle
const NAMES := {bike_still = "motorcycle", sedan = "car", suv = "SUV", van = "van"}
const KEEP := 6              ## borrowed vehicles left standing before the oldest is put away
const Borrowed := preload("res://actors/vehicles/drive.gd")

var player: CharacterBody3D
var best := {}               ## kind, node, text, at
var _marker := Label3D.new()
var _borrowed: Array[Node3D] = []


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_marker.text = "E"
	_marker.font_size = 44
	_marker.outline_size = 16
	_marker.modulate = Color("f4d9a4")
	_marker.outline_modulate = Color("11191e")
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.fixed_size = true
	_marker.pixel_size = .0009
	_marker.no_depth_test = true
	_marker.hide()
	add_child(_marker)


func clear() -> void:
	best = {}
	_marker.hide()


## Lower is better. What the camera looks at wins over something nearer behind the player.
func _score(at: Vector3, distance: float) -> float:
	var to := at - player.global_position
	to.y = 0.
	if to.length() < .4:
		return distance
	var look := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
	return distance + 1.3 * (1. - to.normalized().dot(look))


func _offer(kind: StringName, node: Node3D, text: String, at: Vector3, distance: float, extra = null) -> void:
	var s := _score(at, distance)
	if best.is_empty() or s < best.score:
		best = {kind = kind, node = node, text = text, at = at, score = s, extra = extra}


## Metres between the player and an upright box standing at `frame`.
func _gap(frame: Transform3D, half: Vector2) -> float:
	var p := frame.affine_inverse() * player.global_position
	if absf(p.y) > 2.2:
		return INF
	return Vector2(maxf(0., absf(p.x) - half.x), maxf(0., absf(p.z) - half.y)).length()


func find() -> Dictionary:
	best = {}
	var here := player.global_position
	var state := get_tree().get_first_node_in_group("game_state")
	for n: Node3D in get_tree().get_nodes_in_group("interactable"):
		var d := here.distance_to(n.global_position)
		if d > 7.:
			continue
		if n.is_in_group("vehicle"):
			d = _gap(n.global_transform, n.half)
			if d < REACH:
				_offer(&"use", n, n.interact_prompt(), n.global_position + Vector3.UP * (1.35 if n.four else 1.2), d)
		elif d <= float(n.get("interact_radius")):
			_offer(&"use", n, n.interact_prompt(), n.global_position + Vector3.UP * 2., d - 1.)      # story people first
	if state and state.has_method("talk_to"):
		for n: Node3D in get_tree().get_nodes_in_group("talkable"):
			var d := here.distance_to(n.global_position)
			if d < PEOPLE and n.is_visible_in_tree():
				_offer(&"talk", n, state.words.ui.talk % state.title_of(n), n.global_position + Vector3.UP * 1.95, d)
	var main := get_tree().current_scene
	var street = main.get("street") if main else null
	if street:
		var live: Dictionary = street.live()
		for k: Vector3i in live:
			var o: Array = live[k]
			if NAMES.has(o[0]) and here.distance_squared_to(o[1].global_position) < 49.:
				var d := _gap(o[1].global_transform, Borrowed.half_of(o[0]))
				if d < REACH:
					_offer(&"parked", o[1], _enter_text(o[0]), o[1].global_position + Vector3.UP * 1.3, d, k)
	for t: Node in get_tree().get_nodes_in_group("traffic"):
		for car in t.cars:
			if car.edge >= 0 and NAMES.has(car.id) and car.speed < 2.5 and here.distance_squared_to(car.global_position) < 49.:
				var d := _gap(car.global_transform, Vector2(car.half_width, car.half_length))
				if d < REACH:
					_offer(&"traffic", car, "Borrow %s" % NAMES[car.id], car.global_position + Vector3.UP * 1.5, d, t)
	_marker.visible = not best.is_empty()
	if _marker.visible:
		_marker.global_position = best.at
	return best


func _enter_text(id: String) -> String:
	return ("Ride %s" if id == "bike_still" else "Drive %s") % NAMES[id]


func use() -> void:
	find()
	if best.is_empty():
		return
	var it := best
	clear()
	match it.kind:
		&"use":
			it.node.interact(player)
		&"talk":
			get_tree().get_first_node_in_group("game_state").talk_to(it.node)
		&"parked":
			var frame: Transform3D = it.node.global_transform
			var id: String = get_tree().current_scene.street.take(it.extra)
			_enter(id, frame)
		&"traffic":
			var frame: Transform3D = it.node.global_transform
			var id: String = it.node.id
			it.extra.hand_over(it.node)
			_enter(id, frame)


func _enter(id: String, frame: Transform3D) -> void:
	var body: RigidBody3D = load("res://actors/vehicles/%s.tscn" % ("motorcycle" if id == "bike_still" else "jeep")).instantiate()
	if id != "bike_still":
		body.jeep = false
		body.street_id = id
	body.position = frame.origin + Vector3.UP * .08
	body.rotation.y = frame.basis.get_euler().y
	player.get_parent().add_child(body)
	body.name = "Borrowed%d" % body.get_instance_id()
	_borrowed.append(body)
	if _borrowed.size() > KEEP:
		for old in _borrowed:
			if not old.driver and old.global_position.distance_to(player.global_position) > 130.:
				_borrowed.erase(old)
				old.queue_free()
				break
	body.interact(player)
