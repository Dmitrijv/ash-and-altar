import { ALTAR, START, TILE } from '../../game/data.js';
import { brush, surface } from './pixels.js';
import { randomStream } from './map.js';

const grass = ['#353e3a','#404a41','#495344','#545b47','#60654b','#6c6d50','#777654','#85805c','#958967'];
const earth = ['#393838','#47413c','#524939','#5c503f','#685946','#75644f','#806e56','#8b795e','#978768'];
const pond = ['#182c36','#203740','#29424a','#354e54','#435d61','#577072','#83918a'];
const bank = ['#70664c','#8d805f','#65543f','#4d4438','#392f2a','#20272b'];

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
  const landRGB = [...grass, ...earth].map(rgb);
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
        const shade = Math.floor(light * 5 + patches * 2.5 + edge * 2 + jitter);
        const dirt = patches * 0.6 + edge * 0.4 + jitter * 0.16 < 0.42;
        indices[i] = Math.max(0, Math.min(8, shade)) + (dirt ? grass.length : 0);
        color = landRGB[indices[i]];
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

// Worn flagstones mark the road. It has no effect on travel.
function flagstone({ shape, rect }, x, y, w, h, int) {
  const edges = [[-w,-h+1],[-w+2,-h],[w-1,-h],[w,-h+1],[w,h-1],[w-2,h],[-w,h-1]];
  shape('#393739', edges.map(([u, v]) => [x + u, y + v + 1]));
  shape(int(2) ? '#797467' : '#676661', edges.map(([u, v]) => [x + u, y + v]));
  rect('#a99d81', x - w + 2, y - h, w + int(w));
  rect('#494946', x + int(w) - 1, y + h - 1, 2);
}

function oldRoad(pen, int) {
  const { oval, rect } = pen;
  const length = ALTAR.x - START.x - 24;
  const points = [];
  for (let i = 0; i < length; i += 2) {
    const t = i / length;
    const x = START.x + 24 + i;
    const y = Math.round(ALTAR.y + (START.y - ALTAR.y - 12) * (1 - t) ** 2 + Math.sin(t * 11) * 8);
    const r = 7 + int(5) + Math.round(3 * t);
    oval('#57443532', x, y, r + 3, r);
    oval('#a68b6632', x, y, r, r - 2);
    points.push([x, y]);
  }
  for (const [x, y] of points) {
    for (const side of [-1, 1]) {
      const row = y + side * 5 + int(2);
      if (int(7)) {
        oval('#372e2767', x, row, 2, 1);
        rect('#c2a87766', x - 1, row + 2, 2);
      }
      if (!int(8)) flagstone(pen, x, row + side * 4, 2 + int(4), 2, int);
    }
    for (let n = 0; n < 6; n++) {
      rect(int(2) ? '#d4cda149' : '#382b2679', x + int(7) - 3, y + int(23) - 11, 1 + int(3));
    }
  }

  oval('#332e2ec2', ALTAR.x, ALTAR.y, 33, 18);
  oval('#5f524a', ALTAR.x, ALTAR.y, 27, 14);
  for (let i = 0; i < 22; i++) {
    if (!int(10)) continue;
    const a = i * Math.PI / 11;
    const x = ALTAR.x + Math.round(Math.cos(a) * 31);
    const y = ALTAR.y + Math.round(Math.sin(a) * 17);
    flagstone(pen, x, y, 4 + int(2), 3, int);
  }
}

function tuft({ rect, line }, x, y, shade, lean) {
  const low = grass[Math.max(0, shade - 2)];
  const high = grass[Math.min(8, shade + 2)];
  rect(low, x, y, 5);
  line(x + 2, y, x + lean + 2, y - 4, low);
  line(x + 1, y, x - 1, y - 2, low);
  line(x + 3, y, x + 5, y - 3, low);
  rect(high, x + lean + 1, y - 4, 1, 2);
  rect(high, x + 4, y - 3);
  rect(high, x - 1, y - 3);
}

function shingle({ rect }, x, y, int) {
  for (let i = 0; i < 6; i++) {
    const px = x + int(14) - 7;
    const py = y + int(7) - 3;
    const w = 1 + int(4);
    rect('#29292380', px - 1, py, w + 2, 2);
    rect('#827962', px, py - 1, w, 2);
    rect('#aba083', px, py - 1, 1 + int(w));
  }
}

function deadwood({ line, rect }, x, y, int) {
  const dx = int(2) ? 1 : -1;
  const dy = 1 + int(5);
  line(x, y, x + 10 * dx, y + dy, '#352f2ac0');
  line(x, y - 1, x + 10 * dx, y + dy - 1, '#887055');
  line(x, y, x - 6 * dx, y + 1, '#40342a');
  line(x - dx, y, x - 4 * dx, y - 3, '#4d3e2e');
  rect('#ad9369', x, y - 1, 2);
}

function reeds({ rect, line }, x, y, int) {
  for (let n = 0; n < 11; n++) {
    const dx = x + int(13) - 6;
    const h = 2 + int(9);
    const bend = int(7) - 3;
    line(dx, y, dx + bend, y - h, '#393929');
    line(dx - 1, y, dx + bend - 1, y - h, int(2) ? '#94814e' : '#6c673e');
    if (h > 7) {
      rect('#543424', dx + bend - 1, y - h - 4, 2, 4);
      rect('#c7a466', dx + bend - 1, y - h - 4, 1, 2);
    }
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
      if (!int(4)) {
        pen.rect('#b7c5bb3b', x, y, 2 + int(11));
        pen.rect('#14283169', x - 1, y + 1, 1 + int(7));
      }
      if (!int(18)) motes.push({ type: 'wave', x, y, phase: int(30) });
    } else if (d > -5) {
      if (!int(8)) shingle(pen, x, y, int);
      if (!int(10)) reeds(pen, x, y, int);
    } else {
      const shade = indices[index];
      pen.rect(int(2) ? '#e2cc932a' : '#211d1938', x, y, 1 + int(4));
      if (shade < grass.length) {
        if (!int(8)) tuft(pen, x, y, shade, int(2) ? 1 : -1);
        if (!int(27)) motes.push({ type: 'grass', x, y, shade });
      } else if (!int(32)) shingle(pen, x, y, int);
      if (!int(360)) deadwood(pen, x, y, int);
      if (!int(86)) {
        for (let i = 0; i < 8; i++) {
          const px = x + int(26) - 13;
          const py = y + int(12) - 6;
          pen.rect('#43322389', px - 1, py + 1, 3);
          pen.rect(int(2) ? '#976139' : '#b38b51', px, py, 1 + int(3));
        }
        if (!int(7)) motes.push({ type: 'leaf', x, y, phase: int(30) });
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
      pen.rect('#91a59d', x, y, length);
      if (length === 5) pen.rect('#c8caba', x + 1, y, 2);
    } else if (type === 'grass') {
      tuft(pen, x, y, shade, Math.sin(time * 2 - x / 34 - y / 62) > 0.3 ? 1 : -1);
    } else {
      const t = time + phase;
      const bx = x + Math.sin(t * 0.84) * 18 + Math.cos(t * 2.5) * 5;
      const by = y - 7 + Math.sin(t * 1.7) * 5;
      pen.rect('#241f1a61', bx, by + 7, 3);
      pen.rect('#b57b42', bx, by, 2 + Math.round(Math.sin(t * 8)));
      pen.rect('#7d4827', bx, by + 1, 2);
    }
  }
}
