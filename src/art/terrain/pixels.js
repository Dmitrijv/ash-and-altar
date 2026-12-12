import { painter } from '../sprites/pixels.js';

// Small, aliased drawing primitives shared by the terrain painters.
export function surface(width, height) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  ctx.imageSmoothingEnabled = false;
  return ctx;
}

export function brush(ctx) {
  const pixel = painter(ctx);
  function rect(color, x, y, w = 1, h = 1) {
    pixel.box(Math.round(x), Math.round(y), w, h, color);
  }

  function oval(color, x, y, rx, ry) {
    pixel.oval(x, y, rx, ry, color);
  }

  // Straight-edged silhouettes without antialiasing.
  function shape(color, points) {
    const ys = points.map(p => p[1]);
    const bottom = Math.max(...ys);
    for (let y = Math.min(...ys); y < bottom; y++) {
      const cuts = [];
      for (let i = 0; i < points.length; i++) {
        const [x0, y0] = points[i];
        const [x1, y1] = points[(i + 1) % points.length];
        if ((y0 <= y) !== (y1 <= y)) cuts.push(Math.round(x0 + (y - y0) * (x1 - x0) / (y1 - y0)));
      }
      cuts.sort((a, b) => a - b);
      for (let i = 0; i < cuts.length; i += 2) rect(color, cuts[i], y, cuts[i + 1] - cuts[i] + 1);
    }
  }

  function stamp(colors, x, y, rows) {
    pixel.stamp(x, y, colors, rows);
  }
  return { rect, oval, shape, stamp, line: pixel.line };
}
