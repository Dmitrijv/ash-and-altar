// Run with Node against the browser reference (9692f48). For a divergence,
// pass an inclusive tick interval, then regenerate without args after debugging.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { generateMap } from '../src/art/terrain/map.js';
import { assign, build, findWork, train } from '../src/game/colony.js';
import { cast } from '../src/game/combat.js';
import { START, TILE, UNITS } from '../src/game/data.js';
import { distance, nearest } from '../src/game/movement.js';
import { step } from '../src/game/simulation.js';
import { createGame, heroData } from '../src/game/state.js';
import { saveGame } from '../src/storage.js';

const directory = new URL('../godot/tests/sim/fixtures/', import.meta.url);
const [from, to] = process.argv.slice(2).map(Number);
mkdirSync(directory, { recursive: true });

function write(file, value) {
  writeFileSync(new URL(file + '.json', directory), JSON.stringify(value) + '\n');
}

function browserSave(s, file) {
  globalThis.localStorage = { setItem: (key, text) => {
    assert.equal(key, 'ash-altar.run.v1');
    write(file, JSON.parse(text));
  } };
  assert.ok(saveGame(s));
  delete globalThis.localStorage;
}

function mapHash(seed) {
  const { tiles, nodes } = generateMap(seed);
  const lines = nodes.map(n => [n.id, n.x, n.y, n.kind, n.amount].join(','));
  return createHash('sha256').update(tiles.join('') + lines.join('\n')).digest('hex');
}

const seeds = [...Array(50).keys(), 2026, 100000, 100001, 471064];
write('maps', seeds.map(seed => [seed, mapHash(seed)]));

// Mirror tests/survival.test.js *only* on the JS side. Godot must follow the
// original movement and commands even if its own simulation has diverged.
function defend(s, issue) {
  const h = s.hero;
  const target = nearest(h, s.enemies, 170);
  if (!h.power && target) {
    const shouldCast = h.kind === 'warden'
      ? [h, ...s.people].some(p => p.maxHp - p.hp > 15)
      : distance(h, target) < 80;
    if (shouldCast) issue('cast');
  }
  const goal = target || s.hearth;
  const d = distance(h, goal);
  if (d > (target ? heroData(s).range * 0.8 : 10)) return { x: (goal.x - h.x) / d, y: (goal.y - h.y) / d };
}

function trace(name, seed, hero, ticks) {
  const s = createGame(seed, hero);
  const initial = new Map(s.map.nodes.map(n => [n.id, n.amount]));
  const frames = {};
  const checkpoints = {};
  const relic = name === 'relic';
  if (relic) browserSave(s, 'fresh');
  let mining = !relic;
  for (let tick = 1; tick <= ticks; tick++) {
    const commands = [];
    function issue(command, kind, dx = 0, dy = 0) {
      if (command === 'build') {
        const pos = { x: START.x + dx * TILE, y: START.y + dy * TILE };
        commands.push([command, kind, pos]);
        assert.equal(build(s, kind, pos), undefined);
      } else if (command === 'assign') {
        const node = findWork(s, kind);
        commands.push([command, kind, node.id]);
        assert.equal(assign(s, node), undefined);
      } else if (command === 'train') {
        commands.push([command, kind]);
        assert.equal(train(s, kind), undefined);
      } else {
        commands.push([command]);
        assert.equal(cast(s), undefined);
      }
    }

    if (tick === 1) {
      issue('build', 'fire');
      if (relic) issue('assign', 'relic');
      else {
        issue('build', 'farm', 0, 2);
        issue('assign', 'farm');
        issue('assign', 'stone');
        issue('build', 'tower', -2);
        issue('build', 'barracks', 0, -2);
        issue('train', 'archer');
      }
    }
    if (mining && s.stock.stone >= UNITS.guard.cost.stone) {
      issue('train', 'guard');
      mining = false;
    }
    const move = !relic && !mining ? defend(s, issue) : undefined;
    const { day, weather } = s;
    const enemies = s.enemies.length;
    const cargo = s.people.map(p => p.carrying).join();
    step(s, move);
    if (move || commands.length || s.sounds.length) {
      frames[tick] = { commands, move, sounds: s.sounds.splice(0) };
    }
    if (relic && tick === 155) browserSave(s, 'pickup');
    if (commands.length || tick === ticks || (tick >= from && tick <= to)
        || day !== s.day || weather !== s.weather || enemies < s.enemies.length
        || cargo !== s.people.map(p => p.carrying).join()) {
      const { map, hearth, ...state } = structuredClone(s);
      state.amounts = Object.fromEntries(map.nodes.filter(n => n.amount !== initial.get(n.id)).map(n => [n.id, n.amount]));
      checkpoints[tick] = state;
    }
  }
  if (relic) {
    assert.equal(checkpoints[155].people[0].carrying, 'relic');
    assert.equal(checkpoints[275].stock.relic, 1);
    assert.equal(s.weather, 'rain');
  } else {
    assert.equal(checkpoints[3751].day, 2);
    assert.equal(s.status, 'won');
    assert.equal(s.rng, hero === 'warden' ? 1886291818 : 4050016763);
  }
  write(name, { seed, hero, ticks, frames, checkpoints });
}

trace('relic', 42, 'warden', 900);
trace('warden', 42, 'warden', 11253);
trace('ember', 2026, 'ember', 11253);
