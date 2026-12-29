extends SceneTree
func _initialize():
	check.call_deferred()

func check():
	await process_frame
	var world=root.get_node("World")
	var track=root.get_node("Track")
	var event=load("res://event/event.tscn").instantiate()
	event.rng.seed=748
	event.batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in event.GROUPS.size(): event.cluster(i)
	event.gate()
	event.tent(track.pose_at(22,-24),0)
	print("Base triangles ",event.tris)
	var low=100.
	var gap=0.
	var bad=0
	var rows=event.rows.duplicate()
	for t in event.officials: rows.append([t])
	for row in rows:
		var p=row[0].origin
		var hit=track.locate(p)
		low=minf(low,hit.distance-track.half_width)
		gap=maxf(gap,absf(p.y-world.height_at(p.x,p.z)))
		var k=track.curvature_at(hit.s)
		if (absf(k)>.002 and hit.lateral*k<0) or hit.distance<13:
			print("Unsafe ",hit," ",k)
			bad+=1
	print("Count ",event.rows.size()+event.officials.size()+4," edge min ",low," height max ",gap," unsafe ",bad)
	event.free()
	quit(int(bad>0))
