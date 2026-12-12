import { BUILD_RADIUS, TILE } from '../game/data.js';
import { cast, dodge } from '../game/combat.js';
import { build, suggestedSite } from '../game/colony.js';
import { center, distance } from '../game/movement.js';
import { announce, createGame } from '../game/state.js';
import { loadGame, loadSettings, saveGame, saveSettings } from '../storage.js';
import { interact, menu, tabs } from './menus.js';

const offsets = { left: [-1, 0], right: [1, 0], up: [0, -1], down: [0, 1] };
const newSeed = () => 100000 + Math.floor(Math.random() * 900000);
const wrap = (i, n) => (i + n) % n;

export class Controller {
  constructor(audio, seed = null) {
    this.audio = audio;
    this.initialSeed = seed;
    this.options = loadSettings();
    this.audio.setVolume(this.options.volume / 10);
    this.save = loadGame();
    this.game = null;
    this.move = { x: 0, y: 0 };
    this.targets = [];
    this.pad = false;
    this.speed = 1;
    this.camera = { x: 0, y: 0 };
    this.open('title');
  }

  open(panel) {
    this.panel = panel;
    this.targets = [];
    this.index = 0;
    this.tab = 0;
    this.errorTime = 0;
    if (panel === 'select') this.seed = this.initialSeed ?? newSeed();
    if (panel === 'pause' || panel === 'won' || panel === 'lost') this.persist();
    this.rows = menu(this);
  }

  persist() {
    if (!this.game || saveGame(this.game)) return true;
    this.error('Browser storage unavailable. Journey unsaved.');
    return false;
  }

  toTitle() {
    if (!this.persist() && this.game.status === 'playing') return this.open('discard');
    this.leave();
  }

  leave() {
    this.game = null;
    this.save = loadGame();
    this.open('title');
  }

  begin(hero) {
    this.hero = hero;
    if (this.save) this.open('replace');
    else this.startFresh();
  }

  startFresh(hero = this.hero, seed = this.seed) {
    this.start(createGame(seed, hero));
  }

  start(s) {
    this.game = s;
    this.speed = 1;
    this.save = null;
    this.open('');
    this.audio.play('settle');
    this.persist();
  }

  pause() {
    if (this.game && !this.panel) this.open('pause');
    else if (this.game) this.persist();
  }

  focus(index) {
    if (index !== this.index) {
      this.index = index;
      this.errorTime = 0;
      this.audio.play('move');
    }
  }

  error(message) {
    this.errorTime = 2.4;
    this.errorText = message;
    this.audio.play('error');
  }

  resolve(issue) {
    if (issue) return this.error(issue);
    this.open('');
  }

  adjust(delta) {
    const o = this.options;
    if (this.index === 0) return this.volume(o.volume + delta);
    if (this.index === 1) o.hints = !o.hints;
    if (this.index === 2) o.flashes = !o.flashes;
    if (this.index === 3) o.shapes = !o.shapes;
    saveSettings(o);
    this.rows = menu(this);
    this.audio.play('move');
  }

  volume(value) {
    this.options.volume = Math.max(0, Math.min(10, value));
    this.audio.setVolume(this.options.volume / 10);
    saveSettings(this.options);
    this.rows = menu(this);
    this.audio.play('move');
  }

  fullscreen() {
    const request = document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen?.();
    if (!request) return this.error('Full screen unavailable');
    request.then(() => { this.rows = menu(this); }).catch(() => this.error('Use F or the browser full screen key'));
  }

  place(kind) {
    this.cursor = { ...suggestedSite(this.game), kind };
    this.open('place');
  }

  moveSite(x, y) {
    const s = this.game;
    if (x < 0 || x >= s.map.cols * TILE || y < 0 || y >= s.map.rows * TILE) return;
    if (distance({ x, y }, s.hearth) > BUILD_RADIUS + TILE) return;
    Object.assign(this.cursor, { x, y });
    this.errorTime = 0;
  }

  point(x, y) {
    this.moveSite(center(this.camera.x + x / 2), center(this.camera.y + y / 2));
  }

  back() {
    this.audio.play('back');
    if (this.panel === 'place') return this.open('build');
    if (['settings', 'guide'].includes(this.panel)) return this.open(this.game ? 'pause' : 'title');
    if (['lost', 'won', 'title'].includes(this.panel)) return;
    this.open(this.game ? '' : 'title');
  }

  play(name) {
    const s = this.game;
    if (name === 'pause' || (name === 'back' && !this.pad)) return this.pause();
    if (name === 'dodge' || name === 'back') return dodge(s, this.move);
    if (name === 'map') return this.open('map');
    if (name === 'accept') return interact(this);
    if (!s.hearth) return this.error('Light the hearth first');
    if (name === 'rally') {
      if (!s.people.some(p => p.kind !== 'settler')) return this.error('Train soldiers at the Barracks first');
      s.rally = !s.rally;
      announce(s, s.rally ? 'Troops rallied to your side' : 'Troops guarding the hearth');
    }
    if (name === 'speed') this.speed = this.speed === 1 ? 2 : 1;
    if (name === 'build' || name === 'council') this.open(name);
    if (name === 'power') {
      const issue = cast(s);
      if (issue) this.error(issue);
    }
  }

  action(name) {
    if (name === 'full') return this.fullscreen();
    if (!this.panel) return this.play(name);
    if (name === 'back' || (name === 'pause' && this.panel === 'pause')) return this.back();
    const dir = offsets[name];
    const delta = dir ? dir[0] + dir[1] : 0;
    if (this.panel === 'place') {
      if (dir) {
        const c = this.cursor;
        const x = c.x + dir[0] * TILE;
        const y = c.y + dir[1] * TILE;
        this.moveSite(x, y);
      }
      if (name === 'accept') {
        const c = this.cursor;
        const result = build(this.game, c.kind, c);
        if (result) return this.error(result);
        this.open('');
        if (c.kind === 'farm') this.openFarm(this.game.buildings.at(-1));
      }
      return;
    }
    if (this.panel === 'map' && (name === 'map' || name === 'accept')) return this.back();
    if (this.panel === 'guide' && name === 'accept') return this.back();
    if (this.panel === 'select' && name === 'build') {
      this.seed = newSeed();
      return this.audio.play('move');
    }
    if (['council', 'guide'].includes(this.panel) && (dir?.[0] || name === 'council' || name === 'map')) {
      this.tab = wrap(this.tab + (delta || (name === 'map' ? 1 : -1)), tabs.length);
      this.index = 0;
      this.rows = menu(this);
      return this.audio.play('move');
    }
    if (this.panel === 'settings' && dir?.[0]) return this.adjust(delta);
    if (delta && this.rows.length) return this.focus(wrap(this.index + delta, this.rows.length));
    const selected = this.rows[this.index];
    if (name !== 'accept' || !selected) return;
    if (selected.issue) return this.error(selected.issue);
    this.audio.play('confirm');
    selected.action();
  }

  openFarm(plot) {
    this.plot = plot;
    this.open('farm');
  }
}
