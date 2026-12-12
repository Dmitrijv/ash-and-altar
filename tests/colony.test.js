import test from 'node:test';
import assert from 'node:assert/strict';
import { assign, build, findWork, release, repair, research, sacrifice, siteError, suggestedSite, train } from '../src/game/colony.js';
import { defenseRange } from '../src/game/combat.js';
import { BUILDINGS, START, STEP, TILE } from '../src/game/data.js';
import { distance, land } from '../src/game/movement.js';
import { step } from '../src/game/simulation.js';
import { capacity, createGame, heroData, idle, worker } from '../src/game/state.js';

function settle(seed = 42, hero = 'warden', at = START) {
  const s = createGame(seed, hero);
  Object.assign(s.hero, at);
  assert.equal(build(s, 'fire', at), undefined);
  return s;
}

function advanceUntil(s, condition, limit = 20) {
  for (let i = 0; i < limit / STEP && !condition(); i++) step(s);
  assert.ok(condition(), 'Timed out before reaching expected state');
}

test('the last load of a relic occupies its site until it reaches the hearth', () => {
  const s = settle(100000);
  const chest = findWork(s, 'relic');
  assert.equal(assign(s, chest), undefined);
  assert.ok(assign(s, chest), 'Cannot send two workers to one node');
  const p = worker(s, chest);
  advanceUntil(s, () => p.carrying === 'relic');
  assert.equal(s.stock.relic, 0);
  assert.equal(chest.amount, 0);
  assert.equal(siteError(s, chest), 'Wait for delivery');
  assert.ok(release(s, p));
  advanceUntil(s, () => p.job === null);
  assert.equal(s.stock.relic, 1);
  assert.equal(siteError(s, chest), '');
  assert.equal(idle(s).length, s.people.length);
});

test('if a carrier falls the relic is recoverable, without duplication', () => {
  const s = settle(42);
  const chest = findWork(s, 'relic');
  assign(s, chest);
  const p = worker(s, chest);
  advanceUntil(s, () => p.carrying);
  p.hp = 0;
  step(s);
  assert.equal(chest.amount, 1);
  assert.equal(s.stock.relic, 0);
  assert.equal(assign(s, chest), undefined);
  advanceUntil(s, () => s.stock.relic === 1);
  assert.equal(chest.amount, 0);
});

test('a miner shuttles two loads and becomes idle on depletion', () => {
  const s = settle();
  const stone = findWork(s, 'stone');
  const before = s.stock.stone;
  assign(s, stone);
  const p = worker(s, stone);
  advanceUntil(s, () => s.stock.stone > before);
  assert.equal(s.stock.stone, before + 4);
  assert.equal(stone.amount, 4);
  assert.equal(p.job, stone.id);
  advanceUntil(s, () => p.job === null);
  assert.equal(s.stock.stone, before + 8);
  assert.equal(stone.amount, 0);
});

test('a rejected placement costs nothing, including water between dry corners', () => {
  const s = settle();
  const before = { ...s.stock };
  const site = suggestedSite(s);
  const i = Math.floor(site.y / TILE) * s.map.cols + Math.floor(site.x / TILE);
  s.map.tiles[i + 1] = 'water';
  assert.equal(build(s, 'farm', site), 'Find dry land');
  assert.equal(build(s, 'farm', START), 'Site occupied');
  assert.equal(build(s, 'farm', { x: 1200, y: 732 }), 'Too far from the hearth');
  assert.deepEqual(s.stock, before);
  assert.equal(s.buildings.length, 1);
});

test('construction suggests the only free site even near a distant shore', () => {
  const s = settle(100001, 'warden', { x: 108, y: 60 });
  const site = suggestedSite(s);
  assert.equal(siteError(s, site), '');
  assert.ok(distance(site, s.hearth) > 5 * TILE);
  assert.equal(build(s, 'house', site), undefined);
  assert.equal(capacity(s), 9);
});

test('each hero has a distinct building and a two-branch path to relic research', () => {
  for (const kind of ['warden', 'ember']) {
    const s = settle(9, kind);
    const site = suggestedSite(s);
    const { building } = heroData(s);
    assert.ok(build(s, building, site));
    assert.ok(build(s, kind === 'ember' ? 'grove' : 'forge', site));
    assert.ok(research(s, 1));
    assert.equal(research(s, 0), undefined);
    assert.ok(research(s, 0));
    const ore = findWork(s, 'stone');
    assign(s, ore);
    advanceUntil(s, () => !worker(s, ore));
    assert.equal(build(s, building, site), undefined);
    assert.equal(research(s, 1), undefined);
    assert.ok(research(s, 3));
    assert.equal(research(s, 2), undefined);
    assert.equal(research(s, 3), 'Need 1 more relic');
    assign(s, findWork(s, 'relic'));
    advanceUntil(s, () => s.stock.relic);
    assert.equal(research(s, 3), undefined);
    assert.equal(s.stock.relic, 0);
    assert.equal(defenseRange(s, 'farm'), 0);
    assert.equal(defenseRange(s, 'tower'), BUILDINGS.tower.range + (kind === 'ember' ? 40 : 0));
  }
});

test('the Old Altar takes one idle settler exactly once and unlocks the spire', () => {
  const s = settle();
  const site = suggestedSite(s);
  assert.ok(build(s, 'shrine', site));
  assert.ok(sacrifice(s));
  assign(s, findWork(s, 'stone'));
  const workerId = s.people[0].id;
  Object.assign(s.hero, { x: s.altar.x, y: s.altar.y });
  assert.equal(sacrifice(s), undefined);
  assert.ok(s.people.find(p => p.id === workerId));
  assert.ok(sacrifice(s));
  assert.equal(s.people.length, 3);
  assert.equal(s.losses, 1);
  advanceUntil(s, () => s.stock.stone >= 8);
  assert.equal(build(s, 'shrine', site), undefined);
});

test('troops can follow the hero and return to the fire without walking over water', () => {
  const s = settle();
  build(s, 'barracks', suggestedSite(s));
  train(s, 'guard');
  const guard = s.people[0];
  s.hero.x += 160;
  s.rally = true;
  advanceUntil(s, () => {
    assert.ok(land(s.map, guard.x, guard.y));
    return distance(guard, s.hero) < 44;
  });
  s.rally = false;
  advanceUntil(s, () => distance(guard, s.hearth) < 44);
  const costPaid = { ...s.stock };
  assert.equal(release(s, guard), undefined);
  assert.ok(idle(s).includes(guard));
  assert.deepEqual(costPaid, s.stock);
  assert.ok(repair(s));
  s.hearth.hp -= 80;
  assert.equal(repair(s), undefined);
  assert.equal(s.hearth.hp, s.hearth.maxHp - 10);
});
