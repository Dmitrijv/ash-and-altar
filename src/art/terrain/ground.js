import { ALTAR, START, TILE } from '../../game/data.js';
import { brush, surface } from './pixels.js';
import { randomStream } from './map.js';

const grass = ['#255f59','#337158','#427c53','#508850','#64954d','#76a34c','#89ab4c','#99b353','#adbe5a'];
const pond = ['#24566a','#226b7d','#237c88','#2e9595','#50b6a4','#83cfb0','#b8e4ae'];
const bank = ['#698e48','#9fa044','#be904c','#83573a','#5a4638','#274e56'];

// Bilinear fields soften tile boundaries and break up the grass into glades.
function field(width, height, scale, get) {
  const stride = 2 + Math.ceil(width / scale);
  const grid = new Float32Array(stride * (2 + Math.ceil(height / scale)));
  for (let i = 0; i < grid.length; i++) grid[i] = get(i % stride, Math.floor(i / stride));
  return (x, y) => {
    x /= scale;
    y /= scale;
    const ix = Math.floor(x);
    const iy = Math.floor(y);
    const i = iy * stride + ix;
    const u = x - ix;
    const v = y - iy;
    const a = grid[i] + (grid[i + 1] - grid[i]) * u;
    const b = grid[i + stride] + (grid[i + stride + 1] - grid[i + stride]) * u;
    return a + (b - a) * v;
  };
}

function rgb(hex) {
  return [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16));
}

function paintBase(ctx, map, random) {
  const { width, height } = ctx.canvas;
  const broad = field(width, height, 119, random);
  const medium = field(width, height, 39, random);
  const fine = field(width, height, 8, random);
  const shore = field(width, height, TILE, (x, y) => map.tiles[(y - 1) * map.cols + x - 1] === 'water' ? 1 : 0);
  const image = ctx.createImageData(width, height);
  const colors = image.data;
  const grassRGB = grass.map(rgb);
  const pondRGB = pond.map(rgb);
  const bankRGB = bank.map(rgb);
  const depth = new Int8Array(width * height);
  const indices = new Uint8Array(width * height);

  for (let y = 0; y < height; y++) {
    let jitter;
    for (let x = 0; x < width; x++) {
      if (x % 3 === 0) jitter = random() - 0.5;
      const i = y * width + x;
      const light = broad(x, y);
      const patches = medium(x, y);
      const edge = fine(x, y);
      const d = Math.round(TILE * (shore(x + TILE / 2, y + TILE / 2) - 0.5) + 4 * (patches - 0.5) + 3 * (edge - 0.5) + jitter);
      depth[i] = d;
      let color;
      if (d < -2) {
        const shade = Math.floor(light * 5 + patches * 3 + edge * 1.65 + jitter * 0.65);
        indices[i] = Math.max(0, Math.min(8, shade));
        color = grassRGB[indices[i]];
      } else if (d <= 0) {
        color = bankRGB[d + 2];
      } else if (depth[i - width * 4] <= 0) {
        color = depth[i - width * 2] <= 0 ? bankRGB[3] : bankRGB[4];
      } else if (depth[i - width * 7] <= 0) {
        color = bankRGB[5];
      } else {
        const shade = Math.round(2.2 * light + 1.4 * patches + edge + jitter * 0.3);
        color = pondRGB[d < 4 ? 7 - d : shade];
      }
      colors[4 * i] = color[0];
      colors[4 * i + 1] = color[1];
      colors[4 * i + 2] = color[2];
      colors[4 * i + 3] = 255;
    }
  }
  ctx.putImageData(image, 0, 0);
  return { depth, indices };
}

// Broken flagstones are a visual hint. The path has no effect on travel.
function oldRoad({ oval, rect }, int) {
  const length = ALTAR.x - START.x - 24;
  const points = [];
  for (let i = 0; i < length; i += 2) {
    const t = i / length;
    const x = START.x + 24 + i;
    const y = ALTAR.y + (START.y - ALTAR.y - 12) * (1 - t) ** 2 + Math.sin(t * 11) * 8;
    const radius = 3 + int(5) + Math.round(3 * t);
    if (i < 10 || i > 24 && i < 32 || i > 62 && i < 78 || int(5) === 0) continue;
    oval('#b69c493a', x, y, radius + 3, radius);
    if (i % 4 === 0) points.push([x, y, radius]);
  }
  for (const [x, y, r] of points) {
    oval('#cfa45654', x, y, r, r - 2);
    for (let i = 0; i < 9; i++) {
      rect(int(2) ? '#ffd89361' : '#6a562f56', x + int(r * 2) - r, y + int(2 * r) - r, 1 + int(4));
    }
    if (int(4)) {
      const yy = y + int(11) - 5;
      const w = 1 + int(4);
      oval('#73603ec2', x, yy + 1, w, 2);
      oval('#ada06d', x, yy, w, 2);
      rect('#d0b882', x - w + 1, yy - 1, w + 1);
    }
  }

  // The ruined paved ring sits under the altar sprite.
  oval('#82765b92', ALTAR.x, ALTAR.y + 2, 31, 16);
  for (let i = 0; i < 24; i++) {
    if (int(5) === 0) continue;
    const a = i * Math.PI / 12;
    const x = ALTAR.x + Math.cos(a) * 30 + int(3);
    const y = ALTAR.y + Math.sin(a) * 16 + int(4);
    oval('#4f4c51', x, y + 1, 4, 3);
    oval('#8e8980', x, y, 4, 3);
    rect('#b3ab8b', x - 3, y - 2, 5);
    rect('#606456', x + 1, y + 1, int(4));
  }
}

