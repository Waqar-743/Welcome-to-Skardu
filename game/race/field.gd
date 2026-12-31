extends RefCounted
const Rival=preload("rival.gd")
const CAR=preload("res://vehicles/rally_car.tscn")
var drivers: Array[Rival]=[]
var traffic: Array[RallyCar]=[]
var plan: Rival.Plan
var helper: Rival
var clock := 0.
var player_slot := 0

func grid(slot: int) -> Vector2:
	if not plan: return Vector2.ZERO
	var back := Settings.GRID_BACK+floorf(slot*.5)*Settings.GRID_PITCH
	if slot&1: back+=Settings.GRID_STAGGER
	return Vector2(-back,Settings.GRID_SIDE if slot&1 else -Settings.GRID_SIDE)

func prepare(r) -> void:
	if not r.rivals or not r.car is RallyCar: return
	player_slot=clampi(Settings.GRID_SLOT-1,0,r.rivals)
	traffic.append(r.car)
	plan=Rival.Plan.new()
	plan.build(r.car)
	World.rock_tiles()
	helper=Rival.new()
	helper.car=r.car
	helper.assist=true
	helper.plan=plan
	helper.slot=5

func add_driver(r) -> void:
	var d := Rival.new()
	var i := drivers.size()
	d.slot=i
	d.plan=plan
	d.driver=Rival.NAMES[i]
	d.spec_index=(r.index+i+1)%4
	var spec: Dictionary=r.vehicles[d.spec_index]
	d.car=CAR.instantiate()
	var c := d.car
	c.setup(spec.id)
	c.model.crew_row=i+1 # livery.py uses the result sheet's Rival.NAMES order
	c.paint_index=(d.spec_index+(1 if i<4 else 2))%4
	c.alternate_number=i<4
	d.number=int(spec.name.get_slice(" ",1))
	if c.alternate_number:
		var partner: String=r.vehicles[d.spec_index^1].name
		d.number=d.number-d.number%10+int(partner.get_slice(" ",1))%10
	c.effects_level=1
	c.racing=true
	c.freeze=true
	c.command=Vector3.ZERO
	c.process_mode=Node.PROCESS_MODE_PAUSABLE
	c.remove_from_group("vehicle")
	r.add_child(c)
	traffic.append(c)
	drivers.append(d)
	_grid_driver(d,r.difficulty)

func _grid_driver(d: Rival,level: int) -> void:
	var spot := grid(d.slot+int(d.slot>=player_slot))
	var c := d.car
	c.process_mode=Node.PROCESS_MODE_PAUSABLE
	c.show()
	c.freeze=true
	c.controls_enabled=false
	c.damage.repair()
	c.place(Track.pose_at(spot.x,spot.y),spot.x)
	c.road_side=spot.y
	c.model.set_detail(0)
	c.model.set_grime(0.)
	d.reset(spot.x,spot.y,level)

func reset(r) -> void:
	clock=0.
	if not plan: return
	for d in drivers: _grid_driver(d,r.difficulty)
	var spot := grid(player_slot)
	helper.reset(spot.x,spot.y,r.difficulty)

func release() -> void:
	for d in drivers:
		d.car.freeze=false
		d.car.controls_enabled=true

func suspend(hidden: bool) -> void:
	for d in drivers:
		var inactive := hidden or d.retired
		d.car.visible=not inactive
		d.car.freeze=inactive or d.done()
		d.car.process_mode=Node.PROCESS_MODE_DISABLED if inactive else Node.PROCESS_MODE_PAUSABLE

func clear() -> void:
	for d in drivers: d.car.free()
	drivers.clear()
	traffic.clear()

func free_station(s: float,body: Node3D,eye := Vector3.INF) -> float:
	if traffic.is_empty(): return s
	# Walk back, never award distance. Even six stopped cars cannot occupy all slots.
	for i in 24:
		var p := Track.pos_at(s)
		var available := eye==Vector3.INF or (p-eye).slide(Vector3.UP).length()>=Settings.RIVAL_HIDDEN
		for c in traffic:
			if c!=body and c.visible and (p-c.global_position).slide(Vector3.UP).length()<Settings.RIVAL_CLEAR:
				available=false
				break
		if available: return s
		s-=Settings.RIVAL_CLEAR
	return -INF

