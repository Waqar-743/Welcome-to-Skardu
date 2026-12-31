"""60 Hz planar rally rig. Run without arguments for paired input sweeps.

--legacy runs the launch, braking, spins, top speed and drop rigs instead.
Fixed-speed steering tests rescale velocity without changing travel direction.
Loads use quasi-static transfer. No Jolt, terrain, suspension lag or collisions.
"""
import ast
import math
import sys
from pathlib import Path
import numpy as np

for line in (Path(__file__).resolve().parents[2] / "game/settings.gd").read_text(encoding="utf-8").splitlines():
    if line.startswith(("const DRIVE_", "const DRIFT_", "const SPRING_")):
        key, value = line[6:].split(" := ", 1)
        if key in globals():
            raise ValueError(f"Duplicate tuning constant {key}")
        globals()[key] = ast.literal_eval(value.split("#")[0].strip())

dt = 1 / 60


def sat(x):
    return min(1, max(0, x))


def smooth(a, b, x):
    t = sat((x-a)/(b-a))
    return t*t*(3-2*t)


def move(a, b, rate):
    return a + max(-dt*rate, min(dt*rate, b-a))


def clip(x, bound=1.):
    return max(-bound, min(bound, x))


def run(i, test, wet=0, sand=0, start=0, fps=60, new=True):
    mass = DRIVE_MASS[i]
    hp = DRIVE_POWER[i]
    axle = [1.18, 1.43, 1.54, 1.08][i]
    width = [.78, .82, .81, .69][i]
    inertia = [2, 2.39, 2.58, 1.77][i]*SPRING_YAW
    mu = [1, .86*(1-DRIVE_RAIN), .58*(1-DRIVE_SNOW)][wet]*DRIVE_GRIP[i]*DRIVE_MU*(1-DRIVE_SAND_LOSS*sand)
    scrub = DRIVE_SCRUB-[0, DRIVE_WET_SCRUB, DRIVE_ICE_SCRUB][wet]
    v = start
    tread = [v]*4
    side = turn = yaw = steer = gas = brake = lock = loose = donut = assist = peak = held = 0.
    gear = min(5, 1+int(v/8))
    rpm = DRIVE_IDLE
    clutch = timer = dist = 0.
    stopping = False
    held_spin = 0
    ax = ay = assist_spin = 0.
    frame = -1
    trace = []
    direction = entry = release = commit = lift = 0.
    saved = tail = 0.
    spin_ready = True
    reversing = False
    key = acc = stop = hand = 0
    sweep = test in ('corner', 'lane', 'brake', 'hand', 'lift', 'power', 'trim', 'tap')
    off = None
    for tick in range(3240):
        # Deliver edges at the first input sample after the event. The initial
        # press falls just after a frame. Hold samples across physics ticks.
        if sweep and tick*fps//60 != frame:
            frame = tick*fps//60
            t = frame/fps-.001
            key = acc = stop = hand = 0
            if t >= 0:
                if test == 'corner':
                    if off is None and turn >= math.pi/4:
                        off = tick
                    key = int(off is None)
                elif test == 'lane':
                    reversing |= turn >= math.pi/4
                    if reversing and turn <= 0 and off is None:
                        off = tick
                    key = 0 if off is not None else (-1 if reversing else 1)
                elif test == 'tap':
                    key = int(t < .05)
                    off = off if key or off is not None else tick
                else:
                    if t >= 2.5 and off is None:
                        off = tick
                    key = int(off is None)
                    stop = int(test == 'brake' and t < .14)
                    hand = int(test in ('hand','trim') and t < .14)
                    acc = int(not (stop or hand))
                    if test == 'lift':
                        key = -1 if t < .44 else key
                        acc = int(t < .40 or t >= .60)
                    if test == 'trim' and 2 <= t < 2.5:
                        key = -1
        elif not sweep:
            key = acc = stop = hand = 0
        if test == 'flick':
            key = (tick < 43) - (62 <= tick < 83)
            acc, hand = tick >= 43, tick < 43
        elif test == 'slide':
            key = stop = tick < 54
        elif test == 'spin':
            key = acc = 1
        elif test == 'stop' and v >= 60/3.6:
            if not stopping:
                launch = tick*dt
                stopping = True
        if test in ('top', 'stop'):
            acc, stop = not stopping, stopping
        speed = math.hypot(v, side)
        beta = math.atan2(-side, max(v, DRIVE_SIDE_REF))
        rate = DRIVE_RATE+(DRIVE_FAST_RATE-DRIVE_RATE)*smooth(0, DRIVE_FAST, abs(v)) if key else DRIVE_CENTER
        if new:
            rate = DRIVE_BITE+(DRIVE_BUILD-DRIVE_BITE)*abs(steer)
            if key*steer < 0:
                rate = DRIVE_CHANGE
            elif abs(key) < abs(steer):
                rate = DRIVE_RETURN
        if new and gas > DRIFT_FULL_KEY and not acc:
            lift = DRIFT_FLICK
            saved = steer
        steer = move(steer, key, rate)
        lift = max(0, lift-dt)
        gas = move(gas, acc, DRIVE_GAS)
        brake = move(brake, stop, DRIVE_BRAKE_RATE)
        target = brake*smooth(DRIFT_TRIGGER, 1, abs(steer))*smooth(DRIFT_START, DRIFT_FULL, v+loose*DRIFT_KEEP)
        loose = move(loose, target, DRIFT_ATTACK if target > loose else DRIFT_RELEASE)
        lock = move(lock, hand, DRIFT_ATTACK if hand else DRIFT_RELEASE)
        target = smooth(DRIFT_DONUT_KEY, 1, min(abs(steer), gas))*(1-smooth(DRIFT_DONUT_LOW, DRIFT_DONUT_HIGH, speed))*(1-brake)
        if min(abs(key), acc) < DRIFT_DONUT_KEY:
            spin_ready = True
        elif speed >= DRIFT_DONUT_HIGH or release:
            spin_ready = False
        if hand or (new and not spin_ready):
            target = 0.
        donut = move(donut, target, DRIFT_DONUT_IN if target > donut else DRIFT_DONUT_OUT)
        assist = max(loose, lock, move(assist, 0, DRIFT_FADE))
        limit = DRIVE_LOCK/(1+DRIVE_FADE*abs(v))
        angle = max(-limit, min(limit, steer*limit-beta*DRIFT_COUNTER*assist))
        guide = slide = desired = 0.
        if new:
            full = abs(key) >= DRIFT_FULL_KEY and acc >= DRIFT_FULL_KEY
            commit = commit+dt if full and not direction and (wet or sand >= DRIFT_DIRT) else 0.
            entry = max(0, entry-dt)
            flick = lift > 0 and saved*key < -DRIFT_TRIGGER
            if v > DRIFT_START and abs(key) > DRIFT_TRIGGER and (hand or stop or flick or commit >= DRIFT_COMMIT):
                direction = math.copysign(1, key)
                entry = DRIFT_TAP
                lift = 0.
            if not direction and acc and key and release > DRIFT_EXIT-DRIFT_SWAP and tail:
                direction = math.copysign(1, tail)
            if direction and key and (entry or acc or stop or hand) and speed > DRIFT_START-DRIFT_KEEP:
                release = DRIFT_EXIT
                trim = DRIFT_TRIM if direction*key < 0 else abs(key)
                desired = direction*trim*(DRIFT_BASE+DRIFT_POWER*gas+DRIFT_SAND*sand)
                if hand or stop:
                    desired = direction*trim*(DRIFT_HAND+DRIFT_SAND*sand)
            else:
                if direction:
                    tail = beta
                direction = 0.
                release = max(0, release-dt)
                desired = tail*smooth(DRIFT_EXIT-DRIFT_UNWIND, DRIFT_EXIT, release)
            slide = smooth(0, DRIFT_EXIT*.25, release)*(1-donut)
            guide = smooth(DRIVE_WALK, DRIVE_GUIDE, v)*(1-donut)
            flow = math.atan2(side+yaw*axle, max(v, DRIVE_SIDE_REF))
            peak_slip = mu*(DRIVE_KNEE+(1-DRIVE_KNEE)*DRIVE_SLIP_PEAK)/DRIVE_FRONT
            angle = clip(steer*DRIVE_LOCK*(1-guide)+guide*(flow+steer*peak_slip), DRIVE_LOCK)
        timer = max(0, timer-dt)
        coupled = v*DRIVE_RATIOS[gear]*DRIVE_RPM
        change = int(gear < 5 and coupled > DRIVE_UP)-int(gear > 1 and coupled < DRIVE_DOWN)
        if not timer and change and not stopping:
            gear += change
            timer, clutch = DRIVE_SHIFT, 0
        ratio = DRIVE_RATIOS[gear]
        clutch = move(clutch, timer < DRIVE_ENGAGE, DRIVE_CLUTCH)
        coupled = abs(v*ratio)*DRIVE_RPM
        loaded = max(DRIVE_IDLE+gas*DRIVE_LAUNCH_RPM, coupled)
        rev = loaded*(1-DRIVE_DIP*timer/DRIVE_SHIFT) if timer else (DRIVE_IDLE+gas*DRIVE_FREE)*(1-clutch)+loaded*clutch
        if not timer:
            rev += assist_spin*gas*DRIVE_FLARE
        rpm += (max(DRIVE_IDLE,min(DRIVE_REDLINE, rev))-rpm)*dt*DRIVE_RESPONSE
        torque = hp/mass*DRIVE_TORQUE*(1-DRIVE_TAPER*((rpm-DRIVE_PEAK)/DRIVE_BAND)**2)
        power = torque*ratio*DRIVE_FINAL*clutch*gas*(DRIVE_LAUNCH+(1-DRIVE_LAUNCH)*smooth(DRIVE_LOW, DRIVE_HIGH, abs(v)))
        power *= 1-smooth(DRIVE_REDLINE-DRIVE_LIMIT_BAND, DRIVE_REDLINE, coupled)
        if v:
            power -= math.copysign(clutch*(1-gas)*ratio*DRIVE_OVERRUN, v)
        rated = DRIVE_TOP[i]/3.6
        coefficient = DRIVE_DRAG+DRIVE_EXTRA_DRAG*smooth(DRIVE_DRAG_START, 1, speed/rated)
        drag = hp/mass*coefficient/rated**3*speed+(DRIVE_ROLL+sand*DRIVE_SAND_ROLL)/max(DRIVE_ROLL_REF, speed)
        fx, fy = -drag*v, -drag*side
        moment = -yaw*(DRIFT_YAW+(DRIFT_HAND_YAW-DRIFT_YAW)*lock)
        if not new:
            target = (loose*(DRIFT_ANGLE+sand*DRIFT_LOOSE)*(1-lock)+DRIFT_HAND*lock)*steer
            target += beta*gas*DRIFT_POWER_HOLD*(1-abs(steer))
            rate = clip((target-beta)*DRIFT_CATCH, DRIFT_RATE)
            moment += assist*((rate-yaw)*inertia*DRIFT_RESPONSE-moment)
        moment += donut*((steer*DRIFT_DONUT_RATE-yaw)*inertia*DRIFT_RESPONSE-moment)
        pull = DRIFT_DONUT_PULL/math.sqrt(1+(DRIFT_DONUT_PULL*math.hypot(v, side+yaw*axle)/DRIFT_DONUT_CAP)**2)
        fx -= donut*v*pull
        fy -= donut*(side+yaw*axle)*pull
        base_x, base_y = fx, fy
        height = SPRING_HEIGHT+SPRING_COM+(SPRING_TRANSFER+slide*SPRING_SLIDE if new else 0.)
        front = back = work = 0.
        assist_spin = donut
        for j in range(4):
            rear = j >= 2
            x, y = (-axle if rear else axle), (-width if j%2==0 else width)
            load = max(0, 9.81/4-(ax/x+ay/y)*height/4)
            c, s = (1, 0) if rear else (math.cos(angle), math.sin(angle))
            along = (v-y*yaw)*c+(side+x*yaw)*s
            slip = math.atan2((side+x*yaw)*c-(v-y*yaw)*s, max(abs(along), DRIVE_SIDE_REF))
            if rear:
                back = max(back, abs(slip))
            else:
                front = max(front, abs(slip))
            locked = lock if rear else 0
            braking = max(brake, lock) if rear else brake*(1+loose*(DRIFT_FRONT-1))
            demand = power*.25*(1+donut if rear else 1-donut)-braking*DRIVE_BRAKE*max(-1, min(1, along/DRIVE_ABS))
            ref = max(abs(along), DRIVE_REF)
            k = DRIVE_LONG*load/ref
            wheel = (DRIVE_INERTIA*tread[j]+dt*(demand+k*along))/(DRIVE_INERTIA+dt*k)
            if rear:
                wheel += donut*(along+DRIFT_DONUT_TREAD-wheel)
            tread[j] = wheel*(1-locked)
            u = (tread[j]-along)/ref*DRIVE_LONG
            assist_spin = max(assist_spin, smooth(DRIFT_SPIN_START, DRIFT_SPIN_FULL, u/DRIVE_LONG))
            w = -slip*((DRIVE_REAR+locked*(DRIFT_LOCK_STIFF-DRIVE_REAR)) if rear else DRIVE_FRONT)
            budget = 1+(scrub-1)*braking
            budget += (DRIFT_LOCKED-budget)*locked
            budget *= 1+(scrub-1)*smooth(DRIFT_SCRUB_START, DRIFT_SCRUB_FULL, abs(slip))*(1-braking)
            if rear:
                budget *= (1+(DRIFT_REAR-1)*loose)*(1+(DRIFT_DONUT_GRIP-1)*donut)
            cap = mu*budget*(1+DRIVE_LOAD*(1-min(1.5, load*4/9.81)))
            use = math.hypot(u, w)
            knee = DRIVE_KNEE*cap
            if use>knee:
                load *= (knee+(cap-knee)*(1-math.exp((knee-use)/(cap-knee))))/use
            a, b = load*(u*c-w*s), load*(u*s+w*c)
            fx, fy = fx+a, fy+b
            moment += x*b-y*a
            work -= load*w*((side+x*yaw)*c-(v-y*yaw)*s)
        ax, ay = fx-base_x, fy-base_y
        if guide:
            rate = steer*mu*9.81*DRIVE_TURN/speed
            rate -= (beta-steer*mu/DRIVE_REAR+yaw*axle/speed)*DRIVE_ALIGN
            assist_yaw = (rate-yaw)*DRIVE_YAW
            rate = (v*ay-side*ax)/speed**2+clip((desired-beta)*DRIFT_FOLLOW, DRIFT_RATE)
            assist_yaw += slide*((rate-yaw)*DRIFT_CONTROL-assist_yaw)
            moment += guide*(1-DRIVE_NATURAL*(1-slide))*(assist_yaw*inertia-moment)
            carry = slide*gas*DRIFT_CARRY*work/speed**2
            fx += v*carry
            fy += side*carry
        yaw += dt*(moment/inertia-SPRING_DRAG*yaw)
        turn += dt*yaw
        v, side = v+dt*fx, side+dt*fy
        c, s = math.cos(dt*yaw), math.sin(dt*yaw)
        v, side = v*c+side*s, side*c-v*s
        if sweep:
            if test in ('corner','lane','tap'):
                scale = start/math.hypot(v, side)
                v, side = v*scale, side*scale
            trace.append((yaw, turn, front, back, beta, speed))
            if off is not None and tick >= off+120:
                return np.array(trace), off
            continue
        deg = abs(math.degrees(beta))
        peak = max(peak, deg)
        held += 15 <= deg <= 25 and gas>.5
        if stopping:
            dist += v*dt
            if v < DRIVE_STOP:
                return round(launch, 2), round(dist, 2)
        if test == 'spin':
            if turn >= 2*math.pi and not held_spin:
                held_spin = tick
            if turn >= 4*math.pi:
                return round(held_spin*dt, 2), round((tick-held_spin)*dt, 2)
        if test == 'flick' and tick == 179:
            return round(peak, 1), held, round(deg, 1)
        if test == 'slide' and tick == 114:
            return round(peak, 1), round(deg, 1)
    return v*3.6


