import { CYCLE, DUSK, POWER_RADIUS, TILE } from '../game/data.js';
import { defenseRange } from '../game/combat.js';
import { siteError } from '../game/colony.js';
import { center } from '../game/movement.js';
import { weatherBlend, worker } from '../game/state.js';
import { drawActor, drawBuilding } from './sprites.js';
import { createTerrain } from './terrain.js';

const clamp = (x, max = 1) => Math.min(max, Math.max(0, x));

function glow(ctx, x, y, radius, color) {
  const gradient = ctx.createRadialGradient(x, y, 0, x, y, radius);
  gradient.addColorStop(0, color);
  gradient.addColorStop(1, 'transparent');
  ctx.fillStyle = gradient;
  ctx.fillRect(x - radius, y - radius, radius * 2, radius * 2);
}

function circle(ctx, x, y, radius, color, aspect = 1) {
  ctx.strokeStyle = color;
  ctx.beginPath();
  ctx.ellipse(x, y, radius, radius * aspect, 0, 0, 2 * Math.PI);
  ctx.stroke();
}

function brackets(ctx, x, y, radius, color) {
  ctx.fillStyle = color;
  for (const i of [-1, 1]) {
    for (const j of [-1, 1]) {
      ctx.fillRect(x + i * radius, y + j * radius, -7 * i, -2 * j);
      ctx.fillRect(x + i * radius, y + j * radius, -2 * i, -7 * j);
    }
  }
}

function tile(ctx, p, color) {
  ctx.fillStyle = color + '42';
  ctx.fillRect(p.x - 22, p.y - 22, 44, 44);
  brackets(ctx, p.x, p.y, 23, color);
}

function bar(ctx, a, height, color) {
  const x = Math.round(a.x) - 10;
  const y = Math.round(a.y) - height;
  ctx.fillStyle = '#211c28';
  ctx.fillRect(x - 1, y - 1, 22, 4);
  ctx.fillStyle = color;
  ctx.fillRect(x, y, Math.ceil(20 * a.hp / a.maxHp), 2);
}

function particles(ctx, s, t) {
  for (const fx of s.effects) {
    const f = 1 - fx.life / fx.duration;
    const { x, y, endX, endY, color, kind } = fx;
    ctx.globalAlpha = Math.min(1, 2 - f * 2);
    ctx.strokeStyle = color;
    ctx.fillStyle = color;
    if (kind === 'bolt') {
      ctx.lineWidth = 2;
      ctx.beginPath();
      for (const k of [Math.max(0, f - 0.35), f]) {
        ctx.lineTo(x + (endX - x) * k, y - 17 + (endY - y + 9) * k - 10 * Math.sin(Math.PI * k));
      }
      ctx.stroke();
    } else if (kind === 'slash') {
      const angle = Math.atan2(endY - y, endX - x);
      ctx.lineWidth = 3 - f * 2;
      ctx.beginPath();
      ctx.arc(endX, endY - 7, 9 + f * 4, angle - 1.8 + f, angle + 1.2 + f);
      ctx.stroke();
    } else {
      const radius = (kind === 'power' ? POWER_RADIUS : 25) * f;
      ctx.lineWidth = kind === 'power' ? 3 : 1;
      circle(ctx, x, y, radius, color, kind === 'power' ? 1 : 0.6);
      if (kind === 'power') glow(ctx, x, y, radius + 1, color + '73');
      ctx.fillStyle = color;
      for (let i = 0; i < 12; i++) {
        ctx.fillRect(x + Math.sin(i * 3.8) * radius, y - f * 17 + Math.cos(i * 3.8) * radius * 0.65, 2, 2);
      }
    }
  }
  ctx.globalAlpha = 1;
  ctx.lineWidth = 1;
  if (!s.hearth) return;
  for (let i = 0; i < 14; i++) {
    const f = (i / 14 + t * 0.7) % 1;
    const x = s.hearth.x + Math.sin(t * 3 + i) * (4 + 8 * f) + 10 * f;
    const y = s.hearth.y - 12 - f * (23 + 6 * s.hearth.level);
    ctx.fillStyle = i % 2 ? '#ff8b38' : '#ffda89';
    ctx.fillRect(Math.floor(x), Math.floor(y), 1, 2);
  }
}

