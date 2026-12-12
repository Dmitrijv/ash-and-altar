function noiseBuffer(ctx, seconds, decay = false) {
  const buffer = ctx.createBuffer(2, Math.ceil(ctx.sampleRate * seconds), ctx.sampleRate);
  for (let channel = 0; channel < 2; channel++) {
    const data = buffer.getChannelData(channel);
    for (let i = 0; i < data.length; i++) {
      const envelope = decay ? (1 - i / data.length) ** 4 : 1;
      data[i] = (2 * Math.random() - 1) * envelope;
    }
  }
  return buffer;
}

function wave(ctx, partials) {
  return ctx.createPeriodicWave(new Float32Array(partials.length), new Float32Array(partials));
}

export function createMixer(ctx, volume) {
  const master = ctx.createGain();
  master.gain.value = volume;
  master.connect(ctx.destination);

  const compressor = ctx.createDynamicsCompressor();
  compressor.threshold.value = -12;
  compressor.knee.value = 12;
  compressor.ratio.value = 8;
  compressor.connect(master);

  // Shared short reverb for pitched sounds. Leave the weather outside it.
  const room = ctx.createConvolver();
  room.buffer = noiseBuffer(ctx, 2.2, true);
  const wet = ctx.createGain();
  wet.gain.value = 0.26;
  room.connect(wet).connect(compressor);

  const music = ctx.createGain();
  const effects = ctx.createGain();
  for (const bus of [music, effects]) {
    bus.connect(compressor);
    bus.connect(room);
  }

  const voices = {
    bow: wave(ctx, [0, 1, 0.34, 0.2, 0.07, 0.05, 0.03]),
    lute: wave(ctx, [0, 1, 0.56, 0.32, 0.28, 0.14, 0.1, 0.04]),
    bell: wave(ctx, [0, 1, 0.13, 0.02, 0.17, 0, 0.05]),
  };
  const noise = noiseBuffer(ctx, 6);

  function envelope(input, bus, at, length, level, pan, sustained = false) {
    const gain = ctx.createGain();
    const attack = sustained ? 0.65 : 0.007;
    gain.gain.setValueAtTime(0, at);
    gain.gain.linearRampToValueAtTime(level, at + attack);
    if (sustained) gain.gain.linearRampToValueAtTime(level * 0.66, at + length * 0.64);
    gain.gain.exponentialRampToValueAtTime(0.0001, at + length);

    const position = ctx.createStereoPanner();
    position.pan.value = pan;
    input.connect(gain).connect(position).connect(bus);
  }

  function instrument(bus) {
    return function tone(voice, note, at, length, level, pan = 0, bend = 0) {
      const osc = ctx.createOscillator();
      osc.setPeriodicWave(voices[voice]);
      osc.frequency.value = 440 * 2 ** ((note - 69) / 12);
      osc.detune.setValueAtTime(Math.random() * 6 - 3, at);
      if (bend) osc.detune.linearRampToValueAtTime(bend * 100, at + length * 0.3);
      if (voice === 'lute') {
        // A plucked string loses its upper harmonics before the fundamental.
        const wood = ctx.createBiquadFilter();
        wood.Q.value = -4;
        wood.frequency.setValueAtTime(osc.frequency.value * 7, at);
        wood.frequency.exponentialRampToValueAtTime(osc.frequency.value * 1.15, at + 0.19);
        osc.connect(wood);
        envelope(wood, bus, at, length, level, pan);
      } else {
        envelope(osc, bus, at, length, level, pan, voice === 'bow');
      }
      osc.start(at);
      osc.stop(at + length);
    };
  }

  function filteredNoise(frequency, at) {
    const source = ctx.createBufferSource();
    source.buffer = noise;
    source.loop = true;
    const filter = ctx.createBiquadFilter();
    filter.frequency.value = frequency;
    source.connect(filter);
    source.start(at, Math.random() * noise.duration);
    return { source, filter };
  }

  function rustle(frequency, at, length, level, pan = 0) {
    const { source, filter } = filteredNoise(frequency, at);
    envelope(filter, compressor, at, length, level, pan);
    source.stop(at + length);
  }

  function ambience(frequency, sway) {
    const { filter } = filteredNoise(frequency, ctx.currentTime);
    const breeze = ctx.createOscillator();
    breeze.frequency.value = sway;
    const depth = ctx.createGain();
    depth.gain.value = frequency * 0.28;
    breeze.connect(depth).connect(filter.frequency);
    breeze.start();

    const gain = ctx.createGain();
    gain.gain.value = 0;
    filter.connect(gain).connect(compressor);
    return gain.gain;
  }

  return {
    master: master.gain,
    music: music.gain,
    wind: ambience(460, 0.093),
    rain: ambience(3500, 0.056),
    fire: ambience(950, 0.55),
    scoreTone: instrument(music),
    effectTone: instrument(effects),
    rustle,
  };
}