def drop(i, new=True):
    z, vz, low, bounce = 2., 0., 0., 0.
    for _ in range(150):
        t = min(SPRING_BUMP, -z)
        damping = SPRING_DAMP[i]+SPRING_LAND*smooth(SPRING_SOFT, SPRING_HARD, -vz)
        if new:
            damping -= SPRING_BLOWOFF*smooth(SPRING_SOFT, SPRING_HARD, -vz)
            if vz > 0:
                damping += SPRING_REBOUND
        press = 9.81/4+t*SPRING_RATE[i]-vz*damping+max(0, t-SPRING_STOP)**2*SPRING_PROGRESSIVE
        load = max(0, min(SPRING_LIMIT, press))*smooth(-SPRING_DROOP, -9.81/4/SPRING_RATE[i], t)
        vz += dt*(4*load-9.81)
        z += dt*vz
        low = min(low, z)
        if low < 0:
            bounce = max(bounce, z)
    return round(low, 3), round(bounce, 3)


def legacy():
    for i in range(4):
        print(i, '0-60 s / stop m', [run(i, 'stop', wet) for wet in range(3)])
        print('slide peak/end', run(i, 'slide', start=80/3.6), 'flick peak/held/end', run(i, 'flick', start=17))
        times = [run(i, 'spin', w, s, v) for w in range(3) for s in range(2) for v in [0, 30/3.6]]
        print('spin range s, first and second', [(min(t), max(t)) for t in zip(*times)])
        road, sand = [run(i, 'top', sand=s) for s in range(2)]
        print('road/sand km/h %.2f %.2f ratio %.3f' % (road, sand, sand/road), 'drop low/rebound m', drop(i, False), drop(i))