function weather(ctx, kind, t, dark, strength) {
  if (!strength) return;
  ctx.globalAlpha = strength;
  const storm = kind === 'storm';
  if (storm || kind === 'rain') {
    ctx.fillStyle = storm ? '#0c1a2960' : '#26384238';
    ctx.fillRect(0, 0, 640, 360);
    ctx.strokeStyle = '#c9dfed55';
    ctx.beginPath();
    for (let i = 1; i < (storm ? 450 : 235) * (0.4 + strength * 0.6); i++) {
      const y = (i * 3317 + t * (180 + (i % 5) * 55)) % 380;
      const x = (i * 773 + 713 - y * (storm ? 0.4 : 0.14)) % 670;
      ctx.moveTo(x, y);
      ctx.lineTo(x + (storm ? 4 : 1), y - 6 - (i % 5));
    }
    ctx.stroke();
  } else if (kind === 'snow') {
    ctx.fillStyle = '#bfced624';
    ctx.fillRect(0, 0, 640, 360);
    for (let i = 1; i < 245 * (0.4 + strength * 0.6); i++) {
      const y = (i * 159 + t * (14 + i % 23)) % 360;
      const x = (i * 451 + 700 + 14 * Math.sin(i + t) - y * 0.3) % 652;
      ctx.fillStyle = i % 3 ? '#ffffffb0' : '#ffffff66';
      ctx.fillRect(Math.floor(x), Math.floor(y), 1 + i % 2, 1 + i % 2);
    }
  } else if (dark) {
    // Windblown ash, with the occasional coal still alight.
    for (let i = 0; i < 36; i++) {
      const x = (i * 233 + t * (8 + i % 7)) % 640;
      const y = (i * 79 + t * 7 + 4 * Math.sin(i + t)) % 360;
      ctx.globalAlpha = (0.4 + 0.3 * Math.sin(t * 1.6 + i)) * dark * strength;
      ctx.fillStyle = i % 5 ? '#aaa9a1' : '#ff9954';
      ctx.fillRect(Math.floor(x), Math.floor(y), 1, 1);
    }
  }
  ctx.globalAlpha = 1;
}

function lighting(ctx, shade, s, x, y, t, dark) {
  const dusk = clamp(1 - Math.abs(s.clock - DUSK + 7) / 12);
  if (dusk) {
    ctx.fillStyle = 'rgba(200,76,25,' + dusk * 0.17 + ')';
    ctx.fillRect(0, 0, 640, 360);
  }
  if (dark) {
    shade.clearRect(0, 0, 640, 360);
    shade.fillStyle = 'rgba(8,23,39,' + dark * 0.54 + ')';
    shade.fillRect(0, 0, 640, 360);
    shade.globalCompositeOperation = 'destination-out';
    glow(shade, s.hero.x - x, s.hero.y - y - 10, 72, '#000000cf');
    for (const e of s.enemies) glow(shade, e.x - x, e.y - y - 9, 24, '#0000008c');
    for (const b of [...s.buildings, s.altar]) {
      const fire = b === s.hearth;
      const r = fire ? 114 + b.level * 15 : 50;
      glow(shade, b.x - x, b.y - y - 8, r + 4 * Math.sin(t * 8), fire ? '#000' : '#000000a0');
    }
    shade.globalCompositeOperation = 'source-over';
    ctx.drawImage(shade.canvas, 0, 0);
  }
  ctx.globalCompositeOperation = 'screen';
  for (const b of [...s.buildings, s.altar]) {
    const fire = b === s.hearth;
    const magic = b.kind === 'shrine' || b.kind === 'altar';
    if (!fire && !magic && (!dark || b.kind === 'farm')) continue;
    const r = (fire ? 69 + 6 * b.level : 29) + Math.sin(t * 8) * 2 + Math.sin(t * 19) * 1.2;
    ctx.globalAlpha = fire ? 0.42 + dark * 0.58 : dark * 0.66 + 0.12;
    glow(ctx, b.x - x, b.y - y - 12, r, magic ? '#b670c17a' : '#ff6a17ac');
  }
  ctx.globalAlpha = 1;
  ctx.globalCompositeOperation = 'source-over';
}

