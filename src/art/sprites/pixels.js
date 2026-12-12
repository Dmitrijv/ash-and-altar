// Coordinates in the painters are relative to the sprite pivot. No half pixels.
export const ink = '#141316';
export const gold = '#dba35d';
export const light = '#ffedbc';

export function painter(ctx) {
  function box(x, y, w, h, color) {
    ctx.fillStyle = color;
    ctx.fillRect(x, y, w, h);
  }

  function dot(x, y, color) {
    box(x, y, 1, 1, color);
  }

  function line(x, y, toX, toY, color) {
    const steps = Math.max(Math.abs(toX - x), Math.abs(toY - y), 1);
    for (let i = 0; i <= steps; i++) {
      dot(x + Math.round((toX - x) * i / steps), y + Math.round((toY - y) * i / steps), color);
    }
  }

  function oval(x, y, rx, ry, color) {
    for (let i = -ry; i <= ry; i++) {
      const span = Math.round(rx * Math.sqrt(1 - (i / (ry + 0.4)) ** 2));
      box(x - span, y + i, span * 2 + 1, 1, color);
    }
  }

  // Each letter is one painted pixel, dots and spaces let lower layers show.
  function stamp(x, y, colors, rows) {
    for (let j = 0; j < rows.length; j++) {
      for (let i = 0; i < rows[j].length; i++) {
        const key = rows[j][i];
        if (key !== '.' && key !== ' ') dot(x + i, y + j, colors[key]);
      }
    }
  }

  return { box, dot, line, oval, stamp };
}
