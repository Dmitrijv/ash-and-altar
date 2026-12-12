import { BUILDINGS, DUSK, HEROES, MEAL, REPAIR, RESOURCES, UNITS } from '../game/data.js';
import { assign, build, findWork, locked, missing, release, repair, research, sacrifice, techError, train, welcome } from '../game/colony.js';
import { capacity, employedAt, heroData, idle, worker } from '../game/state.js';
import { center, distance, nearest } from '../game/movement.js';
import { exportJourney } from '../storage.js';

export const tabs = ['Work', 'People', 'Research'];
export const heroKeys = Object.keys(HEROES);

export function nearby(s) {
  if (!s.hearth) return { label: 'Light the hearth' };
  const b = nearest(s.hero, [s.altar, ...s.buildings], 37);
  const n = nearest(s.hero, s.map.nodes.filter(n => n.amount), 32);
  const visitor = s.visitor?.waiting && distance(s.hero, s.visitor) <= 35 ? s.visitor : null;
  const target = visitor || nearest(s.hero, [b, n].filter(Boolean));
  if (!target) return null;
  let label = BUILDINGS[target.kind]?.name || RESOURCES[target.kind]?.name;
  if (target.kind === 'visitor') label = 'Speak to traveler';
  if (target.kind === 'farm' || n === target) {
    const p = worker(s, target);
    if (p) label = 'Recall ' + p.name;
    else if (target.kind === 'farm') label = 'Assign farmer';
    else label = RESOURCES[target.kind].verb + ' ' + label.toLowerCase();
  }
  return { target, label };
}

export function interact(ui) {
  const s = ui.game;
  const context = nearby(s);
  if (!context) return ui.open('council');
  if (!s.hearth) {
    const pos = { x: center(s.hero.x), y: center(s.hero.y) };
    const issue = build(s, 'fire', pos);
    if (issue) return ui.error(issue);
    // Make room for the fire without stepping outside its verified dry footprint.
    s.hero.x = pos.x - 18;
    s.hero.y = pos.y + 16;
    s.hero.dash = 0;
    return;
  }
  const t = context.target;
  if (t.kind === 'visitor') return ui.open('visitor');
  if (t.kind === 'altar') {
    if (s.sacrificed) return ui.error('The altar is silent');
    return ui.open('altar');
  }
  if (t.kind === 'barracks') return ui.open('train');
  if (t.kind === 'farm' || t.amount) {
    const p = worker(s, t);
    return ui.resolve(p ? release(s, p) : assign(s, t));
  }
  return ui.open('council');
}

const row = (name, action, detail, props) => ({ name, action, detail, ...props });

function construction(ui, s) {
  const kinds = ['farm', 'tower', 'barracks', 'house', heroData(s).building, 'shrine'];
  return kinds.map(kind => {
    const def = BUILDINGS[kind];
    const issue = locked(s, kind) || missing(s, def.cost);
    return row(def.name, () => ui.place(kind), def.text, { kind, cost: def.cost, issue });
  });
}

function work(ui, s) {
  const list = ['farm', 'wood', 'stone', 'berries', 'relic'].map(kind => {
    const target = findWork(s, kind);
    const farm = kind === 'farm';
    const name = farm ? 'Tend plantation' : RESOURCES[kind].verb + ' ' + RESOURCES[kind].name.toLowerCase();
    const detail = farm ? 'Keep one settler on each plot. Rain and Wildheart speed up growth.'
      : 'Send an idle settler to the closest free site. Goods count only when delivered to the hearth.';
    const issue = !target ? (farm ? 'No free plantations' : 'No free sites') : !idle(s).length ? 'No idle settlers' : '';
    return row(name, () => ui.resolve(assign(s, target)), detail, { kind, issue });
  });
  const barracks = s.buildings.some(b => b.kind === 'barracks');
  list.push(row('Train troops', () => ui.open('train'), 'Choose a guard or an archer to defend the settlement.',
    { kind: 'barracks', issue: barracks ? '' : 'Build a Barracks first' }));
  list.push(row('Mend hearth', () => ui.resolve(repair(s)), 'Restore 70 health to the hearth.',
    { kind: 'fire', cost: REPAIR, issue: s.hearth.hp >= s.hearth.maxHp ? 'Already at full health' : missing(s, REPAIR) }));
  if (s.visitor?.waiting) list.push(row('Meet traveler', () => ui.open('visitor'), 'Someone seeks shelter.', { kind: 'visitor' }));
  return list;
}

function roster(ui, s) {
  return s.people.map(p => {
    const job = p.job && employedAt(s, p);
    const role = job ? (job.kind === 'farm' ? 'Farmer' : RESOURCES[job.kind].name) : UNITS[p.kind]?.name || 'Idle';
    const soldier = p.kind !== 'settler';
    const issue = p.carrying ? 'Returning with cargo' : !job && !soldier ? 'Awaiting work' : '';
    const hunger = p.hunger >= MEAL ? 'Starving' : 'Fed';
    let detail = hunger + '   /   ' + Math.ceil(p.hp) + ' of ' + p.maxHp + ' health.';
    if (job && !p.carrying) detail += ' Select to recall this worker.';
    if (soldier) detail += ' Select to return to work. Training costs are lost.';
    return row(p.name + '   ·   ' + role, () => ui.resolve(release(s, p)), detail, { kind: p.kind, issue });
  });
}

