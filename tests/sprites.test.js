import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spriteRows } from '../src/art/sprites.js';
import { actorFrame } from '../src/art/sprites/actors.js';
import { buildingFrame } from '../src/art/sprites/buildings.js';
import { painter } from '../src/art/sprites/pixels.js';
import { BUILDINGS } from '../src/game/data.js';

test('every sprite fits its 64 × 72 cell and uses defined colors', () => {
  for (const name of spriteRows) {
    const kind = name.replace(/\d$/, '');
    const number = Number(name.at(-1)) || 1;
    for (let frame = 0; frame < 8; frame++) {
      const label = name + ' frame ' + (frame + 1);
      let painted = false;
      const p = painter({
        fillRect(x, y, width, height) {
          assert.match(this.fillStyle, /^#[\da-f]{6}([\da-f]{2})?$/i, label);
          assert.ok(x >= -32 && x + width <= 32, label);
          assert.ok(y >= -54 && y + height <= 18, label);
          painted ||= width > 0 && height > 0;
        },
      });
      if (BUILDINGS[kind]) buildingFrame(p, kind, frame, number);
      else actorFrame(p, kind, frame, number - 1);
      assert.ok(painted, label);
    }
  }
});