def settle(yaw, beta, off):
    bad = np.flatnonzero((np.abs(yaw[off:]) > .06) | (np.abs(beta[off:]) > math.radians(3)))
    return (bad[-1]+1)*dt if bad.size else 0.


def measure(i, wet, sand, fps, new):
    values = []
    for v in (8, 15, 22, 30):
        a, off = run(i, 'corner', wet, sand, v, fps, new)
        yaw, turn, front, rear, beta, speed = a.T
        steady = np.mean(yaw[off-15:off])
        t90 = np.argmax(yaw[:off] >= steady*.9)*dt
        lane, end = run(i, 'lane', wet, sand, v, fps, new)
        error = max(lane[:,1].max()-math.pi/4, -lane[end:,1].min())
        values.extend([t90, v/steady, *np.degrees([front.max(), rear.max(), error]),
                       settle(yaw, beta, off)])
    for test in ('brake', 'hand', 'lift', 'power'):
        a, off = run(i, test, wet, sand, 17, fps, new)
        yaw, turn, front, rear, beta, speed = a.T
        entry = np.flatnonzero(beta[:off] >= math.radians(15))
        values.extend([entry[0]*dt-(.44 if test == 'lift' else 0.) if entry.size else np.nan,
                       np.degrees(beta[off-30:off].mean()), settle(yaw, beta, off), speed[off]])
    return np.array(values)


