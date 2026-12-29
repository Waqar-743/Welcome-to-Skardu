extends SceneTree
## Headless check of the river and the solid rocks: run with -s tools/cars/probe.gd
func _initialize(): run.call_deferred()
func run():
	await process_frame
	var W=root.get_node("World")
	var T=root.get_node("Track")
	var view=load("res://world/world_view.gd").new()
	root.add_child(view)
	var c=load("res://vehicles/rally_car.tscn").instantiate()
	c.setup(&"jeep")
	root.add_child(c)
	c.place(T.pose_at(560,-50).rotated_local(Vector3.UP,PI*.5))
	c.linear_velocity=-c.basis.z*20
	W.set_focus(c)
	print("levels ",W.water_level.size()," here ",W.water_y(c.position.x,c.position.z)," ground ",W.height_at(c.position.x,c.position.z))
	for i in 600:
		await physics_frame
		if i%20==0: print("river ",c.basis.y.y," ",W.is_water(c.position.x,c.position.z),W.height_at(c.position.x,c.position.z),c.position," ",c.wading," ",c.travel," water ",W.water_y(c.position.x,c.position.z))
	var n=0
	var stones=[]
	for b in root.find_children("*","StaticBody3D",true,false):
		if b.collision_layer!=2: continue
		for i in PhysicsServer3D.body_get_shape_count(b.get_rid()):
			var id=PhysicsServer3D.body_get_shape(b.get_rid(),i)
			if PhysicsServer3D.shape_get_type(id)!=PhysicsServer3D.SHAPE_SPHERE: continue
			var q=PhysicsServer3D.body_get_shape_transform(b.get_rid(),i).origin
			var o=T.locate(q)
			stones.append([o.distance,PhysicsServer3D.shape_get_data(id),q,o])
	stones.sort_custom(func(a,b): return a[0]<b[0])
	print(stones.size()," rocks ",stones.map(func(a): return a[1]).max() if stones else "")
	for a in stones.slice(0,60,12):
		var side=signf(a[3].lateral)
		c.place(T.pose_at(a[3].s,a[3].lateral-side*7).rotated_local(Vector3.UP,-side*PI*.5))
		W.set_focus(c)
		c.controls_enabled=false
		c.linear_velocity=-c.basis.z*12
		var hits=[]
		var f=func(x): hits.append(snappedf(x,.1))
		c.hit.connect(f)
		for i in 90: await physics_frame
		c.hit.disconnect(f)
		print("rock ",a[1]," above ground ",a[2].y+a[1]-W.height_at(a[2].x,a[2].z)," lat ",a[3].lateral," ends ",T.locate(c.position).lateral," hits ",hits)
	quit()
