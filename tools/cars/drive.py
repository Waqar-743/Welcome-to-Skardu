"""60 Hz flat-ground estimates. No terrain, body rotation except yaw, gearbox transients in turns or Jolt."""
import ast
import math
from pathlib import Path

for line in (Path(__file__).resolve().parents[2] / "game/settings_drive.part").read_text().splitlines():
    if line.startswith("const "):
        key, value = line[6:].split(" := ")
        globals()[key] = ast.literal_eval(value.split("#")[0].strip())

dt = 1 / 60


def sat(x):
    return min(1, max(0, x))


def smooth(a, b, x):
    t = sat((x-a)/(b-a))
    return t*t*(3-2*t)


def move(a, b, rate):
    return a + max(-dt*rate, min(dt*rate, b-a))


def run(i, test, wet=0, sand=0, start=0):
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
    gear = 3 if v > 10 else 1
    rpm = DRIVE_IDLE
    clutch = timer = dist = 0.
    stopping = False
    held_spin = 0
    ax = ay = 0
    for tick in range(3240):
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
        gas = move(gas, acc, DRIVE_GAS)
        brake = move(brake, stop, DRIVE_BRAKE_RATE)
        steer = move(steer, key, DRIVE_RATE+(DRIVE_FAST_RATE-DRIVE_RATE)*smooth(0, DRIVE_FAST, abs(v)) if key else DRIVE_CENTER)
        target = brake*smooth(DRIFT_TRIGGER, 1, abs(steer))*smooth(DRIFT_START, DRIFT_FULL, v+loose*DRIFT_KEEP)
        loose = move(loose, target, DRIFT_ATTACK if target > loose else DRIFT_RELEASE)
        lock = move(lock, hand, DRIFT_ATTACK if hand else DRIFT_RELEASE)
        target = smooth(DRIFT_DONUT_KEY, 1, min(abs(steer), gas))*(1-smooth(DRIFT_DONUT_LOW, DRIFT_DONUT_HIGH, speed))*(1-brake)
        donut = move(donut, target, DRIFT_DONUT_IN if target > donut else DRIFT_DONUT_OUT)
        assist = max(loose, lock, move(assist, 0, DRIFT_FADE))
        limit = DRIVE_LOCK/(1+DRIVE_FADE*abs(v))
        angle = max(-limit, min(limit, steer*limit-beta*DRIFT_COUNTER*assist))
        timer = max(0, timer-dt)
        if not timer and not stopping and gear<5 and v*DRIVE_RATIOS[gear]*DRIVE_RPM>DRIVE_UP:
            gear += 1
            timer, clutch = DRIVE_SHIFT, 0
        ratio = DRIVE_RATIOS[gear]
        clutch = move(clutch, timer < DRIVE_ENGAGE, DRIVE_CLUTCH)
        coupled = abs(v*ratio)*DRIVE_RPM
        loaded = max(DRIVE_IDLE+gas*DRIVE_LAUNCH_RPM, coupled)
        rev = loaded*(1-DRIVE_DIP*timer/DRIVE_SHIFT) if timer else (DRIVE_IDLE+gas*DRIVE_FREE)*(1-clutch)+loaded*clutch
        rpm += (min(DRIVE_REDLINE, rev)-rpm)*dt*DRIVE_RESPONSE
        torque = hp/mass*DRIVE_TORQUE*(1-DRIVE_TAPER*((rpm-DRIVE_PEAK)/DRIVE_BAND)**2)
        power = torque*ratio*DRIVE_FINAL*clutch*gas*(DRIVE_LAUNCH+(1-DRIVE_LAUNCH)*smooth(DRIVE_LOW, DRIVE_HIGH, abs(v)))
        power *= 1-smooth(DRIVE_REDLINE-DRIVE_LIMIT_BAND, DRIVE_REDLINE, coupled)
        power -= math.copysign(clutch*(1-gas)*ratio*DRIVE_OVERRUN, v)
        rated = DRIVE_TOP[i]/3.6
        coefficient = DRIVE_DRAG+DRIVE_EXTRA_DRAG*smooth(DRIVE_DRAG_START, 1, speed/rated)
        drag = hp/mass*coefficient/rated**3*speed+(DRIVE_ROLL+sand*DRIVE_SAND_ROLL)/max(DRIVE_ROLL_REF, speed)
        fx, fy = -drag*v, -drag*side
        moment = -yaw*(DRIFT_YAW+(DRIFT_HAND_YAW-DRIFT_YAW)*lock)
        target = (loose*(DRIFT_ANGLE+sand*DRIFT_LOOSE)*(1-lock)+DRIFT_HAND*lock)*steer
        target += beta*gas*DRIFT_POWER_HOLD*(1-abs(steer))
        rate = max(-DRIFT_RATE, min(DRIFT_RATE, (target-beta)*DRIFT_CATCH))
        moment += assist*((rate-yaw)*inertia*DRIFT_RESPONSE-moment)
        moment += donut*((steer*DRIFT_DONUT_RATE-yaw)*inertia*DRIFT_RESPONSE-moment)
        pull = DRIFT_DONUT_PULL/math.sqrt(1+(DRIFT_DONUT_PULL*math.hypot(v, side+yaw*axle)/DRIFT_DONUT_CAP)**2)
        fx -= donut*v*pull
        fy -= donut*(side+yaw*axle)*pull
        for j in range(4):
            rear = j >= 2
            x, y = (-axle if rear else axle), (-width if j%2==0 else width)
            load = max(0, 9.81/4-(ax/x+ay/y)*(SPRING_HEIGHT+SPRING_COM)/4)
            c, s = (1, 0) if rear else (math.cos(angle), math.sin(angle))
            along = (v-y*yaw)*c+(side+x*yaw)*s
            slip = math.atan2((side+x*yaw)*c-(v-y*yaw)*s, max(abs(along), DRIVE_SIDE_REF))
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
        ax, ay = fx, fy
        yaw += dt*(moment/inertia-SPRING_DRAG*yaw)
        turn += dt*yaw
        v, side = v+dt*fx, side+dt*fy
        c, s = math.cos(dt*yaw), math.sin(dt*yaw)
        v, side = v*c+side*s, side*c-v*s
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


def drop(i):
    z, vz, low, bounce = 2., 0., 0., 0.
    for _ in range(150):
        t = min(SPRING_BUMP, -z)
        damping = SPRING_DAMP[i]+SPRING_LAND*smooth(SPRING_SOFT, SPRING_HARD, -vz)
        press = 9.81/4+t*SPRING_RATE[i]-vz*damping+max(0, t-SPRING_STOP)**2*SPRING_PROGRESSIVE
        load = max(0, min(SPRING_LIMIT, press))*smooth(-SPRING_DROOP, -9.81/4/SPRING_RATE[i], t)
        vz += dt*(4*load-9.81)
        z += dt*vz
        low = min(low, z)
        if low < 0:
            bounce = max(bounce, z)
    return round(low, 3), round(bounce, 3)


if __name__ == '__main__':
    for i in range(4):
        print(i, '0-60 s / stop m', [run(i, 'stop', wet) for wet in range(3)])
        print('slide peak/end', run(i, 'slide', start=80/3.6), 'flick peak/held/end', run(i, 'flick', start=17))
        times = [run(i, 'spin', w, s, v) for w in range(3) for s in range(2) for v in [0, 30/3.6]]
        print('spin range s, first and second', [(min(t), max(t)) for t in zip(*times)])
        road, sand = [run(i, 'top', sand=s) for s in range(2)]
        print('road/sand km/h %.2f %.2f ratio %.3f' % (road, sand, sand/road), 'drop low/rebound m', drop(i))
