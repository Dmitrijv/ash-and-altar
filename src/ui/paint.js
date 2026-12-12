import { drawActor, drawBuilding } from '../art/sprites.js';
import { randomStream } from '../art/terrain/map.js';
import { BUILDINGS } from '../game/data.js';

export const ink = '#141415';
export const cream = '#eee5d3';
export const gold = '#edbe80';
export const mint = '#a6cfad';
export const muted = '#c1bab0';
export const coral = '#ff947b';

let grain;

// One tile of pitted metal for both the lettering and the panel inlays.
export function patina(c) {
  if (grain) return grain;
  const tile = document.createElement('canvas');
  tile.width = tile.height = 96;
  const brush = tile.getContext('2d');
  const random = randomStream(41);
  for (let i = 0; i < 3200; i++) {
    brush.fillStyle = i % 2 ? '#30190a4d' : '#fff1cf45';
    brush.fillRect(Math.floor(random() * 96), Math.floor(random() * 96), 1, i % 4 ? 1 : 2);
  }
  grain = c.createPattern(tile, 'repeat');
  return grain;
}

export function rect(c, x, y, w, h, color) {
  c.fillStyle = color;
  c.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
}

export function text(c, str, x, y, size = 28, color = cream, align = 'left', serif = false) {
  c.font = serif ? '700 ' + size + 'px Cinzel' : size + 'px Jersey';
  c.textAlign = align;
  c.textBaseline = 'middle';
  c.fillStyle = color;
  c.fillText(str, Math.round(x), Math.round(y));
}

export function paragraph(c, str, x, y, w, size = 28, color = cream, align = 'left') {
  c.font = size + 'px Jersey';
  let line = '';
  for (const word of str.split(' ')) {
    const next = line ? line + ' ' + word : word;
    if (line && c.measureText(next).width > w) {
      text(c, line, x, y, size, color, align);
      y += size + 2;
      line = word;
    } else line = next;
  }
  text(c, line, x, y, size, color, align);
  return y + size + 2;
}

export function diamond(c, x, y, r, color) {
  c.fillStyle = color;
  c.beginPath();
  c.moveTo(x, y - r);
  c.lineTo(x + r, y);
  c.lineTo(x, y + r);
  c.lineTo(x - r, y);
  c.fill();
}

export function rule(c, x, y, w, color = '#a78155') {
  rect(c, x, y, w, 1, color);
  diamond(c, x, y + 1, 4, color);
  diamond(c, x + w, y + 1, 4, color);
  diamond(c, x + w / 2, y + 1, 9, ink);
  diamond(c, x + w / 2, y + 1, 6, color);
}

function cut(c, x, y, w, h, color, r) {
  rect(c, x + r, y, w - 2 * r, h, color);
  rect(c, x, y + r, r, h - 2 * r, color);
  rect(c, x + w - r, y + r, r, h - 2 * r, color);
  if (r <= 3) return;
  for (const i of [x + 3, x + w - r]) {
    for (const j of [y + 3, y + h - r]) rect(c, i, j, r - 3, r - 3, color);
  }
}

export function frame(c, x, y, w, h, active = false, color = ink) {
  const metal = active ? '#cd9857' : '#75634d';
  cut(c, x - 2, y - 2, w + 4, h + 7, '#060505db', 8);
  cut(c, x, y, w, h, metal, 7);
  cut(c, x + 2, y + 2, w - 4, h - 4, '#080808', 6);
  cut(c, x + 4, y + 4, w - 8, h - 8, color, 5);
  const edge = c.createLinearGradient(0, y, 0, y + h);
  edge.addColorStop(0, '#bea38124');
  edge.addColorStop(0.45, '#bea38100');
  edge.addColorStop(1, '#00000053');
  rect(c, x + 5, y + 5, w - 10, h - 10, edge);
  c.save();
  c.globalAlpha *= 0.07;
  rect(c, x + 5, y + 5, w - 10, h - 10, patina(c));
  c.restore();
  rect(c, x + 9, y + 4, w - 18, 1, '#ffdc9d45');
  if (w >= 200 && h >= 80) {
    for (const dx of [-1, 1]) {
      for (const dy of [-1, 1]) {
        const i = dx > 0 ? x + 5 : x + w - 5;
        const j = dy > 0 ? y + 5 : y + h - 5;
        rect(c, i, j, dx * 22, dy, metal);
        rect(c, i, j, dx, dy * 18, metal);
        diamond(c, i, j, 5, metal);
        diamond(c, i, j, 3, '#382c24');
        diamond(c, i, j - 1, 2, gold);
      }
    }
  }
}

