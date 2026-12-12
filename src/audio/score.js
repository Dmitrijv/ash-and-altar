// MIDI pitches, low to high. The common tones let a phrase change at dusk.
const chords = {
  Dm: [38, 53, 57, 64],
  F:  [41, 53, 60, 67],
  Bb: [34, 53, 57, 62],
  C:  [36, 52, 55, 62],
  Gm: [43, 53, 58, 62],
  Am: [33, 52, 55, 60],
  D:  [38, 50, 57, 62],
  Eb: [39, 51, 55, 62],
};

export const BAR_PULSES = 12;

// Two three-note answers per bar. Zero is a rest.
const scores = {
  title: {
    pulse: 0.32,
    bars: ['Dm', 'Bb', 'F', 'C', 'Gm', 'Dm', 'Bb', 'Am'],
    melody: [
      [69, 72, 74, 76, 77, 0], [74, 0, 72, 69, 65, 0],
      [67, 69, 72, 0, 69, 0],  [67, 0, 0, 64, 0, 0],
      [65, 67, 70, 74, 0, 0],  [69, 0, 67, 65, 64, 0],
      [62, 65, 69, 72, 69, 0], [64, 0, 0, 0, 0, 0],
    ],
  },
  day: {
    pulse: 0.29,
    bars: ['F', 'C', 'Dm', 'Bb', 'F', 'Gm', 'C', 'C'],
    melody: [
      [0, 69, 72, 79, 77, 0], [76, 0, 72, 74, 0, 0],
      [0, 69, 65, 64, 65, 0], [62, 0, 0, 0, 0, 0],
      [0, 65, 69, 72, 77, 0], [74, 0, 72, 70, 0, 0],
      [67, 69, 72, 76, 74, 0], [67, 0, 0, 0, 0, 0],
    ],
  },
  night: {
    pulse: 0.38,
    bars: ['D', 'Eb', 'Gm', 'D', 'Dm', 'Gm', 'Eb', 'D'],
    melody: [
      [62, 0, 0, 0, 57, 0], [63, 0, 0, 62, 0, 0],
      [58, 0, 0, 0, 55, 0], [57, 0, 0, 0, 0, 0],
      [0, 0, 57, 65, 0, 0], [67, 0, 0, 62, 0, 0],
      [63, 0, 0, 55, 0, 0], [50, 0, 0, 0, 0, 0],
    ],
  },
};

export function scoreStep(tone, theme, step, at) {
  const { pulse, bars, melody } = scores[theme];
  const bar = Math.floor(step / BAR_PULSES) % bars.length;
  const verse = Math.floor(step / (BAR_PULSES * bars.length)) % 4;
  const beat = step % BAR_PULSES;
  const chord = chords[bars[bar]];
  const night = theme === 'night';

  if (beat === 0) {
    tone('bow', chord[0], at, pulse * 15, 0.082);
    for (let i = 1; i < chord.length; i++) {
      tone('bow', chord[i], at + i * 0.08, pulse * 14, 0.035, i % 2 ? -0.5 : 0.5);
    }
  }

  // Alternate a picked accompaniment with open space for forest sounds.
  if (verse !== 3 && beat % 3 === 0) {
    const note = chord[[1, 2, 3, 2][beat / 3]];
    tone('lute', night ? note - 12 : note, at, 2.2, 0.073, -0.31);
  }

  if (beat % 2 === 0 && verse % 2 === 0) {
    const note = melody[bar][beat / 2];
    if (note) tone(verse === 0 ? 'lute' : 'bell', note, at, night ? 4 : 2.8, 0.094, 0.25);
  }
  return pulse;
}
