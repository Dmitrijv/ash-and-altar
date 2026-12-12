import { BUILD_RADIUS, BUILDINGS, FIRE_HEALTH, MEAL, REPAIR, RESOURCES, SETTLER_HEALTH, TILE, UNITS } from './data.js';
import { distance, land, nearest, walk } from './movement.js';
import { addSettler, announce, capacity, effect, employedAt, heal, heroData, idle, worker } from './state.js';

export function missing(s, cost) {
  for (const [kind, n] of Object.entries(cost)) {
    if (s.stock[kind] < n) return 'Need ' + (n - s.stock[kind]) + ' more ' + RESOURCES[kind].name.toLowerCase();
  }
  return '';
}

function pay(s, cost) {
  for (const [kind, n] of Object.entries(cost)) s.stock[kind] -= n;
}

export function locked(s, kind) {
  if ((kind === 'forge' || kind === 'grove') && kind !== heroData(s).building) return 'Unavailable to this hero';
  if (kind === 'shrine' && !s.sacrificed) return 'Make an offering at the Old Altar';
  if (kind === heroData(s).building && !s.tech.includes(0)) return 'Research ' + heroData(s).tech[0].name;
  if (kind === 'barracks' && s.buildings.some(b => b.kind === kind)) return 'Barracks already built';
  return '';
}

export function siteError(s, pos) {
  if (s.hearth && distance(s.hearth, pos) > BUILD_RADIUS) return 'Too far from the hearth';
  if ([s.altar, ...s.buildings].some(b => Math.abs(pos.x - b.x) < 48 && Math.abs(pos.y - b.y) < 48)) return 'Site occupied';
  for (const x of [-18, 0, 18]) {
    for (const y of [-17, 0, 17]) {
      if (!land(s.map, pos.x + x, pos.y + y)) return 'Find dry land';
    }
  }
  // A fallen carrier returns undelivered goods to their original site.
  for (const n of s.map.nodes) {
    if (Math.abs(pos.x - n.x) >= 30 || Math.abs(pos.y - n.y) >= 30) continue;
    if (n.amount) return 'Clear resources first';
    if (worker(s, n)) return 'Wait for delivery';
  }
  return '';
}

export function suggestedSite(s) {
  const fire = s.hearth;
  const reach = Math.floor(BUILD_RADIUS / TILE);
  const sites = [];
  for (let x = reach; x >= -reach; x--) {
    for (let y = -reach; y <= reach; y++) {
      const pos = { x: fire.x + x * TILE, y: fire.y + y * TILE };
      if (distance(pos, fire) <= BUILD_RADIUS) sites.push(pos);
    }
  }
  sites.sort((a, b) => distance(a, fire) - distance(b, fire));
  let blocked;
  for (const pos of sites) {
    const issue = siteError(s, pos);
    if (!issue) return pos;
    if (!blocked && issue === 'Clear resources first') blocked = pos;
  }
  return blocked || { x: fire.x, y: fire.y };
}

export function build(s, kind, pos) {
  if (s.hearth && kind === 'fire') return 'Hearth already lit';
  if (!s.hearth && kind !== 'fire') return 'Light your hearth first';
  const def = BUILDINGS[kind];
  const issue = locked(s, kind) || missing(s, def.cost) || siteError(s, pos);
  if (issue) return issue;
  pay(s, def.cost);
  const b = { id: 'b' + s.buildings.length, kind, x: pos.x, y: pos.y, level: 1, boost: 0, cooldown: 0 };
  s.buildings.push(b);
  effect(s, 'ring', b, b, '#ffdc85', 0.6);
  if (kind === 'fire') {
    // The hearth reference is also restored after loading a save.
    s.hearth = b;
    b.hp = b.maxHp = FIRE_HEALTH;
    announce(s, 'Hearth lit. Plant food before dusk.', 'settle', 4);
    return;
  }
  announce(s, def.name + ' built', 'build');
}

export function assign(s, target) {
  if (!s.hearth) return 'Light your hearth first';
  if (worker(s, target)) return 'Already staffed';
  if (target.amount === 0) return 'Depleted';
  const p = idle(s)[0];
  if (!p) return 'No idle settlers';
  p.job = target.id;
  p.work = 0;
  const name = target.kind === 'farm' ? 'Plantation' : RESOURCES[target.kind].name;
  announce(s, p.name + ' assigned  ·  ' + name);
}

export function release(s, p) {
  if (p.carrying) return 'Wait for delivery';
  if (p.kind !== 'settler') {
    p.kind = 'settler';
    p.hp = Math.ceil(SETTLER_HEALTH * p.hp / p.maxHp);
    p.maxHp = SETTLER_HEALTH;
    if (!s.people.some(a => a.kind !== 'settler')) s.rally = false;
  }
  p.job = null;
  p.work = 0;
  announce(s, p.name + ' is free');
}