const art = {
  wood: ['...bbba..','..bccaab.','.bccbaaa.','baaabaab.','bcbbbaa..','badab..b.','badab.bca','.bbb.baba','......bb.'],
  stone: ['.........','...ccd...','..ccdda..','.ccddaab.','.cddaabb.','ddaaabbbd','aaabbbdda','.bbbaaaa.','.........'],
  food: ['.....bb..','..a.bba..','...a.a...','.bcdddaa.','bcdddddaa','bcdddddaa','.bddddaa.','.bdddaaa.','..aa.aa..'],
  relic: ['....c....','...cdc...','..cddda..','.cdddaaa.','cdddbaaab','.dddbbaa.','..ddaba..','...dba...','....a....'],
  people: ['....cc...','...dccb..','..dcbbb..','..c..ab..','..c..ab..','.bcbbabb.','bcdccbbba','ccbbabbba','bbaa.abba'],
  sun: ['....d....','.d.....d.','...ddd...','..dcccd..','d.dcccd.d','..dcccd..','...ddd...','.d.....d.','....d....'],
  moon: ['...ddd...','..dca....','.dca...c.','dcaa.....','dcaa.....','dccaa...a','.dccaaaa.','..dccca..','...ddd...'],
  fire: ['....d....','....dd...','...add...','.a.addd..','.addddda.','adddcddd.','addccdda.','.ddccda..','..acca...'],
};
const palettes = {
  wood: ['#925638','#b47949','#e4b477','#ffdda3'],
  stone: ['#8c8d8a','#555a5c','#d7d6c6','#aeb6b8'],
  food: ['#8b2f29','#a9ae67','#ffcc92','#da5440'],
  relic: ['#9167a4','#754965','#edd9ec','#c998d7'],
  people: ['#3d5148','#728778','#afc6af','#ebdec6'],
  moon: ['#708391','','#e3e7df','#b9ced1'],
  sun: ['#a24223','#d7853d','#fff3b7','#e8a34c'],
};
art.berries = art.food;
palettes.berries = palettes.food;

export function icon(c, kind, x, y, scale = 3) {
  const pattern = art[kind];
  if (!pattern) return;
  const colors = palettes[kind] || ['#e75833','#ff9136','#fff4a8','#ffb035'];
  pattern.forEach((line, j) => {
    for (let i = 0; i < line.length; i++) {
      if (line[i] === '.') continue;
      rect(c, x + (i - 4.5) * scale, y + (j - 4.5) * scale, scale, scale, colors['abcd'.indexOf(line[i])]);
    }
  });
}

export function preview(c, kind, x, y, t, level = 1) {
  const building = BUILDINGS[kind];
  if (!building && art[kind]) return icon(c, kind, x, y, 7);
  c.save();
  c.translate(x, y);
  c.imageSmoothingEnabled = false;
  const size = building ? 2 : kind === 'brute' ? 3 : 4;
  c.scale(size, size);
  if (building) {
    const height = { tower: 21, grove: 17, fire: level * 5 }[kind] ?? 12;
    drawBuilding(c, { kind, x: 0, y: height, level }, t);
  } else drawActor(c, { kind, x: 0, y: kind === 'brute' ? 15 : 9 }, t);
  c.restore();
}

