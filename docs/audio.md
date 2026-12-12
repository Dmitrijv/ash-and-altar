# Sound

The score and cues use original Web Audio synthesis with no samples or downloads. Low bowed strings and a paired-string lute trade a falling E-flat to D phrase. A distant drum marks the title. The day theme leaves space for work sounds. At night the drum moves to the foreground. Some browsers require a click or keypress before a controller session can play sound.

Create one `createAudio()` instance per page. Call `unlock()` directly on user input and `update({ screen, weather, previousWeather, weatherBlend, night, nearFire })` each frame. Wind and rain use the same eased transition as the landscape, from 0 for `previousWeather` to 1 for `weather`. Send one-shot events through `play(name)`. The simulation never waits for audio. `setVolume(0)` mutes every source, including active reverb. The range is 0–1 with a 0.6 default.

## Editing

In [score.js](../src/audio/score.js), each theme has eight bars. Each row gives the bass, tenor and twelve melody pulses in MIDI notes, with 60 for middle C and 0 for a rest. Four passes vary the orchestration. Each theme resumes at a bar boundary.

In [effects.js](../src/audio/effects.js), edit the cue table for chimes, the switch for physical sounds, and the cooldowns for repeated events. Times are seconds. Keep cue names stable so simulation and menus can share them.

In [mixer.js](../src/audio/mixer.js), adjust the harmonic weights for each instrument. To substitute recorded sounds, add their MIME type to [the local server](../tools/server.js), put licensed recordings in `assets/audio/`, and decode each recording once. Create a fresh buffer source per playback, routed through the existing music or effects bus so volume and pause behavior remain intact.

## Listening check

Compare title, dawn and night at the same volume. Walk away from the hearth during rain, trigger a busy fight and pause. Music should fade while menu feedback stays audible. Mute during thunder, hide the tab and return. Audio should remain muted until the volume is raised.
