import { TILE } from './data.js';

export function distance(a, b) {
  return Math.hypot(a.x - b.x, a.y - b.y);
}

export function nearest(from, list, range = Infinity) {
  let target = null;
  for (const item of list) {
    const d = distance(from, item);
    if (d <= range && item.hp !== 0) {
      range = d;
      target = item;
    }
  }
  return target;
}

function index(map, x, y) {
  const col = Math.floor(x / TILE);
  const row = Math.floor(y / TILE);
  if (col < 0 || col >= map.cols || row < 0 || row >= map.rows) return -1;
  return row * map.cols + col;
}

export function land(map, x, y) {
  return map.tiles[index(map, x, y)] === 'grass';
}

export function center(value) {
  return Math.floor(value / TILE) * TILE + TILE / 2;
}

export function slide(map, a, dx, dy) {
  if (Math.abs(dx) > 0.01) a.facing = Math.sign(dx);
  const { x, y } = a;
  if (land(map, x + dx, y)) a.x += dx;
  if (land(map, a.x, y + dy)) a.y += dy;
  a.moving = x !== a.x || y !== a.y;
}

// Most trips are across open grass. Only find a tile route when water intervenes.
function clear(map, a, b) {
  const steps = Math.ceil(distance(a, b) / 5);
  for (let i = 1; i < steps; i++) {
    if (!land(map, a.x + (b.x - a.x) * i / steps, a.y + (b.y - a.y) * i / steps)) return false;
  }
  return true;
}

function route(map, start, end) {
  const queue = [start];
  const parent = new Int32Array(map.tiles.length).fill(-1);
  parent[start] = start;
  for (let i = 0; i < queue.length; i++) {
    const here = queue[i];
    if (here === end) break;
    for (const next of [here - 1, here + 1, here - map.cols, here + map.cols]) {
      if (parent[next] !== -1 || map.tiles[next] !== 'grass') continue;
      if (Math.abs(here % map.cols - next % map.cols) > 1) continue;
      parent[next] = here;
      queue.push(next);
    }
  }
  const path = [];
  if (parent[end] < 0) return path;
  for (let i = end; i !== start; i = parent[i]) {
    path.push({ x: (i % map.cols + 0.5) * TILE, y: (Math.floor(i / map.cols) + 0.5) * TILE });
  }
  return path;
}

export function walk(map, actor, goal, stride, reach = 4) {
  if (distance(actor, goal) <= reach) {
    actor.moving = false;
    return true;
  }
  if (!land(map, goal.x, goal.y)) return false;
  const end = index(map, goal.x, goal.y);
  if (actor.dest !== end || actor.stuck) {
    actor.dest = end;
    actor.path = !actor.stuck && clear(map, actor, goal) ? [] : route(map, index(map, actor.x, actor.y), end);
  }
  const path = actor.path;
  if (path.length && distance(actor, path.at(-1)) <= stride) path.pop();
  const next = path.at(-1) || goal;
  const scale = Math.min(1, stride / distance(actor, next));
  slide(map, actor, (next.x - actor.x) * scale, (next.y - actor.y) * scale);
  actor.stuck = !actor.moving;
  return false;
}
