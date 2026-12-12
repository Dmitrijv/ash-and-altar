export const BAR_PULSES = 12;

// Each line has two bowed notes and twelve pulses of picked strings.
// The falling E-flat to D returns in all three themes.
const scores = {
  title: {
    pulse: 0.39,
    bars: [
      [38, 45, [50, 0, 0, 57, 0, 0, 63, 62, 0, 0, 0, 0]],
      [38, 46, [ 0, 0, 53, 0, 0, 0, 51, 0, 0, 50, 0, 0]],
      [36, 43, [48, 0, 0, 55, 0, 58, 60, 0, 0, 0, 58, 0]],
      [33, 45, [57, 0, 0, 0, 0, 0,  0, 0, 0, 0, 0, 0]],
      [38, 53, [50, 0, 0, 57, 0, 0, 63, 62, 0, 65, 0, 0]],
      [34, 41, [ 0, 0, 62, 0, 0, 0, 58, 0, 0, 57, 0, 0]],
      [39, 43, [51, 0, 0, 55, 0, 0, 58, 0, 0, 55, 0, 0]],
      [38, 45, [53, 0, 0, 0, 51, 0, 50, 0, 0, 0, 0, 0]],
    ],
  },
  day: {
    pulse: 0.34,
    bars: [
      [38, 50, [45, 0, 53, 57, 0, 0, 62, 0, 60, 57, 0, 0]],
      [36, 43, [48, 0,  0, 55, 0, 0,  0, 0, 51, 50, 0, 0]],
      [34, 41, [46, 0, 53, 58, 0, 0, 62, 0, 65, 63, 0, 0]],
      [38, 45, [62, 0,  0,  0, 0, 0, 57, 0,  0, 53, 0, 0]],
      [43, 50, [43, 0, 50, 55, 0, 0, 58, 0, 57, 55, 0, 0]],
      [39, 46, [51, 0,  0,  0, 0, 0, 55, 0, 58, 60, 0, 0]],
      [33, 45, [45, 0, 52, 57, 0, 0, 61, 0, 64, 61, 0, 0]],
      [38, 53, [62, 0,  0,  0, 0, 0,  0, 0,  0,  0, 0, 0]],
    ],
  },
  night: {
    pulse: 0.265,
    bars: [
      [38, 45, [38, 0, 0, 45, 0, 0, 51, 0, 50, 0, 0, 0]],
      [38, 46, [38, 0, 0, 46, 0, 0, 51, 0, 50, 0, 0, 0]],
      [39, 46, [39, 0, 0, 46, 0, 0, 55, 0, 51, 0, 0, 0]],
      [38, 45, [38, 0, 0,  0, 0, 0,  0, 0,  0, 0, 0, 0]],
      [38, 50, [38, 0, 0, 45, 0, 0, 51, 0, 50, 0, 0, 0]],
      [41, 48, [41, 0, 0, 48, 0, 0, 56, 0, 53, 0, 0, 0]],
      [39, 46, [39, 0, 0, 46, 0, 0, 55, 0, 51, 0, 0, 0]],
      [33, 45, [33, 0, 0,  0, 0, 0, 46, 0, 45, 0, 0, 0]],
    ],
  },
};

export function scoreStep(tone, theme, step, at) {
  const { pulse, bars } = scores[theme];
  const bar = Math.floor(step / BAR_PULSES) % bars.length;
  const verse = Math.floor(step / (BAR_PULSES * bars.length)) % 4;
  const beat = step % BAR_PULSES;
  const [bass, tenor, melody] = bars[bar];
  const night = theme === 'night';

  if (!beat) {
    tone('bow', bass, at, pulse * 17, 0.085, -0.12);
    if (verse !== 1 || bar % 2) {
      tone('bow', tenor, at + pulse, pulse * 15, 0.047, 0.4);
    }
    if (theme === 'title' && bar % 4 === 0) tone('drum', 38, at, 2.5, 0.13);
  }

  // Thin out the second pass, then let a bowed line answer the lute.
  const note = melody[beat];
  if (note && (verse !== 1 || beat % 3 === 0)) {
    if (verse === 2 && beat === 6) {
      tone('bow', note, at, pulse * 9, 0.067, 0.27);
    } else {
      const accent = beat % 3 === 0 ? 0.14 : 0.093;
      tone('lute', note, at + (beat % 2 ? 0.025 : 0), night ? 1.65 : 3.2, accent, -0.31);
    }
  }

  if (night) {
    if (!beat) tone('drum', 38, at, 1.8, 0.16);
    if (beat === 7 || (beat === 10 && bar % 2)) tone('drum', 45, at, 1, 0.086, 0.22);
  } else if (verse === 3 && beat === 9) {
    tone('lute', bass + 12, at, 2.3, 0.081, 0.35);
  }
  return pulse;
}