function tech(ui, s) {
  return heroData(s).tech.map((def, i) => row(def.name, () => ui.resolve(research(s, i)), def.text,
    { cost: def.cost, issue: techError(s, i), tech: i }));
}

export function menu(ui) {
  const s = ui.game;
  const open = name => () => ui.open(name);
  const close = () => ui.open('');
  const title = () => ui.toTitle();
  switch (ui.panel) {
    case 'title':
      return [
        ...(ui.save ? [row('Continue', () => ui.start(ui.save))] : []),
        row('New Journey', open('select')), row('Field Guide', open('guide')), row('Settings', open('settings')),
      ];
    case 'select':
      return heroKeys.map(kind => row(HEROES[kind].name, () => ui.begin(kind)));
    case 'replace':
      return [row('Keep current journey', open('title')), row('Begin anew', () => ui.startFresh())];
    case 'discard':
      return [row('Resume', close), row('Leave without saving', () => ui.leave())];
    case 'pause':
      return [row('Resume', close), row('Field Guide', open('guide')), row('Settings', open('settings')), row('Save & return to title', title)];
    case 'settings':
      return [
        row('Sound', () => ui.volume((ui.options.volume + 1) % 11), '', { value: ui.options.volume * 10 + '%' }),
        row('Guidance', () => ui.adjust(1), '', { value: ui.options.hints ? 'On' : 'Off' }),
        row('Lightning flashes', () => ui.adjust(1), '', { value: ui.options.flashes ? 'On' : 'Off' }),
        row('Button prompts', () => ui.adjust(1), '', { value: ui.options.shapes ? 'Shapes' : 'ABXY' }),
        row('Full screen', () => ui.fullscreen(), '', { value: document.fullscreenElement ? 'On' : 'Off' }),
        ...(s || ui.save ? [row('Export journey', () => exportJourney(s || ui.save, ui.options))] : []),
        row('Back', () => ui.back()),
      ];
    case 'build': return construction(ui, s);
    case 'council': return [work, roster, tech][ui.tab](ui, s);
    case 'train':
      return ['guard', 'archer'].map(kind => {
        const unit = UNITS[kind];
        const description = kind === 'guard' ? 'Intercepts raiders in close combat. 115 health.' : 'Shoots from range, but has only 65 health.';
        const issue = !idle(s).length ? 'No idle settlers' : missing(s, unit.cost);
        return row(unit.name, () => ui.resolve(train(s, kind)), description, { kind, cost: unit.cost, issue });
      });
    case 'farm':
      return [
        row('Assign a farmer', () => ui.resolve(assign(s, ui.plot)), '', { issue: !idle(s).length ? 'No idle settlers' : '' }),
        row('Leave vacant', close),
      ];
    case 'visitor':
      return [
        row('Welcome in', () => ui.resolve(welcome(s, true)), '', { issue: s.people.length >= capacity(s) ? 'No beds. Build a cottage.' : '' }),
        row('Turn away', () => ui.resolve(welcome(s, false))), row('Decide later', close),
      ];
    case 'altar':
      return [
        row('Leave in peace', close),
        row('Offer ' + (idle(s)[0]?.name || 'a settler'), () => ui.resolve(sacrifice(s)), '',
          { issue: !idle(s).length || s.people.length < 2 ? 'Need a spare idle settler' : '' }),
      ];
    case 'lost':
      return [row('Try this valley again', () => ui.startFresh(s.hero.kind, s.seed)), row('Return to title', title)];
    case 'won':
      return [row('Keep playing', () => { s.endless = true; s.status = 'playing'; close(); }), row('Return to title', title)];
    default: return [];
  }
}

export function objective(s) {
  if (!s.hearth) return 'Find open ground for your hearth';
  if (s.people.some(p => p.hunger >= MEAL)) return 'Hungry settlers! Gather berries or grow food';
  if (s.enemies.length) return 'Defend the hearth  ·  ' + s.enemies.length + ' left';
  if (s.clock >= DUSK) return 'Hold until dawn';
  if (!s.buildings.some(b => b.kind === 'farm')) return 'Build a plantation to feed your settlers';
  if (!s.people.some(p => p.job && employedAt(s, p)?.kind === 'farm')) return 'Assign a farmer at the plantation or in Work';
  if (!s.buildings.some(b => b.kind === 'tower')) return 'Build a watchtower before nightfall';
  if (!s.tech.length) return 'Explore Research in the council';
  return s.endless ? 'Defend your settlement' : 'Survive three nights  ·  ' + (s.day - 1) + ' / 3';
}
