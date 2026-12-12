import { createSpriteSheet, spriteRows } from '../sprites.js';
import { createTerrainSheet } from '../terrain.js';
import { makeGround } from '../terrain/ground.js';
import { BUILDINGS } from '../../game/data.js';

const ui = id => document.getElementById(id);
const tabs = document.querySelectorAll('.tabs button');
const preview = ui('preview').getContext('2d');
const sprites = createSpriteSheet();
const terrain = createTerrainSheet();
const meadow = makeGround({ cols: 7, rows: 4, seed: 42, tiles: Array(28).fill('grass') }).image;
const sources = new Map();

// Keep the other rows intact when editing an existing custom sheet.
async function loadInstalled(sheet, file) {
  try {
    const response = await fetch('assets/' + file);
    if (response.status !== 200) return;
    const image = await createImageBitmap(await response.blob());
    if (image.width === sheet.width && image.height === sheet.height) {
      replace(sheet, image, 0, 0);
      sources.set(sheet, 'Installed');
    } else {
      sources.set(sheet, 'Ignored wrong size');
    }
    image.close();
  } catch {
    sources.set(sheet, 'Unreadable PNG');
  }
}

function replace(sheet, image, x, y) {
  const ctx = sheet.getContext('2d');
  ctx.resetTransform();
  ctx.clearRect(x, y, image.width, image.height);
  ctx.drawImage(image, x, y);
}

const characters = [];
const buildings = [];
spriteRows.forEach((key, row) => {
  const kind = key.replace(/\d$/, '');
  const name = BUILDINGS[kind]?.name || kind[0].toUpperCase() + kind.slice(1);
  const suffix = key === kind ? '' : ' ' + key.at(-1);
  const group = BUILDINGS[kind] ? buildings : characters;
  group.push({
    key, label: name + suffix, sheet: sprites, file: 'sprites.png', x: 0, y: row * 72, w: 512, h: 72, pivot: 54,
  });
});

const nodes = [];
for (const [type, count] of [['Pine', 6], ['Spruce', 6], ['Oak', 6], ['Maple', 2], ['Log', 1], ['Stone', 5], ['Berries', 5], ['Relic', 1]]) {
  for (let i = 1; i <= count; i++) {
    const label = count === 1 ? type : type + ' ' + i;
    nodes.push({
      key: label.replace(' ', '').toLowerCase(), label, sheet: terrain, file: 'terrain.png',
      x: nodes.length % 8 * 64, y: Math.floor(nodes.length / 8) * 80, w: 64, h: 80, pivot: 70,
    });
  }
}

let group;
let current;
let frame = 0;
let playing = !matchMedia('(prefers-reduced-motion: reduce)').matches;
const clips = {
  Idle: [0, 0, 0, 0, 1, 1, 1, 1],
  Walk: [2, 3, 4, 5],
  Attack: [0, 0, 6, 7, 7, 0],
};

function cell(ctx, item, index, left, top) {
  ctx.drawImage(item.sheet, item.x + index * 64, item.y, 64, item.h, left, top, 64, item.h);
}

function paint() {
  const top = (88 - current.h) / 2;
  const y = top + current.pivot;
  const backdrop = ui('backdrop').value;
  preview.clearRect(0, 0, 160, 88);
  if (backdrop !== 'Transparent') {
    preview.drawImage(meadow, 0, 0);
    for (const [index, x, ground] of [[4, 4, 41], [13, 150, 43], [29, 19, 62], [22, 142, 71]]) {
      cell(preview, nodes[index], 0, x - 32, ground - 70);
    }
    if (group !== buildings) {
      const radius = group === nodes ? 14 : 8;
      preview.fillStyle = '#12233969';
      preview.fillRect(81 - radius, y - 1, radius * 2, 3);
      preview.fillRect(83 - radius, y + 2, radius * 2 - 4, 1);
    }
  }
  cell(preview, current, frame, 48, top);
  if (backdrop === 'Night') {
    preview.fillStyle = '#0817278a';
    preview.fillRect(0, 0, 160, 88);
  }
  if (ui('pivot').checked) {
    preview.fillStyle = '#ffde78';
    preview.fillRect(80, y - 4, 1, 9);
    preview.fillRect(76, y, 9, 1);
    preview.strokeStyle = '#ffde7888';
    preview.strokeRect(47.5, top - 0.5, 65, current.h + 1);
  }
  ui('frame').textContent = 'Frame ' + (frame + 1) + ' / 8';
  [...ui('timeline').children].forEach((button, i) => button.setAttribute('aria-pressed', i === frame));
}

