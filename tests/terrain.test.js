import assert from 'node:assert/strict';
import test from 'node:test';
import { generateMap } from '../src/art/terrain.js';
import { terrainFrame } from '../src/art/terrain/nodes.js';
import { brush } from '../src/art/terrain/pixels.js';
import { ALTAR, START, TILE } from '../src/game/data.js';
import { distance, land } from '../src/game/movement.js';

test('seeds reproduce the same serializable world', () => {
  const map = generateMap(2701);
  assert.deepEqual(JSON.parse(JSON.stringify(map)), generateMap(2701));
  assert.notDeepEqual(map.tiles, generateMap(2702).tiles);
});

test('all terrain sprites stay inside their 64 × 80 cells', () => {
  for (let frame = 0; frame < 32; frame++) {
    const label = 'frame ' + frame;
    let painted = false;
    const pen = brush({
      fillRect(x, y, w, h) {
        assert.match(this.fillStyle, /^#[\da-f]{6}$/i, label);
        assert.ok(x >= -32 && x + w <= 32, label);
        assert.ok(y >= -70 && y + h <= 10, label);
        painted ||= w > 0 && h > 0;
      },
    });
    terrainFrame(pen, frame);
    assert.ok(painted, label);
  }
});

function reachableLand(map) {
  const start = Math.floor(START.y / TILE) * map.cols + Math.floor(START.x / TILE);
  const reached = new Set([start]);
  for (const i of reached) {
    for (const j of [i - 1, i + 1, i - map.cols, i + map.cols]) {
      if (Math.abs(i % map.cols - j % map.cols) > 1) continue;
      if (map.tiles[j] === 'grass') reached.add(j);
    }
  }
  return reached.size;
}

test('each map has connected land, clear landmarks and accessible supplies', () => {
  for (let seed = 0; seed < 50; seed++) {
    const map = generateMap(seed);
    const label = 'seed ' + seed;
    for (const point of [START, ALTAR]) assert.ok(land(map, point.x, point.y), label);
    assert.ok(map.tiles.includes('water'), label);
    assert.equal(reachableLand(map), map.tiles.filter(t => t === 'grass').length, label);
    assert.equal(new Set(map.nodes.map(n => n.id)).size, map.nodes.length, label);
    const nearby = new Set();
    for (const node of map.nodes) {
      assert.ok(land(map, node.x, node.y), label);
      assert.ok(distance(node, START) > 100 && distance(node, ALTAR) > 54, label);
      if (distance(node, START) <= 200) nearby.add(node.kind);
    }
    assert.deepEqual(nearby, new Set(['wood', 'stone', 'berries', 'relic']), label);
  }
});