const keyNames = { accept: 'E', back: 'Esc', build: 'B', power: 'Q', council: 'C', map: 'M', pause: 'Esc', move: 'WASD', choose: 'Enter', dodge: 'Shift', speed: 'Tab', full: 'F', rally: 'R' };
const padNames = { accept: 'A', back: 'B', build: 'X', power: 'Y', council: 'LB', map: 'RB', pause: 'Menu', move: 'LS', choose: 'A', dodge: 'B', speed: 'View', rally: 'RT' };
const padColors = { A: '#96e8a4', B: '#ff9382', X: '#98caff', Y: '#ffdc7f' };
const shapeNames = { A: 'Cross', B: 'Circle', X: 'Square', Y: 'Triangle', LB: 'L1', RB: 'R1', RT: 'R2', Menu: 'Options', View: 'Share' };
const shapeColors = { Cross: '#96caff', Circle: '#ff897c', Square: '#f992bc', Triangle: '#7cf3d2' };

export function keyName(ui, action) {
  const name = (ui.pad ? padNames : keyNames)[action] || action;
  return ui.pad && ui.options.shapes ? shapeNames[name] || name : name;
}

function buttonShape(c, k, x, y) {
  c.save();
  c.translate(x, y);
  c.beginPath();
  c.arc(0, 0, 16, 0, Math.PI * 2);
  c.fillStyle = ink;
  c.fill();
  c.strokeStyle = shapeColors[k];
  c.lineWidth = 3;
  c.beginPath();
  if (k === 'Circle') c.arc(0, 0, 9, 0, Math.PI * 2);
  if (k === 'Square') c.rect(-8, -8, 16, 16);
  if (k === 'Cross') {
    c.moveTo(-7, -7);
    c.lineTo(7, 7);
    c.moveTo(7, -7);
    c.lineTo(-7, 7);
  }
  if (k === 'Triangle') {
    c.moveTo(0, -9);
    c.lineTo(-9, 7);
    c.lineTo(9, 7);
    c.closePath();
  }
  c.stroke();
  c.restore();
}

export function keyWidth(c, ui, action) {
  const k = keyName(ui, action);
  c.font = '23px Jersey';
  return shapeColors[k] ? 30 : Math.max(30, Math.ceil(c.measureText(k).width + 16));
}

export function hint(c, ui, action, label, x, y, click = false) {
  const k = keyName(ui, action);
  const w = keyWidth(c, ui, action);
  const color = ui.pad && padColors[k] || cream;
  if (shapeColors[k]) {
    buttonShape(c, k, x + 15, y);
  } else if (ui.pad && padColors[k]) {
    c.fillStyle = color;
    c.beginPath();
    c.arc(x + 15, y, 15, 0, Math.PI * 2);
    c.fill();
    text(c, k, x + 15, y + 1, 26, ink, 'center');
  } else {
    cut(c, x, y - 14, w, 30, color, 3);
    cut(c, x + 2, y - 12, w - 4, 25, '#252321', 2);
    text(c, k, x + w / 2, y + 1, 23, color, 'center');
  }
  text(c, label, x + w + 9, y + 2, 26, cream);
  const end = Math.round(x + w + 9 + c.measureText(label).width);
  if (click) ui.targets.push({ x: x - 4, y: y - 19, w: end - x + 8, h: 38, action: action === 'choose' ? 'accept' : action });
  return end;
}

export function ribbon(c, ui, row, i, x, y, w, h, font = 32) {
  const active = ui.index === i;
  const done = row.issue === 'Learned';
  const color = active ? gold : done ? mint : row.issue ? '#97a5a6' : cream;
  if (active) {
    frame(c, x, y, w, h, true, '#532820');
    diamond(c, x + 20, y + h / 2, 7, gold);
  } else {
    rect(c, x + 6, y + 2, w - 12, h - 3, '#292727');
  }
  text(c, row.name, x + 39, y + h / 2 + 2, font, color);
  if (row.value) text(c, row.value, x + w - 28, y + h / 2 + 2, font, active ? gold : mint, 'right');
  if (done) text(c, 'Done', x + w - 22, y + h / 2 + 2, 24, mint, 'right');
  ui.targets.push({ index: i, x, y, w, h });
}
