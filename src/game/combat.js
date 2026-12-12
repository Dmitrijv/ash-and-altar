import { BUILDINGS, POWER_RADIUS, UNITS } from './data.js';
import { distance, land, nearest, slide, walk } from './movement.js';
import { actor, announce, effect, heal, heroData, random } from './state.js';
import { fallBack } from './colony.js';

export function spawnRaid(s, count, boss = false) {
  let bearing = random(s) * Math.PI * 2;
  for (let i = 0; i < count; i++) {
    const kind = boss && i === 0 ? 'brute' : i % 3 === 2 ? 'wraith' : 'wolf';
    const radius = 245 + random(s) * 55;
    bearing += 0.21 + random(s) * 0.22;
    let x, y;
    for (let j = 0; j < 32; j++) {
      x = s.hearth.x + Math.cos(bearing) * radius;
      y = s.hearth.y + Math.sin(bearing) * radius;
      if (land(s.map, x, y)) break;
      bearing += 0.45;
    }
    if (!land(s.map, x, y)) continue;
    const health = UNITS[kind].health + 7 * (s.day - 1);
    s.enemies.push(actor(kind, { x, y }, health));
  }
  announce(s, boss ? 'The Hollow King approaches' : 'Raiders in the woods', 'dusk');
}

export function cast(s) {
  const h = s.hero;
  if (h.power > 0) return 'Power returns in ' + Math.ceil(h.power) + 's';
  const warden = h.kind === 'warden';
  const def = heroData(s);
  h.power = def.cooldown;
  const near = a => distance(a, h) <= POWER_RADIUS;
  for (const p of [h, ...s.people].filter(near)) {
    if (warden || s.tech.includes(3)) heal(p, warden ? 55 : 50);
    if (!warden) p.boost = 10;
  }
  for (const b of s.buildings.filter(near)) {
    if ((b.kind === 'farm') === warden) b.boost = 14;
    if (warden && b.kind === 'fire' && s.tech.includes(3)) heal(b, 60);
  }
  if (!warden) {
    for (const e of s.enemies.filter(near)) damage(e, 40);
  }
  effect(s, 'power', h, h, def.color, 0.65);
  announce(s, def.power, 'power', 1.5);
}

export function dodge(s, { x, y }) {
  const h = s.hero;
  if (h.dodge > 0) return;
  const n = Math.hypot(x, y);
  h.dx = n ? x / n : h.facing;
  h.dy = n ? y / n : 0;
  h.dash = 0.19;
  h.dodge = 2;
}

export function moveHero(s, input, dt) {
  const h = s.hero;
  h.power = Math.max(0, h.power - dt);
  h.dodge = Math.max(0, h.dodge - dt);
  if (h.dash > 0) {
    h.dash = Math.max(0, h.dash - dt);
    slide(s.map, h, h.dx * dt * 244, h.dy * dt * 244);
    return;
  }
  slide(s.map, h, input.x * dt * 88, input.y * dt * 88);
}

function damage(a, amount) {
  if (a.dash > 0) return;
  a.hp = Math.max(0, a.hp - amount);
  a.hit = 0.2;
}

function strike(s, attacker, target, stats, power, color) {
  if (attacker.cooldown > 0) return;
  attacker.attack = 0.25;
  attacker.cooldown = stats.delay / (attacker.boost > 0 ? 1.75 : 1);
  attacker.facing = Math.sign(target.x - attacker.x) || 1;
  damage(target, power);
  const ranged = stats.range > 45;
  effect(s, ranged ? 'bolt' : 'slash', attacker, target, color, ranged ? 0.18 : 0.22);
  s.sounds.push(target === s.hero || target === s.hearth ? 'hurt' : ranged ? 'shoot' : 'hit');
}

export function defenseRange(s, kind) {
  const range = BUILDINGS[kind].range;
  if (!range) return 0;
  return range + (s.hero.kind === 'ember' && s.tech.includes(1) ? 40 : 0);
}

function defend(s, b) {
  const stats = BUILDINGS[b.kind];
  if (!stats.range || b.cooldown > 0) return;
  const range = defenseRange(s, b.kind);
  if (b.kind === 'grove') {
    for (const p of [s.hero, ...s.people]) {
      if (distance(p, b) > range || p.hp >= p.maxHp) continue;
      heal(p, 6);
      effect(s, 'ring', p, p, '#86ffb5');
    }
    b.cooldown = stats.delay;
    return;
  }
  const target = nearest(b, s.enemies, range);
  if (!target) return;
  const color = { tower: '#ffe6ad', forge: '#ff8548', shrine: '#e8a7ff' }[b.kind];
  strike(s, b, target, stats, stats.damage, color);
  if (b.kind === 'forge') {
    for (const e of s.enemies) {
      if (e !== target && distance(e, target) < 38) damage(e, 13);
    }
    effect(s, 'ring', target, target, color);
  }
}

function soldier(s, p, dt) {
  const stats = UNITS[p.kind];
  const anchor = s.rally ? s.hero : s.hearth;
  const target = nearest(p, s.enemies, s.rally ? 105 : 158);
  if (!target || distance(p, anchor) > 180) return fallBack(s, p, dt, anchor);
  if (!walk(s.map, p, target, dt * 49, stats.range)) return;
  const power = stats.damage * (s.hero.kind === 'warden' && s.tech.includes(2) ? 1.5 : 1);
  strike(s, p, target, stats, power, '#ffefac');
}

export function fight(s, dt) {
  const h = s.hero;
  if (distance(h, s.hearth) < 62 && !s.enemies.length) heal(h, dt * 3);
  const stats = heroData(s);
  const target = nearest(h, s.enemies, stats.range);
  if (target) {
    const bonus = h.kind === 'ember' && s.tech.includes(2) ? 12 : 0;
    strike(s, h, target, stats, stats.damage + bonus, stats.color);
  }

  for (const b of s.buildings) defend(s, b);
  for (const p of s.people) {
    if (p.hp && p.kind !== 'settler') soldier(s, p, dt);
  }
  const allies = [s.hero, ...s.people];
  for (const e of s.enemies) {
    if (!e.hp) {
      s.kills++;
      effect(s, 'ring', e, e, '#ea9dae');
      continue;
    }
    const stats = UNITS[e.kind];
    const victim = nearest(e, allies, 68) || s.hearth;
    const reach = stats.range + (victim === s.hearth ? 11 : 0);
    if (walk(s.map, e, victim, dt * stats.speed, reach)) {
      strike(s, e, victim, stats, stats.damage, '#ff7970');
    }
  }
  s.enemies = s.enemies.filter(e => e.hp);
}