function tuft({ rect }, x, y, shade, lean) {
  const low = grass[Math.max(0, shade - 2)];
  const high = grass[Math.min(8, shade + 2)];
  rect(low, x, y, 4);
  rect(low, x, y - 2, 1, 2);
  rect(low, x + 2, y - 3, 1, 3);
  rect(low, x + lean + 2, y - 4, 1, 2);
  rect(low, x + 4, y - 2, 1, 2);
  rect(high, x + lean, y - 3);
  rect(high, x + lean + 2, y - 5, 1, 2);
  rect(high, x + 3, y - 2);
}

const petals = [
  ['#cf781d', '#ffd748', '#fff693'],
  ['#b58953', '#f4e3b1', '#fffde3'],
  ['#664b8c', '#af8fd6', '#efd5ed']
];

function flower({ rect }, x, y, colors) {
  rect('#456539', x, y - 3, 1, 4);
  rect('#456539', x - 1, y - 1, 3);
  rect('#afbd4c', x + 1, y - 2);
  rect(colors[0], x, y - 3, 2);
  rect(colors[1], x - 1, y - 4, 3);
  rect(colors[2], x, y - 5);
}

function cattails({ rect }, x, y, int) {
  for (let n = 0; n < 8; n++) {
    const dx = x + int(9);
    const h = 2 + int(7);
    rect('#285c47', dx, y - h, 1, h);
    rect('#98aa46', dx - 1, y - h - 1, 1, h - 1);
    if (h > 5) {
      rect('#77472e', dx - 1, y - h - 4, 2, 4);
      rect('#e2a04b', dx - 1, y - h - 4, 1, 2);
    }
  }
}

function lily({ oval, rect }, x, y, bloom) {
  oval('#245363', x, y + 1, 4, 2);
  oval('#70a552', x, y, 4, 2);
  rect('#c2d960', x - 2, y - 2, 5);
  rect('#37796c', x + 1, y, 4);
  if (bloom) {
    rect('#cb6091', x - 2, y - 2, 4, 2);
    rect('#fff3cf', x - 1, y - 3, 2, 2);
  }
}

export function makeGround(map) {
  const width = map.cols * TILE;
  const height = map.rows * TILE;
  const ctx = surface(width, height);
  const random = randomStream(map.seed ^ 4171);
  const int = n => Math.floor(random() * n);
  const { depth, indices } = paintBase(ctx, map, random);
  const pen = brush(ctx);
  const motes = [];
  if (width > ALTAR.x && height > START.y) oldRoad(pen, int);

  for (let n = 0; n < width * height / 41; n++) {
    const x = int(width);
    const y = int(height);
    const index = y * width + x;
    const d = depth[index];
    if (d > 4) {
      if (int(8) === 0) pen.rect('#c4fbe63b', x, y, 2 + int(8));
      if (int(21) === 0) motes.push({ type: 'wave', x, y, phase: int(30) });
      if (d < 12 && int(38) === 0) {
        lily(pen, x, y, int(3) === 0);
        lily(pen, x + 7, y + 4, false);
      }
    } else if (d > -5) {
      if (int(16) === 0) cattails(pen, x, y, int);
    } else {
      const shade = indices[index];
      pen.rect(int(2) ? '#d9ea732c' : '#214e3f33', x, y, 1 + int(4));
      if (int(11) === 0) tuft(pen, x, y, shade, int(2) ? 1 : -1);
      if (int(37) === 0) motes.push({ type: 'grass', x, y, shade });
      if (int(100) === 0) {
        const colors = petals[int(3)];
        for (let f = 0; f < 6; f++) flower(pen, x + int(22) - 11, y + int(13) - 6, colors);
        if (int(8) === 0) motes.push({ type: 'butterfly', x, y, phase: int(30) });
      }
    }
  }
  return { image: ctx.canvas, motes };
}

export function animateGround(ctx, motes, left, top, time) {
  const pen = brush(ctx);
  for (const { type, x, y, phase, shade } of motes) {
    if (x < left - 32 || x > left + 672 || y < top - 32 || y > top + 392) continue;
    if (type === 'wave') {
      const length = Math.round(5 * Math.sin(time * 2 + phase));
      if (length <= 0) continue;
      pen.rect('#a3e3c9', x, y, length);
      if (length === 5) pen.rect('#f2f6d2', x + 1, y - 1, 1, 3);
    } else if (type === 'grass') {
      tuft(pen, x, y, shade, Math.sin(time * 2 - x / 34 - y / 62) > 0.3 ? 1 : -1);
    } else {
      const t = time + phase;
      const bx = x + Math.sin(t * 0.84) * 18 + Math.cos(t * 2.5) * 5;
      const by = y - 10 + Math.sin(t * 1.7) * 6 + Math.cos(t * 3.2) * 3;
      const span = Math.round(1.3 + Math.sin(t * 18));
      pen.rect('#2744306a', bx, by + 10, 3);
      pen.rect('#603139', bx, by, 1, 2);
      pen.rect('#fff1aa', bx - span, by - 1, span, 2);
      pen.rect('#ffe28a', bx + 1, by - 1, span, 2);
    }
  }
}
