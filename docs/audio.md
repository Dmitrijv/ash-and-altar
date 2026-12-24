# Sound

The title opens by a crackling fire. In the valley, birds give way to crickets at dusk and return at dawn. The hearth grows quieter as the hero moves away. A hired bard plays the lute within earshot of the Tavern for 30 seconds of game time. Short cues signal actions, warnings and outcomes.

Clear skies leave the birds and crickets audible without wind. Under scattered or heavier clouds, breezes and branch creaks rise as the shadows drift faster, then fade to silence in the lulls. Rain and wildlife crossfade with the weather on screen. Storms add a downpour and stronger gusts, with thunder timed to lightning. Snow brings a quieter, whistling wind.

## Editing

Replace the files in [audio/tracks](../godot/audio/tracks/) and [reimport in Godot](godot.md). Keep cue names stable. Record the source and license of any new recordings in [art sources](art-sources.md).

Keep the bow, axe and pickaxe cues as uncompressed mono WAV files. The bow has three takes and each tool has five. The player for each cue skips the previous take when picking at random and supports up to four voices. Other tracks use Ogg Vorbis.

The Zen menu tap finishes within the 90 ms cooldown so it stays distinct when a direction repeats every 125 ms. A menu choice plays the confirmation sound only if neither the interface nor the simulation queued a sound for that choice.

[sound.gd](../godot/audio/sound.gd) sets the gains in `WEATHER` and blends them in `ambience()`. Tracks in `LOOPS` need seamless ends. They start at a random offset and stop once inaudible. Playback uses a separate random stream from gameplay. `CUES` lists one-shot effects and `COOLDOWN` limits repeated sounds.

The [audio checks](../godot/tests/audio.gd) cover track loading, hearth distance, time of day and weather changes.

## Listening check

Raise **Settings → Sound** from the default 0%. Hold a direction to scroll, adjust the volume and select **Back**. Listen for soft pops as you move and a single lower sound when leaving. A blocked choice gives two muted pulses.

Start a journey and build the hearth. Assign settlers to a tree and a stone deposit. Within 12 tiles, listen for the hollow knock of the axe and the short metallic ring of the slower pickaxe. Quarries use the same pick sound. Check that the trunk lands with the animation at both speeds and that each delivery makes a quiet rustle.

Walk away and back. The first rain starts to fade in after four minutes of settlement time in a new campaign. During Scattered or Cloudy weather, listen for stretches of wildlife alone away from the hearth. Pause during a storm and listen for quieter ambience under menu feedback. Mute during thunder, switch away from the game and return. Audio should remain muted until the volume is raised.
