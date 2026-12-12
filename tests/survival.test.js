import assert from 'node:assert/strict';
import test from 'node:test';
import { assign, build, findWork, train, welcome } from '../src/game/colony.js';
import { cast } from '../src/game/combat.js';
import { CYCLE, MEAL, NIGHTS, START, STEP, TILE, UNITS } from '../src/game/data.js';
import { distance, nearest } from '../src/game/movement.js';
import { step } from '../src/game/simulation.js';
import { actor, addSettler, capacity, createGame, heroData, night, weatherBlend } from '../src/game/state.js';

function advance(s, seconds) {
  for (let i = 0; i < Math.ceil(seconds / STEP); i++) step(s);
}

function place(s, kind, dx = 0, dy = 0) {
  const pos = { x: START.x + dx * TILE, y: START.y + dy * TILE };
  assert.equal(build(s, kind, pos), undefined);
}

test('scouting before settlement spends neither food nor daylight', () => {
  const s = createGame(42);
  const food = s.stock.food;
  advance(s, CYCLE);
  assert.equal(s.elapsed, 0);
  assert.equal(s.day, 1);
  assert.equal(s.stock.food, food);
  assert.ok(s.people.every(p => p.hunger === 0));
  assert.equal(s.enemies.length, 0);
  assert.equal(s.visitor, null);
});

test('weather eases in and out over six seconds, then holds for at least thirty', () => {
  const s = createGame(42);
  place(s, 'fire');
  assert.equal(weatherBlend(s), 1);
  for (const kind of ['rain', 'clear', 'storm', 'clear', 'snow', 'clear']) {
    const from = s.weather;
    s.nextWeather = s.elapsed;
    step(s);
    assert.equal(s.previousWeather, from);
    assert.equal(s.weather, kind);
    assert.equal(weatherBlend(s), 0);
    assert.ok(s.nextWeather >= s.elapsed + 36 && s.nextWeather <= s.elapsed + 60);
    advance(s, 1.5);
    assert.ok(weatherBlend(s) > 0 && weatherBlend(s) < 0.25);
    advance(s, 3);
    assert.ok(weatherBlend(s) > 0.75 && weatherBlend(s) < 1);
    assert.ok(!s.sounds.includes('thunder'));
    advance(s, 1.5 + STEP);
    assert.equal(weatherBlend(s), 1);
    s.sounds.length = 0;
  }
});

test('settlers and soldiers survive one missed meal but starve after two', () => {
  const s = createGame(1000);
  place(s, 'fire');
  place(s, 'barracks', 0, -2);
  assert.equal(train(s, 'guard'), undefined);
  s.stock.food = 0;
  const population = s.people.length;
  advance(s, MEAL + STEP);
  assert.equal(s.people.length, population);
  assert.equal(s.status, 'playing');
  advance(s, MEAL);
  assert.equal(s.people.length, 0);
  assert.equal(s.losses, population);
  assert.equal(s.status, 'lost');
});

test('an unopposed hit on a failing hearth ends the run even with survivors', () => {
  const s = createGame(42);
  place(s, 'fire');
  for (const ally of [s.hero, ...s.people]) ally.x += 6 * TILE;
  s.hearth.hp = 1;
  s.enemies.push(actor('wolf', START, UNITS.wolf.health));
  step(s);
  assert.equal(s.hearth.hp, 0);
  assert.ok(s.hero.hp && s.people.length);
  assert.equal(s.status, 'lost');
});

test('travelers can join or be turned away, and a full settlement blocks acceptance', () => {
  const s = createGame(42);
  place(s, 'fire');
  advance(s, s.nextVisitor + 6);
  assert.ok(s.visitor?.waiting);
  const before = s.people.length;
  assert.equal(welcome(s, true), undefined);
  assert.equal(s.people.length, before + 1);
  assert.equal(s.visitor, null);
  assert.ok(s.nextVisitor > s.elapsed);

  const limit = capacity(s);
  for (let i = s.people.length; i < limit; i++) addSettler(s, START);
  s.nextVisitor = s.elapsed;
  advance(s, 6);
  const visitor = s.visitor;
  assert.ok(visitor?.waiting);
  assert.ok(welcome(s, true));
  assert.equal(s.visitor, visitor);
  assert.equal(welcome(s, false), undefined);
  assert.equal(s.visitor, null);
  assert.equal(s.people.length, limit);
});

