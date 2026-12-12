import test from 'node:test';
import assert from 'node:assert/strict';
import { padState, stick } from '../src/input.js';
import { createGame, weatherBlend } from '../src/game/state.js';
import { assign, build, findWork, repair } from '../src/game/colony.js';
import { START } from '../src/game/data.js';
import { step } from '../src/game/simulation.js';
import { loadGame, saveGame } from '../src/storage.js';
import { Controller } from '../src/ui/controller.js';

const silent = { play() {}, setVolume() {} };

function storage(t) {
  const values = new Map();
  const previous = Object.getOwnPropertyDescriptor(globalThis, 'localStorage');
  Object.defineProperty(globalThis, 'localStorage', {
    configurable: true,
    value: { getItem: key => values.get(key), setItem: (key, value) => values.set(key, value) },
  });
  t.after(() => {
    if (previous) Object.defineProperty(globalThis, 'localStorage', previous);
    else delete globalThis.localStorage;
  });
  return values;
}

test('the stick filters drift, permits walking and caps diagonal speed', () => {
  assert.deepEqual(stick(0.1, -0.15), { x: 0, y: 0 });
  assert.ok(stick(0.4, 0).x > 0 && stick(0.4, 0).x < 1);
  const { x, y } = stick(1, -1);
  assert.ok(Math.abs(Math.hypot(x, y) - 1) < 0.00001);
  assert.deepEqual(padState(null).active, new Set());
  const pad = { buttons: [{ pressed: true }, { pressed: false }], axes: [0, -1] };
  assert.deepEqual(padState(pad), { active: new Set(['accept']), axes: { x: 0, y: -1 } });
});

test('a saved journey restores active jobs, the simulation clock and a single hearth', t => {
  storage(t);
  const s = createGame(42);
  build(s, 'fire', START);
  assign(s, findWork(s, 'relic'));
  for (let i = 0; i < 300 && !s.people[0].carrying; i++) step(s);
  assert.equal(s.people[0].carrying, 'relic');
  assert.ok(saveGame(s));
  const loaded = loadGame();
  assert.equal(loaded.hearth, loaded.buildings[0]);
  assert.equal(loaded.elapsed, s.elapsed);
  assert.deepEqual(loaded.people, s.people);
  assert.deepEqual(loaded.sounds, []);
  for (let i = 0; i < 600; i++) {
    step(s);
    step(loaded);
  }
  assert.equal(loaded.stock.relic, 1);
  assert.deepEqual(loaded.stock, s.stock);
  assert.deepEqual(loaded.people, s.people);
  loaded.hearth.hp = 5;
  repair(loaded);
  assert.equal(loaded.buildings[0].hp, 75);
});

test('backing out of replacement keeps the old valley and hero', t => {
  storage(t);
  saveGame(createGame(1337, 'warden'));
  const ui = new Controller(silent);
  for (const action of ['down', 'accept', 'right', 'accept']) ui.action(action);
  assert.equal(ui.panel, 'replace');
  ui.action('back');
  ui.action('accept');
  assert.equal(ui.panel, '');
  assert.equal(ui.game.seed, 1337);
  assert.equal(ui.game.hero.kind, 'warden');
});

test('loading resumes a weather fade and treats older saves as settled weather', t => {
  storage(t);
  const s = createGame(42);
  build(s, 'fire', START);
  s.nextWeather = 0;
  for (let i = 0; i < 91; i++) step(s);
  assert.ok(saveGame(s));
  const resumed = loadGame();
  assert.equal(resumed.previousWeather, 'clear');
  assert.equal(resumed.weather, 'rain');
  assert.equal(weatherBlend(resumed), weatherBlend(s));
  assert.ok(Math.abs(weatherBlend(resumed) - 0.5) < 1e-6);

  delete s.previousWeather;
  delete s.weatherSince;
  assert.ok(saveGame(s));
  const legacy = loadGame();
  assert.equal(legacy.previousWeather, 'rain');
  assert.equal(weatherBlend(legacy), 1);
  assert.equal(legacy.nextWeather, s.nextWeather);
});

test('a victorious settlement resumes in endless play and a loss closes the save', t => {
  storage(t);
  const s = createGame(42);
  build(s, 'fire', START);
  s.status = 'won';
  saveGame(s);
  assert.equal(loadGame().status, 'playing');
  assert.equal(loadGame().endless, true);
  s.status = 'lost';
  saveGame(s);
  assert.equal(loadGame(), null);
});

test('when storage fills up the player can resume without losing the settlement', t => {
  storage(t);
  const ui = new Controller(silent);
  ui.startFresh('warden', 42);
  ui.action('accept');
  globalThis.localStorage.setItem = () => { throw new Error('Storage full'); };
  ui.pause();
  ui.toTitle();
  assert.equal(ui.panel, 'discard');
  ui.action('accept');
  assert.equal(ui.panel, '');
  assert.ok(ui.game.hearth);
});

test('altar choice is explicit, defaults to leaving and cannot be repeated', t => {
  storage(t);
  const ui = new Controller(silent);
  ui.startFresh('warden', 42);
  ui.action('accept');
  const s = ui.game;
  Object.assign(s.hero, { x: s.altar.x, y: s.altar.y });
  ui.action('accept');
  assert.equal(ui.panel, 'altar');
  ui.action('accept');
  assert.equal(s.people.length, 4);
  for (const action of ['accept', 'down', 'accept']) ui.action(action);
  assert.equal(s.people.length, 3);
  assert.ok(s.sacrificed);
  ui.action('accept');
  assert.equal(ui.panel, '');
  assert.match(ui.errorText, /silent/);
});

test('the placement cursor stays on the map and backing out spends nothing', t => {
  storage(t);
  const ui = new Controller(silent);
  ui.startFresh('warden', 100001);
  const s = ui.game;
  Object.assign(s.hero, { x: 108, y: 60 });
  ui.action('accept');
  const stock = { ...s.stock };
  ui.action('build');
  ui.action('accept');
  assert.equal(ui.panel, 'place');
  for (let i = 0; i < 16; i++) ui.action('up');
  assert.equal(ui.cursor.y, 12);
  ui.action('back');
  assert.equal(ui.panel, 'build');
  assert.deepEqual(s.stock, stock);
});
