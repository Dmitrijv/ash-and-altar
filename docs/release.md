# Release preparation

`npm run build` makes a single offline browser game at `output/Ash-and-Altar.html`. Run `npm run playtest -- --packaged` after building. It opens that file in Chrome with networking disabled, checks the embedded font notices and plays through day four. The workshop stays in the development version. Any installed `assets/sprites.png` or `assets/terrain.png` is embedded at build time, so check the [art sources](art-sources.md) before distribution.

## Steam

Use the [native Windows package](godot.md). Ship the executable, matching PCK and three notices together. Test updating without losing the settlement, launching and quitting with a controller, sound and focus loss. Configure the executable and depots in [Steamworks](https://partner.steamgames.com/doc/sdk/uploading) and verify a private build before review.

For the [Steam content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey), record the pre-generated title and portraits and the AI-assisted pixel art, interface, score and effects. Windows plays offline renders of the browser score. No AI service runs during play. Review the finished build for other disclosures, including combat and sacrifice.

## Consoles

Check platform approval, engine support and hardware access through [Xbox](https://learn.microsoft.com/en-us/gaming/game-publishing/onboarding/overview), [PlayStation](https://sonyinteractive.com/en/news/blog/showing-your-game-to-playstation/) and [Nintendo](https://developer.nintendo.com/the-process) before scheduling a port.

Keep the fixed-step rules in `godot/sim/` independent of the host. Adapt `godot/platform/` for each target. Verify user switching, suspend and resume, save failures, controller disconnects and [TV readability](playtesting.md#physical-controller-check) on the target hardware before submission.
