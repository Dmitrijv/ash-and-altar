import { makeGround, animateGround } from './terrain/ground.js';
import { createTerrainSheet, frames } from './terrain/nodes.js';
import { brush, surface } from './terrain/pixels.js';
import { randomStream } from './terrain/map.js';

export { generateMap } from './terrain/map.js';
export { createTerrainSheet };

let sheet;
let shadows;

export function setTerrainSheet(source) {
  if (source.width !== 512 || source.height !== 320) {
    throw new Error('Expected a 512 × 320 terrain sheet.');
  }
  sheet = source;
  shadows = Array.from({ length: 32 }, (_, frame) => makeShadow(frame));
}

function drawCell(ctx, frame, x, y) {
  const sx = (frame % 8) * 64;
  const sy = Math.floor(frame / 8) * 80;
  ctx.drawImage(sheet, sx, sy, 64, 80, x - 32, y - 70, 64, 80);
}

// Project each silhouette once, including any artist-supplied replacement.
function makeShadow(frame) {
  const ctx = surface(96, 40);
  ctx.setTransform(1, 0, -0.46, -0.32, 32, 12);
  drawCell(ctx, frame, 0, 0);
  ctx.resetTransform();
  ctx.globalCompositeOperation = 'source-in';
  ctx.fillStyle = '#1624464a';
  ctx.fillRect(0, 0, 96, 40);
  ctx.globalCompositeOperation = 'source-over';
  const { oval } = brush(ctx);
  oval('#16244636', 34, 13, 14, 6);
  oval('#17283840', 32, 12, 9, 4);
  return ctx.canvas;
}

export function createTerrain(map) {
  const ground = makeGround(map);
  if (!sheet) setTerrainSheet(createTerrainSheet());
  const variants = new Map();
  for (const { id, x, y, kind } of map.nodes) {
    const random = randomStream(map.seed ^ (x * 5413 + y * 95713));
    const [first, last] = frames[kind];
    const frame = first + Math.floor(random() * (last - first + 1));
    const dx = Math.floor(random() * 9) - 4;
    const dy = Math.floor(random() * 5) - 2;
    variants.set(id, { frame, dx, dy });
  }

  function drawGround(ctx, left, top, time) {
    // Dense forest beyond the playable edge leaves space for the HUD.
    const w = ground.image.width;
    const h = ground.image.height;
    if (left < 0 || top < 0 || left + 640 > w || top + 360 > h) {
      ctx.fillStyle = '#132732';
      ctx.fillRect(left, top, 640, 360);
      for (let y = Math.floor(top / 16) * 16; y < top + 422; y += 16) {
        for (let x = Math.floor(left / 22) * 22; x < left + 674; x += 22) {
          if (x >= 0 && x < w && y >= 0 && y < h) continue;
          const n = Math.abs(x * 13 + y * 31);
          drawCell(ctx, n % 11, x + n % 13, y + n % 7);
        }
      }
      ctx.fillStyle = '#09182cc4';
      ctx.fillRect(left, top, 640, 360);
    }
    ctx.drawImage(ground.image, 0, 0);
    animateGround(ctx, ground.motes, left, top, time);
    for (const { id, x, y, amount } of map.nodes) {
      if (amount <= 0 || x < left - 68 || x > left + 676 || y < top - 30 || y > top + 374) continue;
      const { frame, dx, dy } = variants.get(id);
      ctx.drawImage(shadows[frame], x + dx - 32, y + dy - 12);
    }
  }

  function drawNode(ctx, node, time) {
    const { frame, dx, dy } = variants.get(node.id);
    const x = node.x + dx;
    const y = node.y + dy;
    drawCell(ctx, frame, x, y);
    if (node.kind !== 'relic') return;
    const { rect } = brush(ctx);
    for (let i = 0; i < 3; i++) {
      const t = (time * 9 + i * 7) % 21;
      const px = x + Math.sin(t * 0.3 + i) * 9;
      rect('#fff8ad', px, y - 11 - t);
      if (t > 7 && t < 11) {
        rect('#fff19b', px - 1, y - 11 - t, 3);
        rect('#ffeb80', px, y - 13 - t, 1, 5);
      }
    }
  }
  return { drawGround, drawNode };
}