export function train(s, kind) {
  if (!s.buildings.some(b => b.kind === 'barracks')) return 'Build a Barracks first';
  const p = idle(s)[0];
  if (!p) return 'No idle settlers';
  const def = UNITS[kind];
  const issue = missing(s, def.cost);
  if (issue) return issue;
  pay(s, def.cost);
  p.kind = kind;
  p.hp = p.maxHp = def.health;
  announce(s, p.name + ' trained as ' + def.name, 'train');
}

export function sacrifice(s) {
  if (s.sacrificed) return 'The altar is silent';
  if (!s.hearth || distance(s.hero, s.altar) > 48) return 'Approach the Old Altar';
  const p = idle(s)[0];
  if (!p || s.people.length < 2) return 'Need a spare idle settler';
  s.people.splice(s.people.indexOf(p), 1);
  s.sacrificed = true;
  s.losses++;
  effect(s, 'ring', s.altar, s.altar, '#eab9ff', 1);
  announce(s, p.name + ' is gone. Night Spire unlocked.', 'altar', 5);
}

export function techError(s, index) {
  if (s.tech.includes(index)) return 'Learned';
  const tree = heroData(s).tech;
  if (index && !s.tech.includes(0)) return 'Requires ' + tree[0].name;
  if (index === 3 && s.tech.length < 3) return 'Learn both branches first';
  return missing(s, tree[index].cost);
}

export function research(s, index) {
  const issue = techError(s, index);
  if (issue) return issue;
  const def = heroData(s).tech[index];
  pay(s, def.cost);
  s.tech.push(index);
  announce(s, def.name + ' learned', 'research');
}

export function repair(s) {
  if (s.hearth.hp === s.hearth.maxHp) return 'Hearth at full health';
  const issue = missing(s, REPAIR);
  if (issue) return issue;
  pay(s, REPAIR);
  heal(s.hearth, 70);
  announce(s, 'Hearth mended', 'build');
}

export function welcome(s, accept) {
  if (accept) {
    if (s.people.length >= capacity(s)) return 'Build a cottage first';
    const p = addSettler(s, s.visitor);
    announce(s, p.name + ' joins the settlement', 'arrival');
  } else {
    announce(s, 'The traveler heads into the wilds', 'back');
  }
  s.visitor = null;
  s.nextVisitor = s.elapsed + 43;
}

export function findWork(s, kind) {
  const list = kind === 'farm' ? s.buildings : s.map.nodes;
  return nearest(s.hearth, list.filter(n => n.kind === kind && n.amount !== 0 && !worker(s, n)));
}

export function fallBack(s, p, dt, origin) {
  const angle = p.id * 2.4;
  const radius = 30 + 8 * Math.floor(p.id / 4) % 4;
  const pos = { x: origin.x + radius * Math.cos(angle), y: origin.y + radius * Math.sin(angle) };
  walk(s.map, p, land(s.map, pos.x, pos.y) ? pos : origin, 55 * dt, 7);
}

function farm(s, p, plot, dt) {
  if (!walk(s.map, p, { x: plot.x + 12, y: plot.y + 10 }, 48 * dt)) return;
  p.work += dt * (plot.boost > 0 ? 2 : 1) * (s.weather === 'rain' ? 1.5 : 1);
  if (p.work < 12) return;
  p.work -= 12;
  s.stock.food += s.hero.kind === 'warden' && s.tech.includes(1) ? 4.5 : 3;
  effect(s, 'ring', plot, plot, '#c6f684');
  s.sounds.push('gather');
}

function haul(s, p, node, dt) {
  if (p.carrying) {
    if (!walk(s.map, p, s.hearth, 35 * dt, 19)) return;
    s.stock[p.carrying] += p.load;
    if (p.carrying === 'relic') announce(s, 'Relic delivered to the hearth', 'research');
    else s.sounds.push('gather');
    effect(s, 'ring', p, p, '#ffda80');
    p.carrying = null;
    p.load = 0;
    if (!node.amount) p.job = null;
    return;
  }
  if (!walk(s.map, p, node, 46 * dt, 12)) return;
  p.work += dt;
  if (p.work < 2.3) return;
  p.work = 0;
  p.carrying = node.kind === 'berries' ? 'food' : node.kind;
  p.load = Math.min(node.amount, RESOURCES[node.kind].load);
  node.amount -= p.load;
}

export function feedAndWork(s, p, dt) {
  if (!s.hearth) return fallBack(s, p, dt, s.hero);
  p.hunger += dt;
  if (p.hunger >= MEAL && s.stock.food >= 1) {
    s.stock.food--;
    p.hunger -= MEAL;
    heal(p, 8);
  } else if (p.hunger >= MEAL * 2) {
    p.hp = 0;
  }
  if (!p.hp || p.kind !== 'settler') return;
  if (!p.job) return fallBack(s, p, dt, s.hearth);
  const target = employedAt(s, p);
  if (target.kind === 'farm') farm(s, p, target, dt);
  else haul(s, p, target, dt);
}

export function returnCargo(s, p) {
  if (p.carrying) employedAt(s, p).amount += p.load;
}
