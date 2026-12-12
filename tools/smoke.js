import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdir, readFile } from 'node:fs/promises';
import { chromium } from 'playwright-core';
import { serve } from './server.js';

const A = 0, B = 1, X = 2, Y = 3, LB = 4, RB = 5, RT = 7, View = 8, Menu = 9;
const Up = 12, Down = 13, Right = 15;
const packaged = process.argv.includes('--packaged');

// Drive only browser APIs. The application uses its regular input, loop and save path.
function harness() {
  if (location.pathname === '/artist.html') return;
  const pad = {
    index: 0, mapping: 'standard', axes: [0, 0],
    buttons: Array.from({ length: 17 }, () => ({ pressed: false })),
  };
  window.controller = pad;
  navigator.getGamepads = () => window.connected ? [pad] : [];
  const labels = [];
  const paint = CanvasRenderingContext2D.prototype.fillText;
  CanvasRenderingContext2D.prototype.fillText = function (label, ...rest) {
    labels.push(String(label));
    paint.call(this, label, ...rest);
  };
  // No real-time sleeps or changes to simulation speed. Advance frames on demand.
  let pending;
  let now = 0;
  window.requestAnimationFrame = callback => {
    pending = callback;
    window.ready = true;
    if (!now) now = performance.now();
    return 1;
  };
  window.tick = (count = 1, interval = 40) => {
    for (let i = 0; i < count; i++) {
      labels.length = 0;
      now += interval;
      pending(now);
    }
    return labels;
  };
}

