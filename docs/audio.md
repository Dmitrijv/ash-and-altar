# Sound

The soundtrack and cues are original Web Audio synthesis. They need no downloads. Some browsers require a click or keypress before a controller session can play sound.

Create one `createAudio()` instance per page. Call `unlock()` directly on user input and `update({ screen, weather, night, nearFire })` each frame. Send one-shot events through `play(name)`. The simulation never waits for audio. `setVolume(0)` mutes every source, including active reverb. The range is 0–1 with a 0.6 default.

## Editing

In [score.js](../src/audio/score.js), each theme has eight bars. Each chord matches one six-note melody array. The numbers are MIDI notes, with 60 for middle C and 0 for a rest. Each bar lasts twelve pulses. The lead plays every second pulse and the accompaniment every third. Four passes change the orchestration. Each theme resumes at a bar boundary.

In [effects.js](../src/audio/effects.js), edit the cue table for chimes, the switch for physical sounds, and the cooldowns for repeated events. Times are seconds. Keep cue names stable so simulation and menus can share them.

In [mixer.js](../src/audio/mixer.js), adjust the harmonic weights for each instrument. To substitute recorded sounds, add their MIME type to [the local server](../tools/server.js), put licensed recordings in `assets/audio/`, and decode each recording once. Create a fresh buffer source per playback, routed through the existing music or effects bus so volume and pause behavior remain intact.

## Listening check

Compare title, dawn and night at the same volume. Walk away from the hearth during rain, trigger a busy fight and pause. Music should fade while menu feedback stays audible. Mute during thunder, hide the tab and return. Audio should remain muted until the volume is raised.
