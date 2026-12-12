import { createEffects } from './audio/effects.js';
import { createMixer } from './audio/mixer.js';
import { BAR_PULSES, scoreStep } from './audio/score.js';

const ambience = {
  clear: { wind: 0.085, rain: 0 },
  rain:  { wind: 0.085, rain: 0.052 },
  snow:  { wind: 0.12, rain: 0 },
  storm: { wind: 0.23, rain: 0.094 },
};

export function createAudio() {
  let context;
  let mixer;
  let effects;
  let volume = 0.6;
  let theme;
  const steps = { title: 0, day: 0, night: 0 };
  let nextNote = 0;
  let nextOwl = 12;
  let nextSpark = 0;
  const previous = {};

  function unlock() {
    if (!globalThis.AudioContext || document.hidden) return;
    if (!context) {
      try {
        context = new AudioContext();
      } catch {
        // Continue silently if the device has no available audio output.
        return;
      }
      mixer = createMixer(context, volume);
      effects = createEffects(mixer.effectTone, mixer.rustle);
      document.addEventListener('visibilitychange', () => {
        if (document.hidden) context.suspend().catch(() => {});
        else unlock();
      });
    }

    // A browser may wait for a keyboard or pointer gesture before resuming.
    if (context.state === 'suspended') context.resume().catch(() => {});
  }

  function setVolume(value) {
    volume = Math.min(1, Math.max(0, value));
    if (!context) return;
    const now = context.currentTime;
    const gain = mixer.master;
    gain.cancelScheduledValues(now);
    gain.setValueAtTime(gain.value, now);
    gain.linearRampToValueAtTime(volume, now + 0.025);
  }

  function play(name) {
    if (context?.state === 'running' && volume && !document.hidden) effects(name, context.currentTime);
  }

  function update({ screen, weather = 'clear', previousWeather = weather, weatherBlend = 1, night, nearFire }) {
    if (!context || context.state !== 'running' || document.hidden) return;
    const now = context.currentTime;
    const menu = screen === 'title' || screen === 'select';
    const active = screen === 'game' || menu;
    const intensity = active ? 1 : 0.25;

    const screenChanged = screen !== previous.screen;
    if (screenChanged || weather !== previous.weather || weatherBlend !== previous.weatherBlend) {
      const from = ambience[previousWeather];
      const to = ambience[weather];
      const wind = from.wind + (to.wind - from.wind) * weatherBlend;
      const rain = from.rain + (to.rain - from.rain) * weatherBlend;
      mixer.wind.setTargetAtTime(wind * intensity, now, 0.24);
      mixer.rain.setTargetAtTime(rain * intensity, now, 0.24);
      previous.weather = weather;
      previous.weatherBlend = weatherBlend;
    }
    if (screenChanged || nearFire !== previous.nearFire) {
      mixer.fire.setTargetAtTime(nearFire ? 0.068 * intensity : 0, now, 0.3);
      mixer.music.setTargetAtTime(active ? 1 : 0, now, 0.42);
      previous.screen = screen;
      previous.nearFire = nearFire;
    }
    if (!active || !volume) return;

    // Resume each theme at a bar boundary so successive dawns sound different.
    const currentTheme = menu ? 'title' : night ? 'night' : 'day';
    if (theme !== currentTheme) {
      theme = currentTheme;
      steps[theme] = Math.ceil(steps[theme] / BAR_PULSES) * BAR_PULSES;
      nextNote = now;
    }
    // Schedule on the audio clock. Skip stalls without a burst.
    if (nextNote < now + 0.12) {
      const at = Math.max(now, nextNote);
      nextNote = at + scoreStep(mixer.scoreTone, theme, steps[theme]++, at);
    }

    if (nearFire && now >= nextSpark) {
      const sparks = 1 + Math.floor(Math.random() * 4);
      for (let i = 0; i < sparks; i++) {
        const at = now + i * Math.random() * 0.09;
        mixer.rustle(2600 + Math.random() * 3600, at, 0.034, 0.02 + Math.random() * 0.054);
      }
      nextSpark = now + 0.08 + Math.random() * 1.3;
    }
    if (night && weather === 'clear' && weatherBlend === 1 && now >= nextOwl) {
      const pan = Math.random() * 1.6 - 0.8;
      const pitch = 69 + Math.random() * 3;
      mixer.scoreTone('bell', pitch, now, 0.74, 0.021, pan, -4);
      mixer.scoreTone('bell', pitch + 2, now + 0.29, 1.3, 0.018, pan, -4);
      nextOwl = now + 13 + Math.random() * 17;
    }
  }

  return { unlock, update, play, setVolume };
}
