import { ALTAR, START, TILE } from '../../game/data.js';

// All positions returned to the game are tile centers in world pixels.
const COLS = 80;
const ROWS = 60;
const startX = Math.floor(START.x / TILE);
const startY = Math.floor(START.y / TILE);
const altarX = Math.floor(ALTAR.x / TILE);
const altarY = Math.floor(ALTAR.y / TILE);
const amounts = { wood: 10, berries: 8, stone: 8, relic: 1 };

// Keep map generation independent of rendering and simulation randomness.
export function randomStream(seed) {
  let state = seed >>> 0;
  return () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return state / 4294967296;
  };
}

function lakes(tiles, random) {
  // Keep the banks apart, with a path around every lake. Each horizontal
  // slice is continuous and overlaps the middle of the adjacent slices.
  const ponds = [{ x: startX - 14, y: startY - 4 + Math.floor(random() * 9), w: 5, h: 4 }];
  const meadow = { x: startX + 1, y: startY, w: 9, h: 7 };
  for (let i = 0; i < 160 && ponds.length < 15; i++) {
    const w = 3 + Math.floor(random() * 5);
    const h = 2 + Math.floor(random() * 4);
    const x = w + 3 + Math.floor(random() * (COLS - 2 * w - 6));
    const y = h + 3 + Math.floor(random() * (ROWS - 2 * h - 6));
    const overlaps = p => Math.abs(x - p.x) <= w + p.w + 2 && Math.abs(y - p.y) <= h + p.h + 2;
    if (!overlaps(meadow) && !ponds.some(overlaps)) ponds.push({ x, y, w, h });
  }
  for (const { x, y, w, h } of ponds) {
    const bend = random() * Math.PI * 2;
    for (let dy = -h; dy <= h; dy++) {
      const width = w * Math.sqrt(1 - (dy / (h + 0.3)) ** 2);
      const shift = Math.sin(dy * 0.9 + bend) * 0.95;
      const west = Math.min(w, Math.max(1, Math.round(width - shift - random())));
      const east = Math.min(w, Math.max(1, Math.round(width + shift - random())));
      for (let dx = -west; dx <= east; dx++) tiles[(y + dy) * COLS + x + dx] = 'water';
    }
  }
}

export function generateMap(seed) {
  const random = randomStream(seed);
  const int = n => Math.floor(random() * n);
  const tiles = Array(COLS * ROWS).fill('grass');
  const resources = new Array(tiles.length);
  lakes(tiles, random);

  function place(x, y, kind) {
    if (x < 0 || y < 0 || x >= COLS || y >= ROWS) return;
    if ((x - startX) ** 2 + (y - startY) ** 2 < 20) return;
    if ((x - altarX) ** 2 + (y - altarY) ** 2 < 6) return;
    const i = y * COLS + x;
    if (tiles[i] === 'water' || resources[i]) return;
    // Don't hide small resources beneath a canopy.
    if (kind === 'wood') {
      for (let dx = -1; dx <= 1; dx++) {
        const behind = resources[i - COLS + dx];
        if (behind && behind.kind !== 'wood') return;
        if (resources[i - 2 * COLS + dx]?.kind === 'relic') return;
      }
    }
    resources[i] = { id: 'n' + i, x: TILE * x + TILE / 2, y: TILE * y + TILE / 2, kind, amount: amounts[kind] };
  }

  function patch(cx, cy, w, h, kind) {
    place(cx, cy, kind);
    // Break up straight rows of stones and berries along narrow patches.
    const slope = kind === 'wood' ? 0 : int(2) ? -0.5 : 0.5;
    for (let dy = -h; dy <= h; dy++) {
      for (let dx = -w; dx <= w; dx++) {
        const distance = (dx / w) ** 2 + (dy / h) ** 2;
        if (random() < 0.82 - 0.57 * distance) place(cx + dx, cy + dy + Math.round(dx * slope), kind);
      }
    }
  }

  // Guarantee a useful starting view without requiring the player to settle here.
  const side = int(2) ? -1 : 1;
  const [west, east] = int(2) ? ['stone', 'berries'] : ['berries', 'stone'];
  place(startX + side * 7, startY + (side < 0 ? int(5) - 2 : int(3)), 'relic');
  patch(startX - 5, startY - 1 + int(3), 1, 1, west);
  patch(startX + 5, startY - 1 + int(3), 1, 1, east);
  patch(startX + 4 + int(2), startY + 4 + int(2), 2, 1, west);
  patch(startX - 4, startY + 4 + int(2), 2, 1, east);
  patch(startX - 7 + int(4), startY - 5 - int(2), 4, 3, 'wood');
  patch(startX + int(4), startY - 6 - int(2), 3, 2, 'wood');
  patch(startX - 8 + int(3), startY + 5 + int(3), 3, 3, 'wood');
  patch(startX + 7 + int(3), startY + 6 + int(2), 4, 3, 'wood');
  patch(startX + 11, startY - 1 + int(3), 2, 3, 'wood');

  for (let i = 0; i < 155; i++) {
    const x = int(COLS);
    const y = int(ROWS);
    if (Math.abs(x - startX) < 14 && Math.abs(y - startY) < 10) continue;
    if (i < 10) place(x, y, 'relic');
    else if (i < 70) patch(x, y, 1 + int(2), 1, i % 2 ? 'berries' : 'stone');
    else patch(x, y, 2 + int(3), 2 + int(2), 'wood');
  }
  for (let y = 0; y < ROWS; y++) {
    for (let x = 0; x < COLS; x++) {
      const edge = Math.min(x, COLS - x - 1, y, ROWS - y - 1);
      if (edge < 3 && random() < 0.8 - edge * 0.27) place(x, y, 'wood');
    }
  }
  return { seed, cols: COLS, rows: ROWS, tiles, nodes: resources.filter(Boolean) };
}
