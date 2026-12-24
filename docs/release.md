# Release preparation

Follow the [Windows export and install checks](godot.md#verification-and-release). Review the [art sources](art-sources.md) and distribute the executable with the matching PCK and license notices, including `ash_kernels.dll` and `godot-cpp.txt` for accelerated exports. Exclude local profiles.

## Journey compatibility

The performance update preserves current 120 × 80 journeys and settings with or without the C++ extension. The separate 240 × 160 prototype starts fresh in its own profile. Neither build loads journeys from the other map size.

Three-night demo journeys, including their endless continuations and imported browser saves, can no longer be loaded. Start a new journey to play the 15-night campaign. The game leaves the old files on disk and skips their slots when saving. Existing 15-night journeys, their endless continuations and all settings carry over.

## Steam

Test updating without losing the settlement, launching and quitting with a controller, sound and focus loss. Configure the executable and depots in [Steamworks](https://partner.steamgames.com/doc/sdk/uploading) and verify a private build before review.

For the [Steam content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey), record the pre-generated title and portraits and the AI-assisted pixel art, interface and sound effects. No AI service runs during play. Review the finished build for other disclosures, including combat and sacrifice.

## Steam Deck

Steam Deck and consoles are [roadmap targets](roadmap.md#5-decide-the-shipping-size-on-hardware). Windows remains the only supported platform. Test the packaged game on a physical Deck against [Valve's compatibility guidance](https://partner.steamgames.com/doc/steamdeck/compat). Check text, prompts, all [zoom levels](godot.md#world-zoom), controller-only play from launch to quit, suspend during autosave and resume into the correct journey.

On each device, run the [battle and settlement comparisons](world-benchmarks.md#sprawling-settlement) in both regions at 1× and 2×. Record hardware, build, resolution, power settings, peak memory, median, p95, p99 and worst frame times, frames over 16.67 ms and the slowest rolling 60 frames. Include the first draw, a moving camera, Work, building previews, raid warnings and saves.

## Consoles

Check platform approval, engine support and hardware access through [Xbox](https://learn.microsoft.com/en-us/gaming/game-publishing/onboarding/overview), [PlayStation](https://sonyinteractive.com/en/news/blog/showing-your-game-to-playstation/) and [Nintendo](https://developer.nintendo.com/the-process) before scheduling a port.

Confirm the Godot export and native linking path with the port provider before relying on [C++ pathfinding](world-benchmarks.md#hearth-routes). Repeat the [device performance checks](#steam-deck) on each target.

Keep the fixed-step rules in `godot/sim/` independent of the host. Adapt `godot/platform/` for each target. Verify user switching, suspend and resume, save failures, controller disconnects and [TV readability](playtesting.md#physical-controller-check) on the target hardware before submission.
