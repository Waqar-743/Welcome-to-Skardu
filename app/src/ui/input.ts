import type { Controls } from '../core/types.ts';
const held = new Set<string>(),
  taps = new Set<string>(),
  fingers = new Map<number, string>();
const shifts: (1 | -1)[] = [];
let driving = false,
  focused = true,
  auto = false;
const clear = () => {
  held.clear();
  taps.clear();
  fingers.clear();
  shifts.length = 0;
  auto = false;
};
export function drive(on: boolean) {
  if (on !== driving) clear();
  driving = on;
}
const down = (key: string) => held.has(key) || taps.has(key);
const pad = () => (focused ? navigator.getGamepads?.().find((p) => p?.connected) : null);
export function lookBack() {
  return driving && (down('KeyB') || !!pad()?.buttons[3]?.pressed);
}
export function readControls(): Controls {
  const p = driving ? pad() : null,
    x = p?.axes[0] || 0;
  const brake = down('ArrowDown') || down('KeyS') ? 1 : p?.buttons[6]?.value || 0;
  const value: Controls = {
    throttle: down('ArrowUp') || down('KeyW') || (auto && !brake) ? 1 : p?.buttons[7]?.value || 0,
    brake,
    steer:
      Number(down('ArrowRight') || down('KeyD')) - Number(down('ArrowLeft') || down('KeyA')) ||
      Math.sign(x) * Math.max(0, (Math.abs(x) - 0.14) / 0.86),
    drift: down('Space') || !!p?.buttons[1]?.pressed,
    shift: shifts.shift() || 0,
    horn: down('KeyH') || !!p?.buttons[10]?.pressed,
  };
  taps.clear();
  return value;
}
export function bind(root: HTMLElement, action: (code: string) => void) {
  const press = (k: string) => {
    if (driving) {
      if (k === 'KeyQ' || k === 'KeyE') shifts.push(k === 'KeyQ' ? -1 : 1);
      taps.add(k);
    }
    action(k);
  };
  window.addEventListener('keydown', (e) => {
    if (e.ctrlKey || e.metaKey || e.altKey) return;
    if (/^(Arrow|Space|Backspace|Enter|Escape|Key[WASDRCBHQEPM])/.test(e.code)) e.preventDefault();
    if (!e.repeat || (!driving && e.code.startsWith('Arrow'))) {
      if (driving) held.add(e.code);
      press(e.code);
    }
  });
  window.addEventListener('keyup', (e) => held.delete(e.code));
  window.addEventListener('blur', () => {
    focused = false;
    clear();
    if (driving) action('Escape');
  });
  window.addEventListener('focus', () => {
    focused = true;
  });
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) clear();
  });
  root.addEventListener('pointerdown', (e) => {
    const k = (e.target as HTMLElement).closest<HTMLElement>('[data-key]')?.dataset.key;
    if (!k || !driving) return;
    root.setPointerCapture(e.pointerId);
    fingers.set(e.pointerId, k);
    held.add(k);
    auto = true;
    press(k);
  });
  root.addEventListener('lostpointercapture', (e) => {
    const k = fingers.get(e.pointerId);
    fingers.delete(e.pointerId);
    if (k && ![...fingers.values()].includes(k)) held.delete(k);
  });
  const keys = [
    'Enter',
    'Escape',
    'KeyR',
    'KeyB',
    'KeyQ',
    'KeyE',
    '',
    '',
    'Backspace',
    'Escape',
    '',
    'KeyC',
    'ArrowUp',
    'ArrowDown',
    'ArrowLeft',
    'ArrowRight',
  ];
  let last = 0;
  function poll() {
    const p = pad();
    let mask = 0;
    if (p)
      keys.forEach((k, i) => {
        if (!k || (driving && [0, 1, 3, 12, 13, 14, 15].includes(i))) return;
        if (
          p.buttons[i]?.pressed ||
          (!driving && [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -p.axes[1], p.axes[1], -p.axes[0], p.axes[0]][i] > 0.6)
        ) {
          mask |= 1 << i;
          if (!(last & (1 << i))) press(k);
        }
      });
    last = mask;
    requestAnimationFrame(poll);
  }
  poll();
}
