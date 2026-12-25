# Release preparation

Follow the [Windows export and install checks](godot.md#verification-and-release). Review the [art sources](art-sources.md) and distribute the executable with its matching PCK, `ash_kernels.dll` and license notices including `godot-cpp.txt`. Exclude local profiles.

## Journey compatibility

**The Last Crossing keeps v2 journeys and settings.** Existing Salt Coast maps without a lighthouse keep the Hollow King campaign. Start a fresh Salt Coast map or travel there through the Old Altar to play the optional evacuation. Leaving a region ends its local rescue effort. Retrying creates a fresh map from the arrival seed and unlocks.

Completed lighthouses from earlier v2 saves stay lit. Repairs already underway can finish, then need a relic cart. New repairs start when the supply cart arrives. Existing Sun Forges switch from attacks to tool production. Their bonuses do not stack, and new settlements may build one.

The earlier map-size update retired v1 journeys, including endless settlements. Those files remain on disk. Players with only v1 saves must start a new journey.

On **New Journey**, choose **Large** (240 × 160 tiles, the default) or **Small** (120 × 80) before confirming a hero. Each journey keeps its size through saves, retries and altar travel. Both sizes use `ash-altar.run.<slot>.v2.json` in the same profile.

## Steam

Test updating a profile with old journeys and settings, then saving and loading each map size. Verify controller launch and quit, sound and focus loss. Configure the executable and depots in [Steamworks](https://partner.steamgames.com/doc/sdk/uploading) and verify a private build before review.

For the [Steam content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey), record the pre-generated title and portraits and the AI-assisted pixel art, interface and sound effects. No AI service runs during play. Review the finished build for other disclosures, including combat and sacrifice.

## Steam Deck

Steam Deck and consoles are [roadmap targets](roadmap.md#5-decide-the-shipping-size-on-hardware). Windows remains the only supported platform. Test the packaged game on a physical Deck against [Valve's compatibility guidance](https://partner.steamgames.com/doc/steamdeck/compat). Check text, prompts, all [zoom levels](godot.md#world-zoom), controller-only play from launch to quit, suspend during autosave and resume into the correct journey.

On each device, run the [battle and settlement comparisons](world-benchmarks.md#sprawling-settlement) on both map sizes at 1× and 2×. Record hardware, build, resolution, power settings, peak memory, median, p95, p99 and worst frame times, frames over 16.67 ms and the slowest rolling 60 frames. Include the first draw, a moving camera, Work, building previews, raid warnings and saves.

## Consoles

Check platform approval, engine support and hardware access through [Xbox](https://learn.microsoft.com/en-us/gaming/game-publishing/onboarding/overview), [PlayStation](https://sonyinteractive.com/en/news/blog/showing-your-game-to-playstation/) and [Nintendo](https://developer.nintendo.com/the-process) before scheduling a port.

Confirm the Godot export and linking path for the required C++ extension with the port provider. Repeat the [device performance checks](#steam-deck) on each target.

Keep the fixed-step rules in `godot/sim/` independent of the host. Adapt `godot/platform/` for each target. Verify user switching, suspend and resume, save failures, controller disconnects and [TV readability](playtesting.md#physical-controller-check) on the target hardware before submission.
