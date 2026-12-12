// Bake the browser's original instruments, convolution and room tails into native audio.
import { once } from 'node:events';
import { mkdir } from 'node:fs/promises';
import { spawn } from 'node:child_process';
import { chromium } from 'playwright-core';
import { serve } from './server.js';

const themes = ['title', 'day', 'night'];
const ambience = ['wind', 'rain', 'fire'];
const cues = ['move', 'confirm', 'back', 'error', 'settle', 'arrival', 'dusk', 'dawn', 'power',
  'altar', 'win', 'lose', 'research', 'train', 'build', 'gather', 'shoot', 'hit', 'hurt', 'thunder'];

async function render({ name, theme, ambient }) {
  const { createMixer } = await import('/src/audio/mixer.js');
  const { scoreStep, BAR_PULSES } = await import('/src/audio/score.js');
  const { createEffects } = await import('/src/audio/effects.js');
  const rate = 44100;
  let seed = 4171;
  Math.random = () => ((seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296);
  const pulses = BAR_PULSES * 8 * 4;
  const pulse = theme ? scoreStep(() => {}, name, 0, 0) : 0;
  const seconds = theme ? pulse * pulses : ambient ? 24 : 10;
  const frames = Math.round(seconds * rate);
  const ctx = new OfflineAudioContext(2, frames + (theme ? 12 * rate : ambient ? rate : 0), rate);
  const mix = createMixer(ctx, 1);
  if (theme) {
    for (let i = 0; i < pulses; i++) scoreStep(mix.scoreTone, name, i, i * pulse);
  } else if (ambient) {
    mix[name].value = 0.25;
  } else if (name === 'bell') {
    // Let the two slightly separated bronze partials beat against each other.
    mix.effectTone('bell', 38, 0, 5.2, 0.125);
    mix.effectTone('bell', 50, 0, 4.5, 0.11, -0.15);
    mix.effectTone('bell', 50.16, 0.007, 3.9, 0.085, 0.15);
    mix.effectTone('bell', 53.1, 0, 2.8, 0.058);
    mix.effectTone('bell', 69.2, 0, 1.4, 0.048);
    mix.rustle(1800, 0, 0.08, 0.08);
  } else if (name === 'herald') {
    // The score's falling E-flat to D, with the upper harmonics carrying the call.
    const partials = new Float32Array([0, 0.36, 1, 0.82, 0.53, 0.27, 0.14, 0.06, 0.09, 0.04]);
    const brass = ctx.createPeriodicWave(new Float32Array(partials.length), partials);
    for (const [note, at, length] of [[39, 0, 0.72], [38, 0.81, 1.36]]) {
      const horn = ctx.createOscillator();
      horn.setPeriodicWave(brass);
      horn.frequency.value = 440 * 2 ** ((note - 69) / 12);
      const end = at + length;
      horn.detune.setValueAtTime(-43, at);
      horn.detune.linearRampToValueAtTime(6, at + 0.14);
      horn.detune.linearRampToValueAtTime(-5, end - 0.24);
      const breath = ctx.createGain();
      horn.connect(breath).connect(ctx.destination);
      breath.gain.setValueAtTime(0, at);
      breath.gain.linearRampToValueAtTime(0.18, at + 0.14);
      breath.gain.linearRampToValueAtTime(0.14, end - 0.24);
      for (let i = 1; i <= 8; i++) {
        const time = end - 0.24 + i * 0.03;
        horn.detune.linearRampToValueAtTime(-5 * i + 19 * (Math.random() - 0.5), time);
        breath.gain.linearRampToValueAtTime((0.1 + 0.08 * Math.random()) * (1 - i / 8), time);
      }
      horn.start(at);
      horn.stop(end);
      mix.rustle(950, at, 0.24, 0.08);
      mix.effectTone('bow', note, at, length + 0.86, 0.033);
    }
  } else if (name === 'toll') {
    mix.effectTone('bell', 62, 0, 3.2, 0.13);
    mix.effectTone('bell', 74, 0, 1.5, 0.06);
    // Stagger the three voices, emphasizing the resonances of an open vowel.
    for (const [note, at, pan] of [[50, 0, 0], [57, 0.07, -0.32], [65, 0.14, 0.32]]) {
      const pitch = 440 * 2 ** ((note - 69) / 12);
      const voice = ctx.createOscillator();
      const partials = new Float32Array(24);
      for (let h = 1; h < partials.length; h++) {
        const resonance = (hz, width) => Math.exp(-(((h * pitch - hz) / width) ** 2));
        partials[h] = (1 + 4 * resonance(690, 130) + 2 * resonance(1140, 155)) / h;
      }
      voice.setPeriodicWave(ctx.createPeriodicWave(new Float32Array(partials.length), partials));
      voice.frequency.value = pitch;
      const amplitude = ctx.createGain();
      const position = ctx.createStereoPanner();
      position.pan.value = pan;
      voice.connect(amplitude).connect(position).connect(ctx.destination);
      amplitude.gain.setValueAtTime(0, at);
      amplitude.gain.linearRampToValueAtTime(0.097, at + 0.38);
      amplitude.gain.linearRampToValueAtTime(0.04, at + 2.4);
      amplitude.gain.linearRampToValueAtTime(0, 4);
      for (let i = 0; i < 40; i++) voice.detune.linearRampToValueAtTime(i % 2 ? 10 : -10, at + i * 0.1);
      voice.start(at);
      voice.stop(4);
    }
  } else if (name === 'owl') {
    mix.scoreTone('bell', 70, 0, 0.74, 0.021, 0, -4);
    mix.scoreTone('bell', 72, 0.29, 1.3, 0.018, 0, -4);
  } else if (name === 'spark') {
    for (let i = 0; i < 3; i++) mix.rustle(2600 + Math.random() * 3600, i * 0.06, 0.034, 0.046);
  } else {
    createEffects(mix.effectTone, mix.rustle)(name, 0);
  }
  const buffer = await ctx.startRendering();
  let end = 0;
  const samples = new Float32Array(frames * 2);
  for (let c = 0; c < 2; c++) {
    const data = buffer.getChannelData(c);
    // Fold sustained notes across the loop. Crossfade the independent weather beds.
    for (let i = 0; i < frames; i++) {
      let v = data[i];
      if (i + frames < data.length) {
        const t = i / rate * Math.PI / 2;
        v = ambient ? v * Math.sin(t) + data[i + frames] * Math.cos(t) : v + data[i + frames];
      }
      if (!Number.isFinite(v) || Math.abs(v) >= 1) throw Error('Invalid sample in ' + name);
      if (Math.abs(v) > 0.00001) end = Math.max(end, i);
      samples[i * 2 + c] = v;
    }
  }
  if (!end) throw Error('Empty track ' + name);
  const length = theme || ambient ? frames : Math.min(frames, end + rate / 4);
  const bytes = new Uint8Array(samples.buffer, 0, length * 8);
  let chunk = '';
  for (let i = 0; i < bytes.length; i += 32768) {
    chunk += String.fromCharCode(...bytes.subarray(i, i + 32768));
    if (chunk.length >= 1048576) {
      await window.writePCM(btoa(chunk));
      chunk = '';
    }
  }
  if (chunk) await window.writePCM(btoa(chunk));
  return length / rate;
}

await mkdir('godot/audio/tracks', { recursive: true });
const browser = await chromium.launch({ channel: process.env.BROWSER || 'chrome' });
const server = serve(0);
try {
  await once(server, 'listening');
  const page = await browser.newPage();
  await page.goto('http://127.0.0.1:' + server.address().port + '/src/audio.js');
  let encoder;
  await page.exposeFunction('writePCM', async base64 => {
    if (!encoder.stdin.write(Buffer.from(base64, 'base64'))) await once(encoder.stdin, 'drain');
  });
  for (const name of [...cues, 'bell', 'toll', 'herald', 'spark', 'owl', ...ambience, ...themes]) {
    if (process.argv.length > 2 && !process.argv.slice(2).includes(name)) continue;
    encoder = spawn(process.env.FFMPEG || 'ffmpeg', ['-loglevel', 'error', '-y', '-f', 'f32le',
      '-ar', '44100', '-ac', '2', '-i', 'pipe:0', '-c:a', 'libvorbis', '-q:a', '5',
      '-fflags', '+bitexact', 'godot/audio/tracks/' + name + '.ogg'], { stdio: ['pipe', 'ignore', 'inherit'] });
    const exit = once(encoder, 'close');
    try {
      const seconds = await page.evaluate(render, { name, theme: themes.includes(name), ambient: ambience.includes(name) });
      console.log(name, seconds.toFixed(2));
    } finally {
      encoder.stdin.end();
      if ((await exit)[0]) throw Error('Audio encoding failed for ' + name);
    }
  }
} finally {
  await browser.close();
  server.close();
}
