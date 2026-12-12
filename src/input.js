const keys = {
  ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: 'left', ArrowRight: 'right',
  KeyW: 'up', KeyS: 'down', KeyA: 'left', KeyD: 'right',
  Enter: 'accept', Space: 'accept', KeyE: 'accept', Escape: 'back',
  ShiftLeft: 'dodge', ShiftRight: 'dodge', KeyB: 'build', KeyQ: 'power',
  KeyC: 'council', KeyM: 'map', KeyP: 'pause', Tab: 'speed', KeyF: 'full', KeyR: 'rally',
};

const buttons = {
  0: 'accept', 1: 'back', 2: 'build', 3: 'power', 4: 'council', 5: 'map',
  7: 'rally', 8: 'speed', 9: 'pause', 12: 'up', 13: 'down', 14: 'left', 15: 'right',
};

const directions = ['up', 'down', 'left', 'right'];

export function stick(x, y) {
  const magnitude = Math.hypot(x, y);
  if (magnitude < 0.22) return { x: 0, y: 0 };
  const strength = Math.min(1, (magnitude - 0.22) / 0.7);
  return { x: x * strength / magnitude, y: y * strength / magnitude };
}

export function padState(pad) {
  const active = new Set();
  for (const [i, name] of Object.entries(buttons)) {
    if (pad?.buttons[i]?.pressed) active.add(name);
  }
  const axes = stick(pad?.axes[0] || 0, pad?.axes[1] || 0);
  return { active, axes };
}

export function createInput(ui, canvas) {
  const held = new Set();
  let lastButtons = new Set();
  let lastDir = '';
  let repeatAt = 0;
  let padIndex;
  let pointerTime = 0;

  function act(name, pad) {
    ui.pad = pad;
    ui.audio.unlock();
    ui.action(name);
  }

  window.addEventListener('keydown', e => {
    const name = keys[e.code];
    if (!name || e.metaKey || e.ctrlKey || e.altKey) return;
    e.preventDefault();
    if (e.repeat) return;
    held.add(e.code);
    ui.pad = false;
    ui.audio.unlock();
    if (directions.includes(name)) {
      // Capture even a tap that begins and ends between animation frames.
      if (ui.panel) ui.action(name);
      lastDir = name;
      repeatAt = performance.now() + 350;
    } else ui.action(name);
  });
  window.addEventListener('keyup', e => {
    held.delete(e.code);
    if (keys[e.code] === lastDir) lastDir = '';
  });
  window.addEventListener('blur', () => {
    held.clear();
    lastButtons.clear();
    ui.pause();
  });
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) {
      held.clear();
      ui.pause();
    }
  });

  function pointer(e, commit) {
    const r = canvas.getBoundingClientRect();
    const x = (e.clientX - r.left) * canvas.width / r.width;
    const y = (e.clientY - r.top) * canvas.height / r.height;
    const hit = ui.targets.find(t => x >= t.x && x <= t.x + t.w && y >= t.y && y <= t.y + t.h);
    pointerTime = performance.now();
    canvas.style.cursor = hit ? 'pointer' : 'default';
    if (hit?.index != null) ui.focus(hit.index);
    if (!commit) return;
    ui.pad = false;
    ui.audio.unlock();
    if (hit) ui.action(hit.action || 'accept');
    else if (ui.panel === 'place') ui.point(x, y);
  }
  canvas.addEventListener('pointermove', e => pointer(e, false));
  canvas.addEventListener('pointerdown', e => {
    if (e.button === 2) act('back', false);
    else if (e.button === 0) pointer(e, true);
  });
  canvas.addEventListener('contextmenu', e => e.preventDefault());

  return function poll(now) {
    if (document.hidden || !document.hasFocus()) return;
    if (now - pointerTime > 2000 && canvas.style.cursor !== 'none') canvas.style.cursor = 'none';
    const pads = Array.from(navigator.getGamepads?.() || []).filter(Boolean);
    const pad = pads.find(p => p.buttons.some(b => b.pressed)) || pads.find(p => p.index === padIndex) || pads[0];
    if (padIndex != null && !pads.some(p => p.index === padIndex)) ui.pause();
    padIndex = pad?.index;
    const { active, axes } = padState(pad);
    if (axes.x || axes.y || active.size) ui.pad = true;
    const down = new Set([...held].map(code => keys[code]).concat([...active]));
    const dx = Number(down.has('right')) - Number(down.has('left'));
    const dy = Number(down.has('down')) - Number(down.has('up'));
    ui.move = dx || dy ? stick(dx, dy) : axes;

    const { x, y } = ui.move;
    const dir = Math.max(Math.abs(x), Math.abs(y)) < 0.48 ? ''
      : Math.abs(x) > Math.abs(y) ? (x > 0 ? 'right' : 'left') : (y > 0 ? 'down' : 'up');
    if (dir && (dir !== lastDir || now >= repeatAt)) {
      if (ui.panel) {
        if (ui.pad) ui.audio.unlock();
        ui.action(dir);
      }
      repeatAt = now + (dir === lastDir ? 125 : 350);
    }
    lastDir = dir;
    for (const name of active) {
      if (!directions.includes(name) && !lastButtons.has(name)) act(name, true);
    }
    lastButtons = active;
  };
}
