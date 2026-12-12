# Release preparation

`npm run build` makes a single offline browser game at `output/Ash-and-Altar.html`. Run `npm run playtest -- --packaged` after building. It opens that file in Chrome with networking disabled, checks the embedded font notices and plays through day four. The workshop stays in the development version. Any installed `assets/sprites.png` or `assets/terrain.png` is embedded at build time, so check the [art sources](art-sources.md) before distribution.

## Steam

Package the HTML in a desktop host with a stable per-user save location. Test updating the install without losing the settlement, launching with a controller alone, sound on first input, focus loss and quitting from the controller. Configure the executable and depots in [Steamworks](https://partner.steamgames.com/doc/sdk/uploading) and verify the installed build through Steam.

For the [Steam content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey), record the pre-generated title and portraits and the AI-assisted pixel art, interface, score and effects. The game synthesizes music locally from a fixed score. No AI service runs during play. Review the finished build for other disclosures, including combat and sacrifice.

## Consoles

Check supported runtimes and submission requirements through [Xbox](https://learn.microsoft.com/en-us/gaming/game-publishing/onboarding/overview), [PlayStation](https://sonyinteractive.com/en/news/blog/showing-your-game-to-playstation/) and [Nintendo](https://developer.nintendo.com/the-process) before choosing a port. The HTML build assumes Canvas 2D, Web Audio, browser storage and browser input. A console may need a different runtime or a native port.

Keep the fixed-step rules in `src/game/` and map generation independent of the host. Adapt `src/input.js`, `src/storage.js`, fullscreen, audio and rendering for each target. Verify user switching, suspend and resume, save failures, controller disconnects and [TV readability](playtesting.md#physical-controller-check) on the target hardware before submission.