export function createWorld(ctx) {
  let lastMap, terrain;
  const shade = document.createElement('canvas').getContext('2d');
  shade.canvas.width = 640;
  shade.canvas.height = 360;
  const rim = ctx.createRadialGradient(320, 175, 130, 320, 175, 380);
  rim.addColorStop(0, '#0a0c0d00');
  rim.addColorStop(1, '#0a0c0d82');

  return function render(ui, context, t) {
    const s = ui.game;
    const { map, hero } = s;
    if (map !== lastMap) {
      terrain = createTerrain(map);
      lastMap = map;
    }
    const placing = ui.panel === 'place';
    const focus = placing ? ui.cursor : hero;
    // Keep the camp still during short placement moves. Pan for distant sites.
    const cx = placing ? Math.max(focus.x - 180, Math.min(focus.x + 180, s.hearth.x)) : focus.x;
    const cy = placing ? Math.max(focus.y - 68, Math.min(focus.y + 68, s.hearth.y)) : focus.y;
    const x = Math.round(Math.max(-48, Math.min(cx - 320, map.cols * TILE - 592)));
    const y = Math.round(Math.max(-135, Math.min(cy - 190, map.rows * TILE - 260)));
    ui.camera = { x, y };
    ctx.save();
    ctx.translate(-x, -y);
    terrain.drawGround(ctx, x, y, t);

    if (placing) {
      const range = defenseRange(s, ui.cursor.kind);
      if (range) {
        ctx.setLineDash([5, 4]);
        circle(ctx, focus.x, focus.y, range, '#ffec9b');
        ctx.setLineDash([]);
      }
      for (let i = -4; i <= 4; i++) {
        for (let j = -4; j <= 4; j++) {
          ctx.fillStyle = '#fff8c988';
          ctx.fillRect(focus.x + i * TILE - 1, focus.y + j * TILE - 1, 2, 2);
        }
      }
    } else if (context?.target) {
      const a = context.target;
      circle(ctx, a.x, a.y, 17, '#ffeda9', 0.6);
    }
    const visible = a => a.x > x - 36 && a.x < x + 676 && a.y > y - 22 && a.y < y + 431;
    const objects = [...s.buildings, s.altar, ...s.people, hero, ...s.enemies];
    const fighters = [hero, ...s.enemies];
    if (s.visitor) objects.push(s.visitor);
    for (const n of map.nodes) if (n.amount && visible(n)) objects.push(n);
    objects.sort((a, b) => a.y - b.y);
    for (const a of objects) {
      if (!visible(a)) continue;
      if (a.kind === 'wood' || a.level) {
        const obscures = fighters.some(p => a.y >= p.y && a.y - p.y < 45 && Math.abs(a.x - p.x) < 20);
        if (obscures) ctx.globalAlpha = 0.47;
      }
      if (a.amount) terrain.drawNode(ctx, a, t);
      else if (a.level) drawBuilding(ctx, a, t);
      else drawActor(ctx, a, t);
      ctx.globalAlpha = 1;
    }
    ctx.restore();

    const dark = clamp(Math.min((s.clock - DUSK + 12) / 13, (CYCLE - s.clock) / 8));
    lighting(ctx, shade, s, x, y, t, dark);
    const blend = weatherBlend(s);
    weather(ctx, s.previousWeather, t, dark, 1 - blend);
    weather(ctx, s.weather, t, dark, blend);
    if (s.lightning && ui.options.flashes) {
      ctx.fillStyle = 'rgba(230,239,255,' + s.lightning + ')';
      ctx.fillRect(0, 0, 640, 360);
    }
    ctx.fillStyle = rim;
    ctx.fillRect(0, 0, 640, 360);

    ctx.save();
    ctx.translate(-x, -y);
    particles(ctx, s, t);
    for (const a of s.enemies) bar(ctx, a, a.kind === 'brute' ? 36 : 24, '#ff795e');
    for (const a of [hero, ...s.people]) if (a.hp < a.maxHp) bar(ctx, a, a === hero ? 32 : 26, '#94efaf');
    for (const a of s.buildings) {
      if (a.kind === 'farm' && !worker(s, a)) {
        ctx.fillStyle = '#402132';
        ctx.fillRect(a.x - 4, a.y - 28, 8, 12);
        ctx.fillStyle = '#ffdd6d';
        ctx.fillRect(a.x - 1, a.y - 26, 2, 5);
        ctx.fillRect(a.x - 1, a.y - 20, 2, 2);
      }
      if (a.boost) circle(ctx, a.x, a.y, 22, '#ffcf7e', 0.6);
    }
    if (!s.hearth) {
      const pos = { x: center(hero.x), y: center(hero.y) };
      brackets(ctx, pos.x, pos.y, 23, siteError(s, pos) ? '#ff7d69' : '#ffefac');
    }
    if (placing) {
      tile(ctx, focus, siteError(s, focus) ? '#ff7570' : '#a9ffb2');
      ctx.globalAlpha = 0.8;
      drawBuilding(ctx, ui.cursor, t);
    } else {
      const tip = (a, offset, color) => {
        const xx = Math.round(a.x);
        const yy = Math.round(a.y) - offset + Math.round(1.5 * Math.sin(t * 4));
        ctx.fillStyle = '#151d2b';
        for (let i = 0; i <= 4; i++) ctx.fillRect(xx - i - 1, yy - i - 1, i * 2 + 3, 3);
        ctx.fillStyle = color;
        for (let i = 0; i <= 4; i++) ctx.fillRect(xx - i, yy - i, i * 2 + 1, 1);
      };
      tip(hero, hero.hp < hero.maxHp ? 36 : 30, '#ffdf86');
      if (s.visitor?.waiting) tip(s.visitor, 25, '#9dffdc');
    }
    ctx.restore();
  };
}