function button(container, item, index, select) {
  const btn = document.createElement('button');
  const canvas = document.createElement('canvas');
  const zoom = container === ui('gallery') && group === characters;
  canvas.width = zoom ? 40 : 64;
  canvas.height = zoom ? 40 : item.h;
  cell(canvas.getContext('2d'), item, index, zoom ? -12 : 0, zoom ? -18 : 0);
  btn.append(canvas);
  btn.onclick = select;
  container.append(btn);
  return btn;
}

function play(enabled) {
  playing = enabled;
  ui('play').textContent = playing ? 'Pause' : 'Play';
}

function select(item) {
  current = item;
  frame = 0;
  ui('name').textContent = current.label;
  ui('status').textContent = '';
  const source = sources.get(item.sheet) || 'Built-in';
  ui('file').textContent = `${item.file} · ${item.sheet.width} × ${item.sheet.height} · ${source}`;
  ui('info').textContent = `Cell 64 × ${current.h}   ·   Pivot 32, ${current.pivot}   ·   Row ${current.y / current.h + 1}`;
  ui('animation').hidden = group === nodes;
  ui('clip').hidden = group !== characters;
  ui('save').textContent = group === nodes ? 'Save cell' : 'Save row';
  [...ui('gallery').children].forEach((btn, i) => btn.setAttribute('aria-pressed', group[i] === current));
  ui('timeline').replaceChildren();
  for (let i = 0; i < current.w / 64; i++) {
    const btn = button(ui('timeline'), current, i, () => {
      play(false);
      frame = i;
      ui('clip').value = i < 2 ? 'Idle' : i < 6 ? 'Walk' : 'Attack';
      paint();
    });
    btn.setAttribute('aria-label', 'Frame ' + (i + 1));
  }
  paint();
}

function gallery(items, item = items[0]) {
  group = items;
  tabs.forEach((tab, i) => tab.setAttribute('aria-pressed', [characters, buildings, nodes][i] === group));
  ui('gallery').classList.toggle('actors', group === characters);
  ui('gallery').replaceChildren();
  for (const entry of group) {
    const btn = button(ui('gallery'), entry, 0, () => select(entry));
    btn.append(entry.label);
  }
  select(item);
}

function download(image, file) {
  const link = document.createElement('a');
  link.href = image.toDataURL();
  link.download = file;
  link.click();
}

async function importPNG(file) {
  if (!file) return;
  const item = current;
  const { sheet, x, y, w, h } = item;
  const status = ui('status');
  if (file.type !== 'image/png') {
    status.textContent = 'Choose a PNG file.';
    return;
  }
  try {
    const image = await createImageBitmap(file);
    const full = image.width === sheet.width && image.height === sheet.height;
    if (!full && (image.width !== w || image.height !== h)) {
      status.textContent = `Expected ${w} × ${h} for ${item.label} or ${sheet.width} × ${sheet.height} for the full sheet.`;
      image.close();
      return;
    }
    replace(sheet, image, full ? 0 : x, full ? 0 : y);
    sources.set(sheet, 'Edited');
    image.close();
    gallery(group, current);
    status.textContent = `Replaced ${full ? item.file : item.label} in this tab. Save the sheet before leaving.`;
  } catch {
    status.textContent = 'Unable to read this PNG.';
  }
}

await Promise.all([loadInstalled(sprites, 'sprites.png'), loadInstalled(terrain, 'terrain.png')]);
tabs.forEach((tab, i) => tab.onclick = () => gallery([characters, buildings, nodes][i]));
ui('pivot').onchange = paint;
ui('backdrop').onchange = paint;
ui('play').onclick = () => play(!playing);
ui('clip').onchange = () => play(true);
ui('sheet').onclick = () => download(current.sheet, current.file);
ui('save').onclick = () => {
  const { sheet, x, y, w, h, key } = current;
  const part = document.createElement('canvas');
  part.width = w;
  part.height = h;
  part.getContext('2d').drawImage(sheet, x, y, w, h, 0, 0, w, h);
  download(part, key + '.png');
};
ui('import').onclick = () => ui('picker').click();
ui('picker').onchange = e => {
  importPNG(e.target.files[0]);
  e.target.value = '';
};
window.ondragover = e => {
  e.preventDefault();
  document.body.classList.add('drag');
};
window.ondragleave = () => document.body.classList.remove('drag');
window.ondrop = e => {
  e.preventDefault();
  document.body.classList.remove('drag');
  importPNG(e.dataTransfer.files[0]);
};

gallery(characters);
play(playing);
let tick = 0;
setInterval(() => {
  if (!playing || group === nodes) return;
  tick++;
  if (group === characters) {
    const clip = clips[ui('clip').value];
    frame = clip[tick % clip.length];
  } else {
    const fast = current.key.startsWith('fire') || current.key === 'forge';
    frame = Math.floor(tick / (fast ? 1 : 2)) % 8;
  }
  paint();
}, 100);
