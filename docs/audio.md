# Sound

The title opens by a crackling fire. In the valley, birds give way to crickets at dusk and return at dawn. The hearth grows quieter as the hero moves away. Short cues still signal actions, warnings and outcomes. There is no background music.

The valley follows the forecast. Branches creak as the wind rises under cloud. Rain and wildlife crossfade with the weather on screen. Storms add a downpour and stronger gusts, with thunder timed to lightning. Snow brings a quieter, whistling wind.

## Editing

Replace the Ogg Vorbis files in [audio/tracks](../godot/audio/tracks/) and [reimport in Godot](godot.md). Keep cue names stable. Record the source and license of any new recordings in [art sources](art-sources.md).

[sound.gd](../godot/audio/sound.gd) sets the gains in `WEATHER` and blends them in `ambience()`. Tracks in `LOOPS` need seamless ends. They start at a random offset and stop once inaudible. Playback uses a separate random stream from gameplay. `CUES` lists one-shot effects and `COOLDOWN` limits repeated sounds.

The [audio checks](../godot/tests/audio.gd) cover track loading, hearth distance, time of day and weather changes.

## Listening check

Raise **Settings → Sound** from the default 0%. Start a journey and build the hearth. Walk away and back. The first rain starts to fade in after 30 seconds of settlement time. Pause during a storm and listen for quieter ambience under menu feedback. Mute during thunder, switch away from the game and return. Audio should remain muted until the volume is raised.
