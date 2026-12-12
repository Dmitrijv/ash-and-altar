// Short musical cues share the score's D minor scale.
const cues = {
  //        voice   pitches               spacing  length  gain
  move:     ['lute', [65],                   0,     0.22, 0.06],
  confirm:  ['lute', [69, 74],               0.06,  0.52, 0.09],
  back:     ['lute', [62, 57],               0.06,  0.45, 0.08],
  error:    ['lute', [42, 41],               0.09,  0.32, 0.1],
  settle:   ['bell', [50, 57, 65, 69, 74],   0.13,  2.8,  0.12],
  arrival:  ['lute', [62, 69, 67],           0.16,  1.7,  0.13],
  dusk:     ['bow',  [50, 57, 63, 62],       0.48,  2.6,  0.085],
  dawn:     ['bell', [53, 60, 65, 69],       0.34,  2.8,  0.13],
  power:    ['bell', [62, 65, 69, 74, 81],   0.07,  1.8,  0.11],
  altar:    ['bow',  [62, 51, 45, 38],       0.27,  3.6,  0.1],
  win:      ['bell', [53, 60, 65, 69, 72, 77], 0.21, 4,   0.16],
  lose:     ['bow',  [62, 57, 53, 50, 38],   0.42,  3,    0.1],
  research: ['bell', [65, 69, 72],           0.11,  1.3,  0.12],
  train:    ['lute', [50, 57, 62],           0.1,   1,    0.15],
};

const cooldowns = { gather: 0.28, hit: 0.14, shoot: 0.21, hurt: 0.34, thunder: 1.6 };

export function createEffects(tone, rustle) {
  const last = new Map();
  return function play(name, at) {
    const previous = last.get(name);
    if (previous !== undefined && at - previous < (cooldowns[name] ?? 0.065)) return;
    last.set(name, at);

    const cue = cues[name];
    if (cue) {
      const [voice, notes, spacing, length, gain] = cue;
      notes.forEach((note, i) => tone(voice, note, at + i * spacing, length, gain));
      return;
    }

    const pitch = Math.random() * 3;
    const pan = Math.random() - 0.5;
    switch (name) {
      case 'build':
        for (const delay of [0, 0.13]) {
          rustle(2300, at + delay, 0.19, 0.36);
          tone('lute', 56 - delay * 40, at + delay, 0.22, 0.18, 0, -8);
        }
        break;
      case 'gather':
        rustle(2400, at, 0.18, 0.16, pan);
        tone('lute', 52 + pitch, at, 0.25, 0.08, pan, -4);
        break;
      case 'shoot':
        rustle(4200, at, 0.35, 0.17, pan);
        tone('lute', 65 + pitch, at, 0.22, 0.05, pan, -14);
        break;
      case 'hit':
        rustle(1800, at, 0.23, 0.32, pan);
        tone('lute', 50 + pitch, at, 0.22, 0.16, pan, -12);
        break;
      case 'hurt':
        rustle(1100, at, 0.47, 0.35);
        tone('lute', 46, at, 0.58, 0.19, 0, -10);
        break;
      case 'thunder':
        rustle(1100, at, 0.65, 0.5, pan);
        rustle(240, at + 0.06, 2, 1.2, pan);
        rustle(135, at + 0.28, 4.6, 1.45, -pan);
        rustle(170, at + 0.92, 3.4, 1.05, pan);
        break;
    }
  };
}
