import { CYCLE, DUSK, MEAL, NIGHTS, STEP } from './data.js';
import { feedAndWork, returnCargo } from './colony.js';
import { fight, moveHero, spawnRaid } from './combat.js';
import { actor, announce, effect, heal, night, random, weatherBlend } from './state.js';
import { land, walk } from './movement.js';

const seasons = ['rain', 'clear', 'storm', 'clear', 'snow', 'clear'];
const forecasts = {
  clear: 'The clouds part', rain: 'Rain quickens the harvest',
  storm: 'Thunder rolls over the valley', snow: 'Snow falls on the pines',
};

function updateWeather(s) {
  if (s.elapsed >= s.nextWeather) {
    s.previousWeather = s.weather;
    s.weatherSince = s.elapsed;
    s.weather = seasons[s.front++ % seasons.length];
    s.nextWeather = s.elapsed + 36 + Math.floor(random(s) * 25);
    announce(s, forecasts[s.weather], 'move');
  }
  if (s.weather === 'storm' && weatherBlend(s) === 1 && random(s) < STEP / 6) {
    s.lightning = 0.32;
    s.sounds.push('thunder');
  }
  s.lightning = Math.max(0, s.lightning - STEP);
}

function startDay(s) {
  s.day++;
  s.clock = 0;
  const fire = s.hearth;
  if (fire.level < 3) {
    fire.level++;
    fire.maxHp += 45;
    heal(fire, 70);
    effect(s, 'ring', fire, fire, '#ffe599', 1);
  }
  announce(s, 'Dawn  ·  Day ' + s.day + '  ·  Hearth level ' + fire.level, 'dawn', 4);
}

function schedule(s) {
  if (!s.clock) {
    s.waves = [
      { time: DUSK, count: 2 + s.day },
      { time: DUSK + 18, count: 1 + s.day * 2, boss: s.day >= NIGHTS },
    ];
    if (random(s) < 0.62 || s.day === 2) {
      s.waves.unshift({ time: 37 + random(s) * 24, count: Math.min(4, s.day + 1) });
    }
  }
  s.clock += STEP;
  s.elapsed += STEP;
  if (s.clock >= CYCLE) startDay(s);
  if (s.clock >= DUSK - 10 && s.clock - STEP < DUSK - 10) {
    announce(s, 'Dusk in 10 seconds. Guard the hearth!', 'dusk', 4);
  }
  if (s.waves.length && s.clock >= s.waves[0].time) {
    const wave = s.waves.shift();
    spawnRaid(s, wave.count, wave.boss);
  }
  if (s.day === 2 && s.clock >= 10 && s.clock - STEP < 10) {
    if (random(s) < 0.5) {
      s.stock.wood += 6;
      announce(s, 'A fallen cedar yields 6 timber', 'gather', 4);
    } else {
      s.stock.food += 5;
      announce(s, 'Wild honey found  ·  5 food', 'gather', 4);
    }
  }
}

function travelers(s) {
  if (!s.visitor && !night(s) && s.clock >= 5 && s.elapsed >= s.nextVisitor) {
    let pos = s.hearth;
    for (let j = 0; j < 12; j++) {
      const angle = random(s) * 2 * Math.PI;
      const x = s.hearth.x + Math.cos(angle) * 125;
      const y = s.hearth.y + Math.sin(angle) * 125;
      if (land(s.map, x, y)) {
        pos = { x, y };
        break;
      }
    }
    s.visitor = actor('visitor', pos, 1);
    announce(s, 'A traveler seeks shelter', 'arrival');
  }
  if (s.visitor && !s.visitor.waiting) {
    s.visitor.waiting = walk(s.map, s.visitor, s.hearth, 34 * STEP, 28);
  }
}

function checkOutcome(s) {
  for (const p of s.people) {
    if (p.hp) continue;
    returnCargo(s, p);
    s.losses++;
    announce(s, p.name + (p.hunger >= 2 * MEAL ? ' died of hunger' : ' fell in battle'), 'hurt');
  }
  s.people = s.people.filter(p => p.hp);
  if (!s.hearth.hp || !s.hero.hp || !s.people.length) {
    s.status = 'lost';
    s.sounds.push('lose');
  } else if (s.day > NIGHTS && !s.endless && !s.enemies.length) {
    s.status = 'won';
    s.sounds.push('win');
  }
}

// Only this fixed step advances time. Menus suspend it, even during raids.
export function step(s, input = { x: 0, y: 0 }) {
  if (s.status !== 'playing') return;
  s.messageTime = Math.max(0, s.messageTime - STEP);
  for (const fx of s.effects) fx.life -= STEP;
  s.effects = s.effects.filter(fx => fx.life > 0);
  for (const a of [s.hero, ...s.people, ...s.buildings, ...s.enemies]) {
    a.hit = Math.max(0, (a.hit || 0) - STEP);
    a.attack = Math.max(0, (a.attack || 0) - STEP);
    a.cooldown = Math.max(0, a.cooldown - STEP);
    a.boost = Math.max(0, a.boost - STEP);
  }
  moveHero(s, input, STEP);
  for (const p of s.people) feedAndWork(s, p, STEP);
  if (!s.hearth) return;
  schedule(s);
  updateWeather(s);
  travelers(s);
  fight(s, STEP);
  checkOutcome(s);
}