async function run(browser, url) {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  if (packaged) {
    await page.context().setOffline(true);
    page.on('request', request => {
      if (!request.isNavigationRequest() && !request.url().startsWith('data:')) errors.push(request.url());
    });
  }
  await page.addInitScript(harness);
  await page.goto(url + '?seed=471064');
  const ready = () => page.waitForFunction(() => window.ready, null, { polling: 50, timeout: 5000 });
  await ready();
  if (packaged) {
    const notices = await page.locator('#font-licenses').textContent();
    assert.match(notices, /Cinzel Project Authors/);
    assert.match(notices, /Soft Type Project Authors/);
  }
  const labels = () => page.evaluate(() => window.tick());
  const shot = async (name, label) => {
    const actual = await labels();
    if (label) assert.ok(actual.includes(label), 'Missing ' + label + ' in ' + actual.join(' | '));
    await page.screenshot({ path: 'output/' + name + '.png' });
  };
  const button = async (...buttons) => page.evaluate(list => {
    window.connected = true;
    for (const index of list) {
      window.controller.buttons[index].pressed = true;
      window.tick();
      window.controller.buttons[index].pressed = false;
      window.tick();
    }
  }, buttons);
  const save = () => page.evaluate(() => JSON.parse(localStorage.getItem('ash-altar.run.v1')));

  await shot('title', 'New Journey');
  await button(Up, A, Down, Down, Down, A);
  await shot('settings', 'Shapes');
  await button(B);
  await button(Down, A, RB, RB);
  await shot('controls', 'Combat');
  await button(B, A, Right);
  await shot('heroes', 'The Ember');
  await button(A);
  assert.equal((await save()).hero.kind, 'ember');
  assert.equal((await save()).seed, 471064);
  await shot('scouting', 'Light the hearth');
  await button(A, X);
  await shot('construction', 'Construction');
  await button(A, Up, Down);
  await shot('site', 'Place');
  await button(A);
  await shot('plantation', 'Assign a farmer');
  await button(A, X, Down, A, A); // Staff the plantation and build a watchtower
  await button(LB, Down, Down, A); // Mine stone
  await button(LB, RB, RB);
  await shot('research', 'Fire craft');
  await button(A, RB);
  await shot('valley', 'The Valley');
  await button(B, Y, Menu);
  await shot('pause', 'Journey paused');
  const settled = await save();
  assert.deepEqual(settled.buildings.map(b => b.kind), ['fire', 'farm', 'tower']);
  assert.equal(settled.people.filter(p => p.job).length, 2);
  assert.deepEqual(settled.tech, [0]);
  assert.ok(settled.hero.power > 0);
  await page.evaluate(() => window.tick(50, 100));
  await button(Menu);
  await page.evaluate(() => {
    window.controller.axes = [-0.75, 0.1];
    window.tick(3, 100);
    window.controller.axes = [0, 0];
    window.connected = false;
  });
  await shot('disconnect', 'Journey paused');
  const stopped = await save();
  assert.ok(stopped.hero.x < settled.hero.x);
  assert.ok(stopped.elapsed - settled.elapsed < 0.6, 'The paused game advanced');

  await page.reload();
  await ready();
  await shot('continue', 'Continue');
  await button(A);
  await shot('resumed', 'The Ember');
  assert.ok((await labels()).includes('L1'), 'Controller prompt choice did not persist');
  await page.evaluate(() => window.tick(245, 100));
  await shot('arrival', 'Welcome in');
  await button(A);
  await page.evaluate(() => window.tick(130, 100));
  await shot('rain', 'Day 1   /   Rain');
  await button(Menu);
  const fed = await save();
  assert.equal(fed.people.length, 5);
  assert.ok(fed.stock.stone > 0 && fed.stock.food > 0);
  await button(Menu);
  await button(X, Down, Down, A, A); // Barracks
  await button(LB, Down, Down, Down, Down, Down, A, Down, A); // Train an archer
  await button(RT);
  await shot('rally', 'Send home');
  await button(RT, LB, Down, A, LB, Down, Down, A); // Mine and chop
  await button(View);
  await page.evaluate(() => window.tick(170, 100));
  // The next visitor may take longer on valleys with a lake in the way.
  for (let i = 0; i < 80 && !(await labels()).includes('Welcome in'); i++) {
    await page.evaluate(() => window.tick(2, 100));
  }
  await shot('visitor', 'Turn away');
  await button(Down, A);
  await button(X, Down, A, A);
  await page.evaluate(() => window.tick(95, 100));
  assert.ok((await labels()).some(s => s.startsWith('Night 1')));
  await shot('night');
  await button(Menu);
  const atNight = await save();
  assert.ok(atNight.kills + atNight.enemies.length >= 3);
  assert.equal(atNight.visitor, null);
  assert.ok(atNight.people.some(p => p.kind === 'archer'));
  if (process.argv.includes('--full')) {
    await button(Menu);
    await button(LB, Down, A, LB, Down, Down, A);
    let snowFrames = 0;
    let forged = false;
    for (let i = 0; i < 175; i++) {
      const current = await page.evaluate(() => window.tick(10, 100));
      if (current.includes('A new dawn') || current.includes('Ashes remain')) break;
      if (current.includes('Welcome in')) await button(Down, A);
      if (current.includes('Overfire') && current.some(s => s.startsWith('Defend the hearth'))) await button(Y);
      // Capture settled snowfall after the six-second fade at double speed.
      if (current.some(s => s.endsWith('Snow')) && ++snowFrames === 5) await shot('snow');
      if (!forged && current.some(s => s.startsWith('Day 2   /'))) {
        await button(X, Down, Down, Down, Down, A, A);
        await shot('forge', 'Sun Forge built');
        forged = true;
      }
    }
    await shot('outcome', 'A new dawn');
    assert.ok(snowFrames >= 5 && forged);
    await button(A, Menu);
    const endless = await save();
    assert.ok(endless.endless && endless.day === 4 && endless.status === 'playing');
    console.log('Survived three nights and continued into day four.');
  }
  await page.keyboard.press('ArrowDown');
  await page.keyboard.press('Enter');
  await shot('guide', 'Found a settlement');
  await page.keyboard.press('Escape');
  await page.keyboard.press('ArrowUp');
  await page.keyboard.press('Enter');
  await shot('saved', 'Continue');
  const storage = () => page.evaluate(() => ({ ...localStorage }));
  const before = await storage();
  await button(Up, A, Up, Up);
  await shot('export', 'Download JSON');
  const [download] = await Promise.all([page.waitForEvent('download'), button(A)]);
  assert.equal(download.suggestedFilename(), 'ash-altar-471064.json');
  await download.saveAs('output/browser-journey.json');
  assert.deepEqual(JSON.parse(await readFile('output/browser-journey.json', 'utf8')), {
    version: 1,
    run: JSON.parse(before['ash-altar.run.v1']),
    settings: JSON.parse(before['ash-altar.settings.v1']),
  });
  assert.deepEqual(await storage(), before, 'Export changed browser storage');
  if (!packaged) {
    await page.goto(url + 'artist.html');
    await page.getByText('Save sheet').first().waitFor();
    await page.screenshot({ path: 'output/workshop.png' });
  }
  assert.deepEqual(errors, []);
  console.log('Passed with', process.env.BROWSER || 'chrome', browser.version());
}

await mkdir('output', { recursive: true });
const browser = await chromium.launch({ channel: process.env.BROWSER || 'chrome' });
const server = packaged ? null : serve(0);
try {
  if (server) await once(server, 'listening');
  const url = packaged ? new URL('../output/Ash-and-Altar.html', import.meta.url).href
    : 'http://127.0.0.1:' + server.address().port + '/';
  await run(browser, url);
} finally {
  server?.close();
  await browser.close();
}
