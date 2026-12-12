import { drawActor, drawBuilding } from '../art/sprites.js';
import { BUILDINGS } from '../game/data.js';

export const ink = '#101b26';
export const cream = '#fff2cd';
export const gold = '#ffcd72';
export const mint = '#a2e3bf';
export const muted = '#b7c8c0';
export const coral = '#ff967b';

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

export function rule(c, x, y, w, color = '#b88952') {
  rect(c, x, y, w, 2, color);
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
  cut(c, x - 2, y - 2, w + 4, h + 7, '#050e17cf', 8);
  cut(c, x, y, w, h, active ? '#f7be68' : '#98754e', 7);
  cut(c, x + 2, y + 2, w - 4, h - 4, color, 6);
  rect(c, x + 10, y + 3, w - 20, 2, active ? '#ffcc753a' : '#9cbeba1e');
  if (w >= 200 && h >= 80) {
    for (const i of [x + 7, x + w - 7]) {
      for (const j of [y + 7, y + h - 7]) diamond(c, i, j, 3, '#edbb71');
    }
  }
}

const art = {
  wood: ['...bbba..','..bccaab.','.bccbaaa.','baaabaab.','bcbbbaa..','badab..b.','badab.bca','.bbb.baba','......bb.'],
  stone: ['.........','...ccd...','..ccdda..','.ccddaab.','.cddaabb.','ddaaabbbd','aaabbbdda','.bbbaaaa.','.........'],
  food: ['.....bb..','..a.bba..','...a.a...','.bcdddaa.','bcdddddaa','bcdddddaa','.bddddaa.','.bdddaaa.','..aa.aa..'],
  relic: ['....c....','...cdc...','..cddda..','.cdddaaa.','cdddbaaab','.dddbbaa.','..ddaba..','...dba...','....a....'],
  people: ['...ccc...','..ccccc..','..ddcdd..','...ddd...','.bbaaabb.','bbccaccbb','bacccccab','.acccccb.','..bbabb..'],
  sun: ['....d....','.d.....d.','...ddd...','..dcccd..','d.dcccd.d','..dcccd..','...ddd...','.d.....d.','....d....'],
  moon: ['...ddd...','..dca....','.dca...c.','dcaa.....','dcaa.....','dccaa...a','.dccaaaa.','..dccca..','...ddd...'],
  fire: ['....d....','....dd...','...add...','.a.addd..','.addddda.','adddcddd.','addccdda.','.ddccda..','..acca...'],
};
const palettes = {
  wood: ['#9a5832','#cd8544','#eda963','#ffe1a0'],
  stone: ['#8895ad','#555d7a','#dfebf1','#b3c9d3'],
  food: ['#ad3442','#8ecd62','#fff4ba','#fa7053'],
  relic: ['#9963d8','#663773','#fff3ff','#e9a1fa'],
  people: ['#418c91','#479d91','#91e0ca','#fce0a7'],
  moon: ['#749dd6','','#e7faff','#b5dfff'],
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

export function preview(c, kind, x, y, t) {
  if (art[kind]) return icon(c, kind, x, y, 7);
  c.save();
  c.translate(x, y);
  c.imageSmoothingEnabled = false;
  const building = BUILDINGS[kind];
  const size = building ? 2 : 4;
  c.scale(size, size);
  if (building) drawBuilding(c, { kind, x: 0, y: kind === 'tower' ? 21 : 12 }, t);
  else drawActor(c, { kind, x: 0, y: 9 }, t);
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
  c.fillStyle = '#0c141f';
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
    cut(c, x + 2, y - 12, w - 4, 25, '#18232c', 2);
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
    frame(c, x, y, w, h, true, '#34312b');
    diamond(c, x + 20, y + h / 2, 7, gold);
  } else {
    rect(c, x + 6, y + 2, w - 12, h - 3, '#22313c');
  }
  text(c, row.name, x + 39, y + h / 2 + 2, font, color);
  if (row.value) text(c, row.value, x + w - 28, y + h / 2 + 2, font, active ? gold : mint, 'right');
  if (done) text(c, 'Done', x + w - 22, y + h / 2 + 2, 24, mint, 'right');
  ui.targets.push({ index: i, x, y, w, h });
}
