# Art and third-party material

## Original game assets

The built-in image generation tool produced [assets/title.png](../assets/title.png) and [assets/heroes.png](../assets/heroes.png). The exact generation prompts are below. No source images were supplied. The title logo, UI, firelight, sparks and selection are drawn separately. The title illustration fills 16:9. Keep the left side quiet and the fire near (829, 548) in the 1280 × 720 layout. The portrait sheet contains two equal squares, Warden first. The game slices it at half width.

The actors, buildings, terrain objects and animations are original pixel art drawn in code and exported by the [workshop](../artist.html). See [sprites](sprites.md) and [terrain](terrain.md) for PNG replacement. The [soundtrack](audio.md) is synthesized locally. The README image is a screenshot of the running game.

## External files

[Cinzel](https://github.com/google/fonts/tree/main/ofl/cinzel) and [Jersey 10](https://github.com/google/fonts/tree/main/ofl/jersey10) come from Google Fonts. The unmodified font files have shorter filenames. Their SIL Open Font License texts are bundled with [Cinzel](../assets/fonts/cinzel.txt) and [Jersey 10](../assets/fonts/jersey10.txt).

The [GitHub game development collection](https://github.com/sickn33/antigravity-awesome-skills/tree/7de30a6ffb7852ad7c4fc51a8c75cb918cef42cc/skills/game-development) supplied three project-local Markdown skills. The copies of [2d-games](../.agents/skills/2d-games/SKILL.md), [game-design](../.agents/skills/game-design/SKILL.md) and [web-games](../.agents/skills/web-games/SKILL.md) use revision `7de30a6ffb7852ad7c4fc51a8c75cb918cef42cc` under the [MIT license](../.agents/skills/LICENSE). These are optional reference material for agents. The game loads none of them.

[Playwright Core](https://github.com/microsoft/playwright) is a development dependency for browser checks. Its version and integrity hash are locked in [package-lock.json](../package-lock.json).

## Title prompt

```text
Create a stunning original 16:9 horizontal full-bleed pixel art illustration as the background for a cozy dark fantasy indie colony game start screen. ONLY artwork, absolutely NO words, letters, graphics, interface, border, logo, or typography. Carefully art-directed masterwork of hand-crafted pixel art. Low resolution chunky visible square pixel clusters and precise stepped edges, clean readable silhouettes, intentional tiny dither details like a gorgeous 16-bit pixel landscape wallpaper. No smooth painting. Widescreen landscape.
Composition crucial: left 43 percent is quiet and dark throughout, a massive near-black silhouetted blue-green conifer trunk leaning over left edge, framing hanging moss, fir foliage and deep teal forest shadows, subdued low contrast and very dark negative space in left center for a future game menu. All focal points are on the RIGHT. The right 60 percent opens up into a panoramic luminous mountain valley at twilight with arcing amber apricot and rose sunset clouds turning to deep blue and twinkling stars high above, a slim crescent moon high on the right, layered jagged indigo mountains in mist, pine forests, winding river, tiny village of medieval timber cottages with golden lit windows nestled down below. On the right foreground atop a grassy rocky overlook among ferns and wildflowers, a single small iconic hooded fantasy traveler with back to camera in beautiful flowing peacock teal cloak with golden ochre embroidered trim, sitting on a fallen log watching over the valley. Hero is at 82% across canvas. A bright blazing little orange campfire ringed by stones just to their left at 64% across, 76% down. Beautiful firelight rim lights the cloak and moss and rocks. Tiny sparks rising from fire, fireflies in shadows. Strong sense of scale, yearning adventure, peace and warmth. Palette of rich midnight blue shadows, turquoise forest silhouettes and glowing orange gold. Very polished professional pixel art, dramatic color and value design. Do not center the character. No other characters, no text.
```

## Hero portrait prompt

```text
Create a 2:1 wide horizontal sprite sheet of exactly two square character portrait illustrations for a beautiful cozy dark fantasy pixel-art game, side by side, touching. Two distinct adult heroic faces, centered one on each half, equally sized busts from shoulders to hood framed fully visible, expressive faces. No UI, no lettering, no typography, no borders or frame, no dividing line, no margins. Hard split at the exact middle, full bleed. Masterfully hand pixelled old school 16-bit pixel art, visible large square pixels like 100x100px portraits, clean shape language, distinct dark outlines, restricted bold color palette, cluster shading with crisp stepped edges, no soft brushstrokes or blurring.
LEFT HALF: a thoughtful dark chestnut skinned adult male forest warden with a neatly trimmed dark beard, a few silver locks, warm eyes looking towards the right in three quarter view, wearing a dark jade green hood and teal cloak, golden embroidered trim, gold leaf brooch, elegant gold antler-like leaf diadem on his hood. Dappled sunlight from the top left. Behind him a cool emerald and turquoise woodland, fireflies.
RIGHT HALF: a fiercely confident adult woman fire mage, light brown skin, bright eyes looking towards the left, faint smile, flowing copper-red hair, rust-red hood, bright flame-red cloak, small golden flame ornament above her forehead on the hood, orange fire glow from below, embers flickering in the smoky dark red violet background.
High contrast, gorgeous rich colors, bright rim lights, charismatic and appealing to adults. No additional panels, no props, no words.
```
