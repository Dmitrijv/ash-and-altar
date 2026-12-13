# Sound

The original score and cues use synthesized instruments. Low bowed strings and a paired-string lute trade a falling E-flat to D phrase. A distant drum marks the title. The day theme leaves space for work sounds. At night the drum moves to the foreground.

## Editing

Replace the Ogg Vorbis files in [audio/tracks](../godot/audio/tracks/) and [reimport in Godot](godot.md). Keep cue names stable. Record the source and license of any new recordings in [art sources](art-sources.md).

[sound.gd](../godot/audio/sound.gd) handles playback and fades. The title, day and night themes each loop over 32 bars and resume at a bar boundary. Keep each track's duration equal to 32 times its entry in `BARS`. Wind, rain and fire loop continuously. `CUES` lists one-shot effects and `COOLDOWN` limits repeated sounds.

The [test suite](../godot/tests/run.gd) checks that all tracks load and theme lengths match the bar timings.

## Listening check

Compare title, dawn and night at the same volume. Walk away from the hearth during rain, trigger a busy fight and pause. Music should fade while menu feedback stays audible. Mute during thunder, switch away from the game and return. Audio should remain muted until the volume is raised.
