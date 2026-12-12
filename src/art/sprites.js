import { actorFrame } from './sprites/actors.js';
import { buildingFrame } from './sprites/buildings.js';
import { painter } from './sprites/pixels.js';

const WIDTH = 64;
const HEIGHT = 72;
const FRAMES = 8;
const PIVOT_X = 32;
const PIVOT_Y = 54;

const actors = [
  'warden', 'ember', 'settler1', 'settler2', 'settler3', 'settler4',
  'visitor', 'guard', 'archer', 'wolf', 'wraith', 'brute', 'wood', 'stone', 'food', 'relic',
];
const buildings = [
  'fire1', 'fire2', 'fire3', 'farm', 'house', 'barracks', 'tower', 'grove', 'forge', 'shrine', 'altar',
];
export const spriteRows = [...actors, ...buildings];

// This is also the PNG template for artists. See docs/sprites.md.
export function createSpriteSheet() {
  const sheet = document.createElement('canvas');
  sheet.width = WIDTH * FRAMES;
  sheet.height = HEIGHT * spriteRows.length;
  const ctx = sheet.getContext('2d');
  const p = painter(ctx);
  spriteRows.forEach((name, row) => {
    const kind = name.replace(/\d$/, '');
    const number = Number(name.at(-1)) || 1;
    for (let frame = 0; frame < FRAMES; frame++) {
      ctx.setTransform(1, 0, 0, 1, frame * WIDTH + PIVOT_X, row * HEIGHT + PIVOT_Y);
      if (row < actors.length) actorFrame(p, kind, frame, number - 1);
      else buildingFrame(p, kind, frame, number);
    }
  });
  ctx.resetTransform();
  return sheet;
}

let sheet;
let flash;

export function setSpriteSheet(source) {
  if (source.width !== WIDTH * FRAMES || source.height !== HEIGHT * spriteRows.length) {
    throw new Error(`Expected a ${WIDTH * FRAMES} × ${HEIGHT * spriteRows.length} sprite sheet`);
  }
  sheet = source;
  flash = null;
}

function hitSheet() {
  if (!flash) {
    flash = document.createElement('canvas');
    flash.width = sheet.width;
    flash.height = HEIGHT * actors.length;
    const ctx = flash.getContext('2d');
    ctx.drawImage(sheet, 0, 0);
    ctx.globalCompositeOperation = 'source-atop';
    ctx.fillStyle = '#fff6dbbd';
    ctx.fillRect(0, 0, flash.width, flash.height);
  }
  return flash;
}

function sprite(ctx, name, frame, hit = false) {
  sheet ??= createSpriteSheet();
  ctx.drawImage(hit ? hitSheet() : sheet, frame * WIDTH, spriteRows.indexOf(name) * HEIGHT,
    WIDTH, HEIGHT, -PIVOT_X, -PIVOT_Y, WIDTH, HEIGHT);
}

export function drawActor(ctx, actor, time) {
  const { kind, variant = 0 } = actor;
  const name = kind === 'settler' ? 'settler' + (variant % 4 + 1) : kind;
  const t = time + variant * 0.19;
  let frame = Math.floor(t * 2.5) % 2;
  if (actor.moving) frame = 2 + Math.floor(t * 10) % 4;
  if (actor.attack > 0) frame = actor.attack > 0.15 ? 6 : 7;

  ctx.save();
  ctx.translate(Math.round(actor.x), Math.round(actor.y));
  const radius = kind === 'brute' ? 14 : kind === 'wolf' ? 10 : 7;
  const shade = '#100f12a0';
  ctx.fillStyle = shade;
  ctx.fillRect(2 - radius, -2, radius * 2 - 2, 1);
  ctx.fillRect(-radius, -1, radius * 2 + 3, 3);
  ctx.fillRect(3 - radius, 2, radius * 2 - 3, 1);
  if (actor.facing < 0) ctx.scale(-1, 1);
  sprite(ctx, name, frame, actor.hit > 0);
  if (actor.carrying) sprite(ctx, actor.carrying, frame);
  ctx.restore();
}

export function drawBuilding(ctx, building, time) {
  const { kind, level = 1 } = building;
  const name = kind === 'fire' ? 'fire' + level : kind;
  const fps = kind === 'fire' || kind === 'forge' ? 10 : 5;
  const frame = Math.floor(time * fps) % FRAMES;
  ctx.save();
  ctx.translate(Math.round(building.x), Math.round(building.y));
  sprite(ctx, name, frame);
  ctx.restore();
}
