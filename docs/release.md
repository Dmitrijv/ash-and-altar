# Release preparation

Follow the [Windows export and install checks](godot.md#verification-and-release). Review the [art sources](art-sources.md) and distribute the entire `output/godot/` folder with the matching PCK and three license notices.

## Journey compatibility

Three-night demo journeys, including their endless continuations and imported browser saves, can no longer be loaded. Start a new journey to play the 15-night campaign. The game leaves the old files on disk and skips their slots when saving. Existing 15-night journeys, their endless continuations and all settings carry over.

## Steam

Test updating without losing the settlement, launching and quitting with a controller, sound and focus loss. Configure the executable and depots in [Steamworks](https://partner.steamgames.com/doc/sdk/uploading) and verify a private build before review.

For the [Steam content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey), record the pre-generated title and portraits and the AI-assisted pixel art, interface and sound effects. No AI service runs during play. Review the finished build for other disclosures, including combat and sacrifice.

## Consoles

Check platform approval, engine support and hardware access through [Xbox](https://learn.microsoft.com/en-us/gaming/game-publishing/onboarding/overview), [PlayStation](https://sonyinteractive.com/en/news/blog/showing-your-game-to-playstation/) and [Nintendo](https://developer.nintendo.com/the-process) before scheduling a port.

Keep the fixed-step rules in `godot/sim/` independent of the host. Adapt `godot/platform/` for each target. Verify user switching, suspend and resume, save failures, controller disconnects and [TV readability](playtesting.md#physical-controller-check) on the target hardware before submission.
