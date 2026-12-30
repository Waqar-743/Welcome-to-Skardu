extends SceneTree
## Full Jolt races, including the tail of the field after the player's results.
var failures=0

func _initialize():
	_run.call_deferred()

func check(ok,what):
	if not ok:
		failures+=1
		push_error(what)

func race(mode,level):
	var weather=root.get_node("Weather")
	weather.set_mode(mode)
	var r=load("res://race/race.tscn").instantiate()
	r.testing=true
	r.simulation=true
	root.add_child(r)
	r.weather=weather.MODES.find(mode)
	r.rivals=5
	r.laps=2
	r.difficulty=level
	r.auto=true
	r.start()
	r.retry()
	var drivers=r.field.drivers
	var cars=r.field.traffic
	var high=[0.,0.,0.,0.,0.,0.]
	var idle=[0,0,0,0,0,0]
	var anchors=[]
	var order=[]
	var moves=0
	var longest=0
	for c in cars:
		anchors.append(c.position)
		order.append(c.s)
	var tag="%s %s"%[mode,Settings.DIFFICULTY[level].title]
	for tick in 54000:
		await physics_frame
		if r.screen=="count": continue
		var all_done=true
		for i in cars.size():
			var c=cars[i]
			var finished=(r.screen=="result" or r.damage.broken) if i==0 else drivers[i-1].done()
			high[i]=maxf(high[i],c.speed_kmh())
			if finished: continue
			all_done=false
			if c.position.distance_to(anchors[i])>Settings.RECOVER_MOVE:
				anchors[i]=c.position
				idle[i]=0
			else:
				idle[i]+=1
				longest=maxi(longest,idle[i])
		if all_done: break
		if tick%30==0:
			var now=[r.race_distance()]
			for d in drivers: now.append(d.distance())
			for i in cars.size():
				if i>0 and drivers[i-1].done(): continue
				for j in i:
					if j==0 and (r.screen=="result" or r.damage.broken): continue
					if j>0 and drivers[j-1].done(): continue
					if (now[i]>now[j])!=(order[i]>order[j]): moves+=1
			order=now
		if r.screen=="wreck": break
	check(longest<=720,tag+" stopped over 12 seconds")
	check(r.screen=="result" or r.damage.broken,tag+" player timeout")
	if level==1: check(moves>=3,tag+" fewer than three changes")
	for i in cars.size():
		check(high[i]<=float(cars[i].spec[8])*1.05,"%s car %d speed %.2f"%[tag,i,high[i]])
	var laps=[]
	var report=[]
	for d in drivers:
		check(d.done(),"%s %s timeout lap %d gate %d s %.1f"%[tag,d.driver,d.completed,d.gate,d.progress])
		if d.total:
			check(d.completed==2 and d.best>0.,tag+" incomplete result")
			laps.append(d.best)
			report.append("%.2f/+%d"%[d.best,d.penalty])
		else: report.append("DNF" if d.car.damage.broken else "TIMEOUT")
	check(not laps.is_empty(),tag+" no rival finishers")
	laps.sort()
	var median=laps[laps.size()>>1] if not laps.is_empty() else INF
	print("%-14s %2d %7.2f %3d %5.2f %7.2f   %s"%[tag,r.rank,r.best_lap,moves,longest/60.,median,"  ".join(report)])
	paused=false
	r.free()
	return median

func _run():
	await process_frame
	Engine.physics_ticks_per_second=6000
	Engine.max_physics_steps_per_frame=512
	Engine.max_fps=60
	print("Weather/level   P  player chg  idle  median    rivals best lap/+penalty (seconds)")
	for mode in root.get_node("Weather").MODES:
		var medians=[]
		for level in 3:
			Engine.time_scale=100
			medians.append(await race(mode,level))
		check(medians[0]>medians[1] and medians[1]>medians[2],str(mode)+" pace order "+str(medians))
	print("Rival failures ",failures)
	quit(int(failures>0))
