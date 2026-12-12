import { generateMap } from '../art/terrain/map.js';
import { ALTAR, CAPACITY, DUSK, HEROES, NAMES, SETTLER_HEALTH, START } from './data.js';

export function createGame(seed, hero = 'warden') {
  const s = {
    seed, rng: seed >>> 0, map: generateMap(seed), nextId: 1,
    hero: { ...actor(hero, START, 150), dash: 0, dodge: 0, power: 0 },
    hearth: null, altar: { ...ALTAR, kind: 'altar', level: 1, boost: 0 },
    buildings: [], people: [], enemies: [], effects: [], sounds: [], rally: false,
    stock: { wood: 24, stone: 7, food: 20, relic: 0 }, tech: [], sacrificed: false,
    day: 1, clock: 0, weather: 'clear', front: 0, nextWeather: 30, lightning: 0,
    previousWeather: 'clear', weatherSince: 0,
    nextVisitor: 19, visitor: null, waves: [], kills: 0, losses: 0,
    message: '', messageTime: 0, status: 'playing', endless: false, elapsed: 0,
  };
  for (let i = 0; i < 4; i++) addSettler(s, START);
  return s;
}

export function random(s) {
  s.rng = (Math.imul(s.rng, 1664525) + 1013904223) >>> 0;
  return s.rng / 4294967296;
}

export function actor(kind, pos, hp) {
  return {
    kind, x: pos.x, y: pos.y, hp, maxHp: hp, facing: 1, variant: 0, moving: false,
    attack: 0, cooldown: 0, hit: 0, boost: 0, carrying: null,
  };
}

export function addSettler(s, pos) {
  const id = s.nextId++;
  const person = {
    ...actor('settler', pos, SETTLER_HEALTH), id, variant: id - 1, name: NAMES[(id - 1) % NAMES.length],
    job: null, work: 0, load: 0, hunger: 0,
  };
  if (!s.hearth) {
    person.x += id % 2 ? -26 : 26;
    person.y += id < 3 ? -18 : 20;
  }
  s.people.push(person);
  return person;
}

export const night = s => s.clock >= DUSK;

export function weatherBlend(s) {
  if (s.weather === s.previousWeather) return 1;
  const t = Math.min(1, (s.elapsed - s.weatherSince) / 6);
  return t * t * (3 - 2 * t);
}

export const heroData = s => HEROES[s.hero.kind];
export const capacity = s => CAPACITY + s.buildings.filter(b => b.kind === 'house').length * 3;
export const idle = s => s.people.filter(p => p.kind === 'settler' && !p.job);
export const worker = (s, target) => s.people.find(p => p.job === target.id);
export const employedAt = (s, p) => s.buildings.find(b => b.id === p.job) || s.map.nodes.find(n => n.id === p.job);

export function announce(s, message, sound = 'confirm', seconds = 3) {
  s.message = message;
  s.messageTime = seconds;
  s.sounds.push(sound);
}

export function effect(s, kind, from, to, color, duration = 0.3) {
  s.effects.push({
    kind, x: from.x, y: from.y, endX: to.x, endY: to.y,
    color, duration, life: duration,
  });
}

export function heal(a, amount) {
  if (a.hp > 0) a.hp = Math.min(a.maxHp, a.hp + amount);
}
