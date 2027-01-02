extends RefCounted
## One per body. Only the race director changes the clock.
signal changed
signal impact(kind: int, kmh: float, point: Vector3)
signal wrecked

enum { NONE, LIGHT, MEDIUM, HEAVY }
const SLOTS := 6 # also in finish.gdshader and glass.gdshader
var health := 100.
var multiplier := 1.
var power := 1.
var smoke := 0.
var scrape := 0.
var broken := false
var dents := PackedVector4Array()
var pushes := PackedVector4Array()
var count := 0
var cursor := 0
var cooldown := 0.
var rubbing := 0.
var shove := 0.
var car_hits := 0
var last_hit := NONE

func _init() -> void:
	dents.resize(SLOTS)
	pushes.resize(SLOTS)

func repair(value := 100.) -> void:
	health = clampf(value,0.,100.)
	power = 1.
	smoke = 0.
	broken = false
	count = 0
	cursor = 0
	car_hits = 0
	clear_contact()
	changed.emit()

func clear_contact() -> void:
	cooldown = 0.
	rubbing = 0.
	shove = 0.
	scrape = 0.
	last_hit = NONE

# Jolt reports world space contact points and normals even for the local body.
# The tyres, terrain and belly use custom forces and never enter this manifold.
func contacts(state: PhysicsDirectBodyState3D, previous: Vector3) -> void:
	scrape = 0.
	if broken: return
	cooldown = maxf(0.,cooldown-state.step)
	var change := state.linear_velocity-previous
	var touching := false
	var panel := false
	var strongest := 0.
	var point := Vector3.ZERO
	var normal := Vector3.ZERO
	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		if absf(n.y)>Settings.CRASH_GLANCE: continue
		var relative := state.linear_velocity-state.get_contact_collider_velocity_at_position(i)
		scrape = maxf(scrape,smoothstep(Settings.SCRAPE_SPEED,Settings.SCRAPE_FULL,relative.slide(n).length()))
		var speed := absf(change.dot(n))*3.6
		var other := state.get_contact_collider_object(i) as CollisionObject3D
		var vehicle := other is RigidBody3D and (other.collision_layer & 4)!=0
		if vehicle:
			# A swipe spreads its impulse across many small steps. Only
			# charge once until the cars have separated and cooled down.
			touching = true
			if rubbing>0.: continue
			shove += state.get_contact_impulse(i).length()*state.inverse_mass*3.6
			speed = maxf(speed,shove)
			if speed<Settings.CAR_TAP: continue
			speed = minf(Settings.CAR_TAP_LIMIT,Settings.CRASH_LIGHT+speed*Settings.CAR_CONTACT_DAMAGE)
		elif other and other.collision_layer & 4: speed *= Settings.CAR_CONTACT_DAMAGE
		if speed<=strongest: continue
		panel = vehicle
		strongest = speed
		point = state.get_contact_local_position(i)
		normal = n
	if not touching:
		shove = 0.
		rubbing = maxf(0.,rubbing-state.step)
	if strongest<Settings.CRASH_LIGHT: return
	var inv := state.transform.affine_inverse()
	var before := health
	strike(strongest,inv*point,inv.basis*normal)
	if panel and health<before:
		rubbing = Settings.CAR_TAP_WAIT
		car_hits+=1

func strike(kmh: float, point: Vector3, inward: Vector3) -> void:
	if broken or kmh<Settings.CRASH_LIGHT: return
	var kind := HEAVY if kmh>=Settings.CRASH_HEAVY else (MEDIUM if kmh>=Settings.CRASH_MEDIUM else LIGHT)
	if cooldown>0. and kind<=last_hit: return
	last_hit = kind
	cooldown = Settings.CRASH_REPEAT
	var loss := Settings.CRASH_MINOR_LOSS
	var severity := inverse_lerp(Settings.CRASH_LIGHT,Settings.CRASH_MEDIUM,kmh)
	if kind>=MEDIUM:
		loss = Settings.CRASH_MAJOR_LOSS
		severity = clampf(inverse_lerp(Settings.CRASH_MEDIUM,Settings.CRASH_HEAVY,kmh),0.,1.)
		power = maxf(Settings.CRASH_MIN_POWER,power-Settings.CRASH_POWER_LOSS*multiplier)
		smoke = minf(1.,smoke+lerpf(.5,1.,severity))
		# A box contact is often at a top corner, above the actual bumper.
		var p := point+Vector3.UP*Settings.SPRING_HEIGHT
		p.y = clampf(p.y,.57,.96)
		var push := inward*Settings.DENT_DEPTH*lerpf(Settings.DENT_MEDIUM,1.,severity)
		dents[cursor] = Vector4(p.x,p.y,p.z,Settings.DENT_RADIUS)
		pushes[cursor] = Vector4(push.x,push.y,push.z,Settings.DENT_DARK)
		count = mini(count+1,SLOTS)
		cursor = (cursor+1)%SLOTS
	if kind==HEAVY:
		loss = Settings.CRASH_HEAVY_LOSS
		severity = clampf(inverse_lerp(Settings.CRASH_HEAVY,Settings.CRASH_TOTAL,kmh),0.,1.)
	health = maxf(0.,health-lerpf(loss.x,loss.y,severity)*multiplier)
	broken = kmh>=Settings.CRASH_TOTAL or health<=0.
	if broken: health = 0.
	changed.emit()
	impact.emit(kind,kmh,point)
	if broken: wrecked.emit()
