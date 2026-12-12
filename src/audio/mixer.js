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

  // Give the instruments a stone hall. Leave the weather outside it.
  const room = ctx.createConvolver();
  room.buffer = noiseBuffer(ctx, 3.8, true);
  const wet = ctx.createGain();
  wet.gain.value = 0.37;
  room.connect(wet).connect(compressor);

  const music = ctx.createGain();
  const effects = ctx.createGain();
  for (const bus of [music, effects]) {
    bus.connect(compressor);
    bus.connect(room);
  }

  const voices = {
    bow: wave(ctx, [0, 1, 0.52, 0.42, 0.18, 0.28, 0.09, 0.14, 0.06, 0.08, 0.03, 0.07]),
    lute: wave(ctx, [0, 1, 0.68, 0.41, 0.19, 0.06, 0.14, 0.2, 0.15, 0.07, 0.04]),
    drum: wave(ctx, [0, 1, 0.33, 0.18, 0.04]),
    bell: wave(ctx, [0, 1, 0.13, 0.02, 0.17, 0, 0.05]),
  };
  const noise = noiseBuffer(ctx, 6);

  function envelope(input, bus, at, length, level, pan, sustained = false) {
    const gain = ctx.createGain();
    const attack = sustained ? 0.65 : 0.007;
    gain.gain.setValueAtTime(0, at);
    gain.gain.linearRampToValueAtTime(level, at + attack);
    if (sustained) {
      gain.gain.linearRampToValueAtTime(level * 0.73, at + length * 0.63);
      gain.gain.linearRampToValueAtTime(0, at + length);
    } else {
      gain.gain.exponentialRampToValueAtTime(0.0001, at + length);
    }

    const position = ctx.createStereoPanner();
    position.pan.value = pan;
    input.connect(gain).connect(position).connect(bus);
  }

  function instrument(bus) {
    return function tone(voice, note, at, length, level, pan = 0, bend = 0) {
      const osc = ctx.createOscillator();
      osc.setPeriodicWave(voices[voice]);
      const pitch = 440 * 2 ** ((note - 69) / 12);
      osc.frequency.value = pitch;
      osc.detune.setValueAtTime(Math.random() * 6 - 3, at);
      if (bend) osc.detune.linearRampToValueAtTime(bend * 100, at + length * 0.3);

      let output = osc;
      if (voice === 'lute') {
        const wood = ctx.createBiquadFilter();
        wood.Q.value = -4;
        wood.frequency.setValueAtTime(pitch * 10, at);
        wood.frequency.exponentialRampToValueAtTime(pitch * 1.7, at + 0.32);
        osc.connect(wood);
        output = wood;

        // Pick the second string one cycle later to keep the attack in phase.
        if (bus === music) {
          const pair = ctx.createOscillator();
          pair.setPeriodicWave(voices.lute);
          pair.frequency.value = pitch;
          pair.detune.value = 8;
          pair.connect(wood);
          pair.start(at + 1 / pitch);
          pair.stop(at + length);
          level *= 0.56;
        }
      } else if (voice === 'bow') {
        const vibrato = ctx.createOscillator();
        const depth = ctx.createGain();
        depth.gain.value = 9;
        vibrato.frequency.value = 4.2 + Math.random();
        vibrato.connect(depth).connect(osc.detune);
        vibrato.start(at);
        vibrato.stop(at + length);
        rustle(1800, at, length, level * 0.22, pan, bus, true);
      } else if (voice === 'drum') {
        osc.frequency.setValueAtTime(pitch * 1.75, at);
        osc.frequency.exponentialRampToValueAtTime(pitch, at + 0.085);
        rustle(1300, at, 0.31, level * 1.9, pan, bus);
      }

      envelope(output, bus, at, length, level, pan, voice === 'bow');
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

  function rustle(frequency, at, length, level, pan = 0, bus = compressor, sustained = false) {
    const { source, filter } = filteredNoise(frequency, at);
    envelope(filter, bus, at, length, level, pan, sustained);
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