test('hero powers affect nearby troops and buildings, then require a cooldown', () => {
  for (const hero of ['warden', 'ember']) {
    const s = createGame(42, hero);
    place(s, 'fire');
    place(s, 'farm', 0, 2);
    place(s, 'tower', -2, 0);
    place(s, 'barracks', 0, -2);
    assert.equal(train(s, 'archer'), undefined);
    const archer = s.people.find(p => p.kind === 'archer');
    archer.hp = 1;
    const wolf = actor('wolf', START, UNITS.wolf.health);
    s.enemies.push(wolf);

    assert.equal(cast(s), undefined);
    if (hero === 'warden') {
      assert.ok(archer.hp > 1);
      assert.ok(s.buildings.find(b => b.kind === 'farm').boost > 0);
    } else {
      assert.ok(archer.boost > 0);
      assert.ok(s.buildings.find(b => b.kind === 'tower').boost > 0);
      assert.ok(wolf.hp < wolf.maxHp);
    }
    assert.ok(cast(s));
  }
});

// Pursue nearby threats until in attack range, then return to the fire.
function defend(s) {
  const h = s.hero;
  const target = nearest(h, s.enemies, 170);
  if (!h.power && target) {
    const castNow = h.kind === 'warden'
      ? [h, ...s.people].some(p => p.maxHp - p.hp > 15)
      : distance(h, target) < 80;
    if (castNow) assert.equal(cast(s), undefined);
  }
  const goal = target || s.hearth;
  const d = distance(h, goal);
  const stop = target ? heroData(s).range * 0.8 : 10;
  if (d <= stop) return step(s);
  step(s, { x: (goal.x - h.x) / d, y: (goal.y - h.y) / d });
}

for (const [hero, seed] of [['warden', 42], ['ember', 2026]]) {
  test(hero + ' can defend the settlement through all three nights', () => {
    const s = createGame(seed, hero);
    place(s, 'fire');
    place(s, 'farm', 0, 2);
    assert.equal(assign(s, findWork(s, 'farm')), undefined);
    assert.equal(assign(s, findWork(s, 'stone')), undefined);
    place(s, 'tower', -2, 0);
    place(s, 'barracks', 0, -2);
    assert.equal(train(s, 'archer'), undefined);
    // Let the miner deliver enough stone for a guard before the first meal.
    for (let i = 0; i < MEAL / STEP && s.stock.stone < UNITS.guard.cost.stone; i++) step(s);
    assert.equal(train(s, 'guard'), undefined);

    const weather = new Set();
    const raids = new Set();
    const soldiers = new Set();
    let daytimeAttack = false;
    let boss = false;
    const limit = (NIGHTS + 1) * CYCLE / STEP;
    for (let i = 0; i < limit && s.status === 'playing'; i++) {
      const previous = s.enemies.length;
      defend(s);
      weather.add(s.weather);
      for (const p of s.people) if (p.attack > 0) soldiers.add(p.kind);
      if (s.enemies.length <= previous) continue;
      if (night(s)) raids.add(s.day);
      else daytimeAttack = true;
      if (s.enemies.some(e => e.kind === 'brute')) boss = true;
    }

    assert.equal(s.status, 'won');
    assert.ok(s.day > NIGHTS && !night(s));
    assert.equal(s.hearth.level, 3);
    assert.equal(raids.size, NIGHTS);
    assert.ok(daytimeAttack, 'daytime raid');
    assert.ok(boss, 'final boss');
    assert.equal(s.enemies.length, 0);
    assert.deepEqual(soldiers, new Set(['guard', 'archer']));
    for (const kind of ['clear', 'rain', 'storm', 'snow']) assert.ok(weather.has(kind), kind);
  });
}