def sweep():
    print('corner @8/15/22/30 m/s: t90(s) radius(m) peak F/R(deg) overshoot(deg) settle(s)')
    print('drift @17 m/s brake/hand/lift/power: to15(s) held(deg) settle(s) exit(m/s); - = no entry')
    rows = []
    for i, name in enumerate(('jeep','wagon','pickup','compact')):
        for w, weather in enumerate(('dry','rain','snow')):
            for s, surface in enumerate(('road','sand')):
                for fps in (25,60):
                    for new in (False,True):
                        row = measure(i,w,s,fps,new)
                        rows.append(row)
                        print(name,weather,surface,fps,'after ' if new else 'before',
                              ' | '.join(' '.join('-' if np.isnan(n) else f'{n:.2f}' for n in group)
                                         for group in np.split(row,[6,12,18,24,28,32,36])))
    for new in (0,1):
        table = np.array(rows[new::2])
        print('after' if new else 'before', 'min/median/max')
        labels = ('8', '15', '22', '30', 'brake', 'hand', 'lift', 'power')
        for label, group in zip(labels, np.split(table,[6,12,18,24,28,32,36],axis=1)):
            stats = [np.nanpercentile(col,[0,50,100]) if np.isfinite(col).any()
                     else [np.nan]*3 for col in group.T]
            print(label, np.array2string(np.array(stats).T, precision=2, suppress_small=True))


if __name__ == '__main__':
    legacy() if '--legacy' in sys.argv else sweep()