func _recover(d: Rival,line: float,eye: Vector3) -> void:
	var at := free_station(minf(d.progress,line-Settings.RECOVER_GAP),d.car,eye)
	if not is_finite(at): return
	d.car.place(Track.pose_at(at),at)
	d.previous=d.car.global_position
	d.anchor=at
	d.progress=at
	d.stalled=0.
	d.trouble=0.
	d.penalty+=Settings.RECOVER_PENALTY
	d.passing=null
	d.lane=0.
	d.desired=0.
	d.limit=INF
	d.target=d.top
	d.error=-1
	d.duration=0.

func _advance(r,d: Rival,dt: float,eye: Vector3) -> void:
	var c := d.car
	var pos := c.global_position
	d.progress+=wrapf(c.s-d.progress,-Track.length*.5,Track.length*.5)
	var finish := d.gate==Track.checkpoints.size()
	var line := Track.length if finish else Track.checkpoints[d.gate]
	if absf(d.progress-line)<Settings.RECOVER_GAP:
		var hit: Vector2=r.crossing(d.previous,pos,line)
		if hit.y<=Settings.CHECKPOINT_WIDTH:
			if finish:
				var t := clock+dt*hit.x+d.penalty
				var lap := t-d.lap_start
				if d.best==0. or lap<d.best: d.best=lap
				d.lap_start=t
				d.completed+=1
				d.gate=1
				d.progress-=Track.length
				d.anchor-=Track.length
				if d.completed==r.laps:
					d.total=t
					c.controls_enabled=false
					return
			else: d.gate+=1
	d.previous=pos
	if d.progress-d.anchor>=Settings.RECOVER_MOVE:
		d.anchor=d.progress
		d.stalled=0.
	else: d.stalled+=dt
	d.trouble=d.trouble+dt if c.wading or c.global_basis.y.y<Settings.RECOVER_UP else 0.
	if maxf(d.stalled,d.trouble)>=Settings.RECOVER_WAIT or d.progress>line+Settings.RECOVER_GAP:
		_recover(d,line,eye)

func step(r,dt: float) -> void:
	var eye: Vector3=r.car.global_position if r.simulation else r.camera.global_position
	var distance: float=r.race_distance()
	if helper and r.car.autopilot and r.car.controls_enabled:
		helper.drive(dt,traffic,distance,eye)
	for d in drivers:
		var c := d.car
		if d.retired: continue
		if d.done():
			c.controls_enabled=false
			d.phase=(d.phase+1)%Rival.INTERVAL
			if d.phase==0:
				# A leader must not leave a parked obstacle on the next lap.
				if d.total>0. and c.global_position.distance_to(eye)>Settings.RIVAL_HIDDEN and c.hold:
					d.retired=true
					c.hide()
					c.process_mode=Node.PROCESS_MODE_DISABLED
				else: d.update_detail(eye)
			if c.hold and not c.freeze: c.freeze=true
			continue
		_advance(r,d,dt,eye)
		if not d.done():
			d.drive(dt,traffic,distance,eye)
	clock+=dt

func ahead(laps_done: int,gate: int,s: float) -> int:
	var count := 0
	for d in drivers:
		if d.total>0.: count+=1
		elif d.car.damage.broken: continue
		elif d.completed!=laps_done: count+=int(d.completed>laps_done)
		elif d.gate!=gate: count+=int(d.gate>gate)
		elif d.progress>s: count+=1
	return count

func results(r) -> Array:
	var rows := [{driver="WAQAR AHMED",model=r.vehicles[r.index].name,best=r.best_lap,total=r.elapsed,penalty=r.penalty,estimate=false,player=true}]
	var length: float=Track.length*r.laps
	for d in drivers:
		var est := not d.done()
		var t := d.total
		if est:
			var travelled := clampf(d.distance(),0.,length)
			var pace := clampf(travelled/maxf(.01,clock),1.,d.top)
			t=clock+(length-travelled)/pace+d.penalty
		var model: String=r.vehicles[d.spec_index].name.get_slice(" ",0)
		rows.append({driver=d.driver,model=model+" "+str(d.number),best=d.best,total=t if t else INF,penalty=d.penalty,estimate=est,player=false})
	rows.sort_custom(func(a,b): return a.total<b.total)
	return rows
