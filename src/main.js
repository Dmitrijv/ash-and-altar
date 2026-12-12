import { createAudio } from './audio.js';
import { createWorld } from './art/world.js';
import { setTerrainSheet } from './art/terrain.js';
import { setSpriteSheet } from './art/sprites.js';
import { STEP } from './game/data.js';
import { distance } from './game/movement.js';
import { night, weatherBlend } from './game/state.js';
import { step } from './game/simulation.js';
import { createInput } from './input.js';
import { Controller } from './ui/controller.js';
import { nearby } from './ui/menus.js';
import { landscape, select, title } from './ui/title.js';
import { panels } from './ui/panels.js';
import { hud, notice } from './ui/hud.js';
import { coral } from './ui/paint.js';

const world = createWorld(document.querySelector('#world').getContext('2d'));
const canvas = document.querySelector('#interface');
const c = canvas.getContext('2d');
const audio = createAudio();
const seed = new URLSearchParams(location.search).get('seed');
const ui = new Controller(audio, /^\d{1,9}$/.test(seed) ? Number(seed) : null);

// The standalone build embeds only the sheets present when it was made.
const images = import.meta.images ?? {
  title: 'assets/title.png', heroes: 'assets/heroes.png',
  sprites: 'assets/sprites.png', terrain: 'assets/terrain.png',
};

async function optionalArt(name, setSheet) {
  if (!images[name]) return;
  try {
    const response = await fetch(images[name]);
    if (!response.ok || response.status === 204) return;
    setSheet(await createImageBitmap(await response.blob()));
  } catch (error) {
    console.warn('Using default ' + name + ' art.', error);
  }
}

const background = new Image();
background.src = images.title;
const heroes = new Image();
heroes.src = images.heroes;
await Promise.all([
  background.decode(), heroes.decode(), document.fonts.load('800 120px Cinzel'),
  document.fonts.load('700 36px Cinzel'), document.fonts.load('28px Jersey'),
  optionalArt('sprites', setSpriteSheet), optionalArt('terrain', setTerrainSheet),
]);

const poll = createInput(ui, canvas);
window.addEventListener('pagehide', () => ui.persist());

let elapsed = 0;
let last = performance.now();
let remainder = 0;
let lastSave = 0;

function advance(dt) {
  const s = ui.game;
  remainder += dt * ui.speed;
  while (remainder >= STEP) {
    remainder -= STEP;
    step(s, ui.move);
    if (s.status !== 'playing') {
      ui.open(s.status);
      break;
    }
    if (s.visitor?.waiting && !s.visitor.met) {
      s.visitor.met = true;
      ui.open('visitor');
      break;
    }
  }
  if (ui.panel) remainder = 0;
  if (elapsed - lastSave > 6) {
    ui.persist();
    lastSave = elapsed;
  }
}

function frame(now) {
  const dt = Math.min(0.1, (now - last) / 1000);
  last = now;
  elapsed += dt;
  ui.errorTime = Math.max(0, ui.errorTime - dt);
  poll(now);
  if (!ui.panel) advance(dt);
  const s = ui.game;
  ui.targets = [];
  c.clearRect(0, 0, canvas.width, canvas.height);
  if (s) {
    const context = !ui.panel ? nearby(s) : null;
    world(ui, context, elapsed);
    if (!ui.panel || ui.panel === 'place') hud(c, ui, context, heroes);
    else panels(c, ui, elapsed);
    for (const sound of s.sounds) audio.play(sound);
    s.sounds.length = 0;
  } else {
    landscape(c, background, elapsed);
    if (ui.panel === 'title') title(c, ui, elapsed);
    else if (ui.panel === 'select') select(c, ui, heroes);
    else panels(c, ui, elapsed);
  }
  if (ui.errorTime) notice(c, ui.errorText, 576, coral);
  audio.update({
    screen: !s ? 'title' : s.status !== 'playing' ? s.status : ui.panel ? 'pause' : 'game',
    weather: s?.weather || 'clear', previousWeather: s?.previousWeather || 'clear',
    weatherBlend: s ? weatherBlend(s) : 1, night: s ? night(s) : false,
    nearFire: !s || Boolean(s.hearth && distance(s.hero, s.hearth) < 110),
  });
  requestAnimationFrame(frame);
}

requestAnimationFrame(frame);
