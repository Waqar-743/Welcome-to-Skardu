extends SceneTree
## Full Jolt races, including the tail of the field after the player's results.
var failures=0

func _initialize():
	_run.call_deferred()

func check(ok,what):
	if not ok:
		failures+=1
		push_error(what)

func check_grip(d,track,weather,tag):
	var plan=d.plan
	var grip=9.81*d.car.ground_grip()*float(d.car.spec[6])*Settings.DRIVE_MU*d.car.extra_grip
	var scrub=Settings.DRIVE_SCRUB-Settings.DRIVE_WET_SCRUB*weather.wetness-Settings.DRIVE_ICE_SCRUB*weather.snow
	var cap=d.pace_cap*d.pace_cap
	check(plan.corner*cap<=grip and plan.decel*cap<=grip*scrub+Settings.DRIVE_ROLL+.0001,tag+" wet grip cap")
	if not weather.snow: return
	var profile=plan.small if d.car.id==&"compact" else plan.speed
	var peak=0.
	for i in profile.size():
		var v=profile[i]*d.pace_cap
		var u=profile[(i+1)%profile.size()]*d.pace_cap
		var braking=maxf(0.,(v*v-u*u)/(2.*plan.stride)-Settings.DRIVE_ROLL)
		var lateral=v*v*track.curvature[i*2]
		peak=maxf(peak,Vector2(lateral,braking/scrub).length()/grip)
	check(peak<=1.001,"%s %s snow grip used %.3f"%[tag,d.driver,peak])

func check_storage(r,nodes,stations,tag):
	var run=r.run
	var expected=(floori(r.elapsed*15.+.000001)+1)*run.STRIDE
	var gates=root.get_node("Track").checkpoints.size()
	var splits=r.laps*gates if r.screen=="result" else (r.lap-1)*gates+r.gate-1
	var plan=r.field.plan
	check(get_node_count()==nodes,tag+" node count changed")
	check(r.field.drivers.size()==5 and r.field.traffic.size()==6,tag+" field grew")
	check(plan.line.size()==stations and plan.speed.size()==stations and plan.small.size()==stations,tag+" plan grew")
	check(not run.invalid and run.frames.size()==expected and expected<=run.MAX_FRAMES*run.STRIDE,tag+" replay size")
	check(run.splits.size()==splits,tag+" split count")
	check(r.standings.size()==(6 if r.screen=="result" else 0),tag+" result rows")
	for c in r.field.traffic:
		check(c.damage.dents.size()==c.damage.SLOTS and c.damage.pushes.size()==c.damage.SLOTS,tag+" dent storage")
		check(c.wheels.size()==4 and c.wheel_speed.size()==4 and c.travel.size()==4,tag+" wheel storage")
	print(tag," nodes=",get_node_count()," splits=",run.splits.size()," replay bytes=",run.frames.size())

