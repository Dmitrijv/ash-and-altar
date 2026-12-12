const SAVE = 'ash-altar.run.v1';
const SETTINGS = 'ash-altar.settings.v1';

function read(key) {
  try {
    return JSON.parse(localStorage.getItem(key));
  } catch {
    return null;
  }
}

function write(key, data) {
  try {
    localStorage.setItem(key, JSON.stringify(data));
    return true;
  } catch {
    return false;
  }
}

export function loadSettings() {
  return { volume: 6, hints: true, flashes: true, shapes: false, ...read(SETTINGS) };
}

export function saveSettings(options) {
  write(SETTINGS, options);
}

export function saveGame(s) {
  return write(SAVE, { ...s, effects: [], sounds: [], hearth: undefined });
}

export function loadGame() {
  const s = read(SAVE);
  if (!s?.hero || !s.map?.tiles || !Array.isArray(s.buildings)) return null;
  if (s.status === 'won') {
    s.status = 'playing';
    s.endless = true;
  }
  if (s.status !== 'playing') return null;
  s.previousWeather ??= s.weather;
  s.weatherSince ??= s.elapsed;
  s.hearth = s.buildings.find(b => b.kind === 'fire') || null;
  return s;
}