func race(mode,level,lap_count=2,race_seed=4723):
	var weather=root.get_node("Weather")
	weather.set_mode(mode)
	var r=load("res://race/race.tscn").instantiate()
	r.testing=true
	r.simulation=true
	root.add_child(r)
	r.weather=weather.MODES.find(mode)
	r.rivals=5
	r.laps=lap_count
	r.difficulty=level
	r.auto=true
	r.start()
	r.field.race_seed=race_seed
	r.retry()
	var drivers=r.field.drivers
	var cars=r.field.traffic
	var nodes=get_node_count()
	var stations=root.get_node("Track").points.size()>>1
	var seen=1
	var high=[0.,0.,0.,0.,0.,0.]
	var idle=[0,0,0,0,0,0]
	var anchors=[]
	var order=[]
	var moves=0
	var longest=0
	var peak_attackers=0
	var impacts=0
	for c in cars:
		anchors.append(c.position)
		order.append(c.s)
	var tag="%s %s"%[mode,Settings.DIFFICULTY[level].title]
	if mode!=&"clear" and level==2:
		for d in drivers: check_grip(d,root.get_node("Track"),weather,tag)
	var alpine=root.get_node("World").deosai
	for tick in (42000 if alpine else 27000)*lap_count:
		await physics_frame
		if r.screen=="count": continue
		if "--recover" in OS.get_cmdline_user_args() and impacts<2 and r.progress>[800.,3000.][impacts]:
			r.damage.strike(40.,Vector3.LEFT,Vector3.RIGHT)
			r.reset_car()
			impacts+=1
		if lap_count==5 and r.lap!=seen:
			seen=r.lap
			check_storage(r,nodes,stations,tag+" lap "+str(seen))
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
		if tick%6==0:
			var active=0
			for d in drivers:
				if d.move!=d.RACING: active+=1
			peak_attackers=maxi(peak_attackers,active)
			if active: check(r.field._safe(r),tag+" unsafe move")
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
	check(peak_attackers<=(2 if level==2 else 1),tag+" too many attackers")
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
			check(d.completed==lap_count and d.best>0.,tag+" incomplete result")
			laps.append(d.best)
			report.append("%.2f/+%d"%[d.best,d.penalty])
		else: report.append("DNF" if d.car.damage.broken else "TIMEOUT")
	check(not laps.is_empty(),tag+" no rival finishers")
	if alpine: check(laps.size()==5 and r.screen=="result" and not r.damage.broken,tag+" six finishers")
	laps.sort()
	var median=laps[laps.size()>>1] if not laps.is_empty() else INF
	print("%-14s %2d %7.2f %3d %5.2f %7.2f   %s"%[tag,r.rank,r.best_lap,moves,longest/60.,median,"  ".join(report)])
	var best=INF
	var wrecks=int(r.damage.broken)
	var stuck=0
	var attempts=0
	var returns=0
	var rival_hits=0
	for d in drivers:
		if d.total: best=minf(best,d.total)
		wrecks+=int(d.car.damage.broken)
		stuck+=int(not d.done())
		attempts+=d.moves
		returns+=int(d.penalty/Settings.RECOVER_PENALTY)
		rival_hits+=d.car.damage.car_hits
	if r.screen=="result" and not r.damage.broken:
		check(r.standings[r.rank-1].player,tag+" HUD and results differ")
	print("SEED ",JSON.stringify([mode,level,race_seed,r.rank,r.elapsed,r.elapsed-best,attempts,r.damage.car_hits,100.-r.damage.health,wrecks,r.penalty,returns,stuck,peak_attackers,rival_hits]))
	if "--recover" in OS.get_cmdline_user_args():
		check(impacts==2 and r.rank==1 and r.screen=="result","Easy comeback")
	if lap_count==5:
		check(seen==5 and not r.damage.broken and r.screen=="result",tag+" five laps required")
		check_storage(r,nodes,stations,tag+" finish")
		check(r.can_replay(),tag+" five lap replay unavailable")
		r.retry()
		check(get_node_count()==nodes and r.standings.is_empty(),tag+" restart grew")
		check(r.run.frames.is_empty() and r.run.splits.is_empty(),tag+" restart kept replay")
		for d in drivers:
			check(d.car.visible and not d.done() and not d.retired and d.completed==0,tag+" restart grid")
	paused=false
	r.free()
	# Hunters give up time on purpose to race the player. The quickest rival sets the level's pace.
	return laps[0] if not laps.is_empty() else INF

func _run():
	await process_frame
	Engine.physics_ticks_per_second=6000
	Engine.max_physics_steps_per_frame=512
	Engine.max_fps=60
	print("Weather/level   P  player chg  idle  median    rivals best lap/+penalty (seconds)")
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--seeds="): continue
		var count=int(arg.trim_prefix("--seeds="))
		for i in count:
			for level in [2,1,0]:
				Engine.time_scale=100
				await race(&"clear",level,1,4723+i)
		for mode in [&"rain",&"snow"]:
			Engine.time_scale=100
			await race(mode,2,1)
		print("Seed failures ",failures)
		quit(int(failures>0))
		return
	if "--recover" in OS.get_cmdline_user_args():
		Engine.time_scale=100
		await race(&"clear",0,1)
		quit(int(failures>0))
		return
	if "--single" in OS.get_cmdline_user_args():
		Engine.time_scale=100
		await race(&"clear",1,1)
		quit(int(failures>0))
		return
	for mode in root.get_node("Weather").MODES:
		var paces=[]
		for level in 3:
			Engine.time_scale=100
			paces.append(await race(mode,level))
		check(paces[0]>paces[1] and paces[1]>paces[2],str(mode)+" pace order "+str(paces))
		print(mode," Medium to Hard improvement %.2f%%"%[100.*(1.-paces[2]/paces[1])])
	if "long" in OS.get_cmdline_user_args():
		Engine.time_scale=100
		await race(&"clear",1,5)
	print("Rival failures ",failures)
	quit(int(failures>0))
