# Art and third-party material

## Original game assets

OpenAI’s built-in image generation tool produced [title.png](../godot/art/title.png) and [heroes.png](../godot/art/heroes.png). The exact generation prompts are below. Michal Kus's [Skyrim – Whiterun Hold](https://michalkus.artstation.com/projects/WvmN) inspired the lighting and brushwork of the placeholder title landscape. No source images were supplied to the generator. The title logo, UI, firelight, sparks and selection are drawn separately. The title illustration fills 16:9. Keep the left side quiet and the fire near (898, 568) in the 1280 × 720 layout. The portrait sheet contains two equal squares, Warden first. The game slices it at half width.

The actors, buildings, terrain and animations are original pixel art drawn in code. AI tools assisted with this artwork, the interface and sound effects during development. The game uses no live generative AI. See [sprites](sprites.md) and [terrain](terrain.md) for PNG replacement. The README image is a screenshot of the Godot game.

The [Salt Coast wrecks and mussel beds](../godot/art/salt-coast.png), [seal animation](../godot/art/seal.png) and [Riverlands willows](../godot/art/willows.png) were drawn in JavaScript. OpenAI’s built-in image generation tool produced the coastal pines using the original Salt Coast and Valley terrain sheets as references. The pines were reduced to an 11-color palette and their trunks and roots were redrawn at game scale. Edit the PNGs directly.

The [Ashlands sheet](../godot/art/ashlands.png) was drawn in JavaScript. Two supplied landscapes informed the twisted silhouettes, slate-blue ash and scattered embers. A third reference, `toby-lewin-paint-349-floatingrocks-copy.jpg`, guided the color and glow of the [lava](../godot/world/magma.gdshader). None of the references are bundled with the game.

OpenAI's built-in image generation tool produced the [research sky](../godot/art/research-sky.png) and [research icons](../godot/art/research-icons.png). The supplied game references guided the layout and the close-up framing of the new icons. Number icons from zero across each row of the seven-column sheet. [Research map](../godot/ui/research_map.gd) defines the crop boundaries. Godot draws the grid, links, labels and states separately.

OpenAI’s built-in image generation tool produced the original [resource icons](../godot/art/resource-icons.png). A supplied WoW Classic inventory reference informed their silhouettes and lighting. Godot packed the cutouts into two rows of five transparent 128 × 128 cells. Keep stock above plants in [Paint.RESOURCE_ICONS](../godot/ui/paint.gd) order and leave at least five pixels of padding on each edge for mipmaps.

The same tool produced the [HUD icons](../godot/art/hud-icons.png). The four-column sheet uses transparent 64 × 64 cells with three pixels of padding per edge. The first three rows hold the original workforce, clock, event and priest icons. The last three hold Warden, Ember and Cantor abilities in hotbar order. Keep mipmaps off for this sheet to preserve fine edges at 32 and 40 pixels.

The [workforce strip](../godot/art/workforce.png) and [sky clock](../godot/art/sky-clock.png) are original pixel art drawn in JavaScript. The strip replaces the first three HUD cells with 16 × 16 icons for idle settlers, working settlers and beds. The clock uses a 16 × 16 grid of 120 × 30 frames in reading order. The first eight rows run from dawn to dusk and the last eight from dusk to dawn. Keep the shoreline fixed while the sky rotates. Both sheets use nearest filtering at double size.

The built-in image generation tool also produced the [Cantor portrait](../godot/art/cantor.png) using the existing hero sheet for style and framing. The [Cantor](../godot/art/cantor-actor.png), [Muster Hall](art/muster-hall.png), [five altars](sprites.md#cantor-and-altars), [Rain Bell](art/bell.png), [Mason's Cart](../godot/art/cart.png), [Watchtower perch](../godot/art/perch.png) and [Hollow Herald](../godot/art/herald.png) were drawn in JavaScript and encoded with FFmpeg. Edit those PNGs directly.

The original [sound cues](audio.md) were synthesized with Web Audio and encoded with FFmpeg and libvorbis. The choral cues use synthesized tones without samples. The Herald's [horn](../godot/audio/tracks/herald.ogg) uses a brass waveform, breath noise and bowed tones. The synthesis and export code remains in Git at `3baab00`.

The [Rally horn](../godot/audio/tracks/rally.ogg) uses two rising notes synthesized in JavaScript with brass harmonics, breath noise and echoes. FFmpeg encoded the result without external samples.

The [charge chime](../godot/audio/tracks/charge-ready.ogg), [sweep](../godot/audio/tracks/sweep.ogg), [firebolt](../godot/audio/tracks/firebolt.ogg), [blast](../godot/audio/tracks/blast.ogg) and [Cantor's note](../godot/audio/tracks/cantor-note.ogg) use original synthesized tones and filtered noise made in JavaScript and encoded with FFmpeg.

The wind and snow loops use filtered noise with slowly changing resonances. The owl uses a synthesized call with echoes. The cricket loop blends recorded calls with synthesized trills.

The [bard's lute](../godot/audio/tracks/lute.ogg) is an original eight-bar tune synthesized from plucked string harmonics in JavaScript and encoded with FFmpeg and libvorbis.

The [Great Boar](../godot/art/boar.png) was drawn in JavaScript. Its [grunt](../godot/audio/tracks/boar.ogg) and [impact](../godot/audio/tracks/crash.ogg) use synthesized tones and filtered noise. FFmpeg encoded the sprite strip and both cues.

The [gathering poses](../godot/art/gathering.png) were drawn in JavaScript using the settler palettes.

The [menu sounds](../godot/audio/tracks/move.ogg) use the [Zen pack from UI SFX](https://github.com/romainsimon/uisfx/tree/9950fe66f993a6660dab9c2651dcbcd899ffd83b/packages/uisfx/sounds/zen) by Romain Simon ([CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)). The `hover`, `select`, `back` and `blocked` effects were trimmed, levelled and converted to Ogg Vorbis for movement, confirmation, back and error respectively.

The five [axe](../godot/audio/tracks/chop.wav) strikes come from [Hitting tree stump with Axe](https://freesound.org/people/MioMeg/sounds/708273/) by MioMeg. The five [pickaxe](../godot/audio/tracks/mine.wav) strikes come from [Garden pickaxe hitting rock](https://freesound.org/people/Sadiquecat/sounds/855629/) by Sadiquecat. Both recordings are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Each impact was trimmed to start at contact, levelled and faded out.

The settlement, training, research, construction, delivery and [falling tree](../godot/audio/tracks/tree-fall.ogg) cues use original foley generated for Ash & Altar with OpenAI Sound. Python and FFmpeg handled trimming, filtering, mixing and encoding. These cues use no third-party samples.

The [Woodcutter's Hut](../godot/art/woodcutters-hut.png) and [timber stack](../godot/art/timber-stack.png) are original pixel art drawn in JavaScript. The [Banished woodcutter yard](https://banished-wiki.com/wiki/File:Woodcutter_img_400.jpg) informed the arrangement of the shed, stacked timber and chopping blocks.

## External files

The [bow shot](../godot/audio/tracks/bow.wav) and its [warmer](../godot/audio/tracks/bow-warm.wav) and [brighter](../godot/audio/tracks/bow-bright.wav) variations combine [Longbow Release 1](https://freesound.org/people/saturdaysoundguy/sounds/394178/) and [Longbow Release 2](https://freesound.org/people/saturdaysoundguy/sounds/394179/) by saturdaysoundguy ([CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)) with a synthesized whistle and filtered noise. The supplied reference `free_sound_arrow_MN8UrX1W.mp3` guided the timing and frequency balance. The game contains no samples from that file.

The [ambient loops](../godot/audio/tracks/) use [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) recordings from OpenGameArt. They were trimmed, filtered, mixed and crossfaded for looping, then encoded as Ogg Vorbis.

| Track | Recording |
|---|---|
| Birds | [Park ambiences](https://opengameart.org/content/park-ambiences) by Thimras |
| Crickets | [cricket sounds](https://opengameart.org/content/cricket-sounds) by syncopika |
| Fire | [Fireplace Sound loop](https://opengameart.org/content/fireplace-sound-loop) by PagDev |
| Gusts | [Tree Creaking](https://opengameart.org/content/tree-creaking) by Department64, edited by AntumDeluge, mixed with synthesized wind |
| Rain and downpour | [AMB Rain Loop 2](https://opengameart.org/content/amb-rain-loop-2) by Kresiek The Furry |

The [Godot 4.8 Standard](https://godotengine.org/download/archive/4.8-stable/) package includes both font notices and the engine and dependency notices generated by [the license script](../godot/tests/licenses.gd).

The Windows extension links [godot-cpp 10.0.1](https://github.com/godotengine/godot-cpp/tree/7d69bf214ce5f4bd2a75ce9047f606bdd536e679) under the [MIT license](https://github.com/godotengine/godot-cpp/blob/7d69bf214ce5f4bd2a75ce9047f606bdd536e679/LICENSE.md). The package includes its notice as `godot-cpp.txt`.

[Cinzel](https://github.com/google/fonts/tree/main/ofl/cinzel) and [Jersey 10](https://github.com/google/fonts/tree/main/ofl/jersey10) come from Google Fonts. The unmodified font files have shorter filenames. Their SIL Open Font License texts are bundled with [Cinzel](../godot/art/fonts/cinzel.txt) and [Jersey 10](../godot/art/fonts/jersey10.txt).

The [GitHub game development collection](https://github.com/sickn33/antigravity-awesome-skills/tree/7de30a6ffb7852ad7c4fc51a8c75cb918cef42cc/skills/game-development) supplied [2d-games](../.agents/skills/2d-games/SKILL.md) and [game-design](../.agents/skills/game-design/SKILL.md) at revision `7de30a6ffb7852ad7c4fc51a8c75cb918cef42cc` under the [MIT license](../.agents/skills/LICENSE). These are optional reference material for agents. The game loads neither.

## UI skill backups

The [Ash & Altar UI skill](../.agents/skills/ash-and-altar-ui/SKILL.md) contains the project's own guidance. The [backups](ui-skill-backups/) preserve the original text and supporting references outside the active skills directory. The game loads none of them.

| Backup | Original source at the saved revision | License |
|---|---|---|
| [Game UI and UX](ui-skill-backups/parodyband/game-ui-ux/SKILL.md) | [Austin Crane · f36ba36](https://github.com/parodyband/game-ui-ux/blob/f36ba36201ff210b365e4e8e8b0f184dae76f551/skills/game-ui-ux/SKILL.md) | [MIT](ui-skill-backups/parodyband/LICENSE) |
| [Game UI and HUD](ui-skill-backups/prokstudio/game-ui-and-hud/SKILL.md) and [five supporting guides](ui-skill-backups/prokstudio/game-ui-and-hud/references/) | [ProkStudio · 056b13a](https://github.com/ProkStudio/skills/tree/056b13a91db5d0bb6a195f5271360aaf82270fdb/skills/game/2d/game-ui-and-hud) | Separate permission to publish these files in this repository |
| [Game UI and UX](ui-skill-backups/gamedev-skills/game-ui-ux/SKILL.md) and [layout and flow](ui-skill-backups/gamedev-skills/game-ui-ux/references/layout-and-flow.md) | [Game Dev Skills · 2edd54a](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/2edd54a2af7234030770e862b155057df79988be/skills/disciplines/game-ui-ux) | [Apache-2.0](ui-skill-backups/gamedev-skills/LICENSE) and [notice](ui-skill-backups/gamedev-skills/NOTICE) |
| [Gestalt UI Organisation](ui-skill-backups/dembrandt/gestalt-ui-organisation/SKILL.md) | [Dembrandt · 28a409a](https://github.com/dembrandt/dembrandt-skills/blob/28a409aedbcc02eb0aed4931d4bee0004fd3560d/skills/gestalt-ui-organisation/SKILL.md) | [MIT](ui-skill-backups/dembrandt/LICENSE) |
| [Reference analysis](ui-skill-backups/styleseed/REFERENCE-COMPILER.md) | [StyleSeed · 6f890b3](https://github.com/bitjaru/styleseed/blob/6f890b33f7e0515370dda30f8016634981bc7aff/engine/REFERENCE-COMPILER.md) | [MIT](ui-skill-backups/styleseed/LICENSE) |

## World map prompt

OpenAI's built-in image generation tool produced the [world map landscape](../godot/art/world-map.png) from the prompt below. The [region markers](../godot/art/region-markers.svg) are original drawings in five 128 × 128 cells. Keep the order Valley, Frostmere, Salt Coast, Ashlands, Riverlands. [World map](../godot/ui/world_map.gd) positions the markers on the painting and draws the route, mist, labels and controls separately.

```text
Create an original landscape illustration for a fantasy game's world map background, 16:9 widescreen, full bleed. A very high aerial view looking DOWN through scattered wisps of cloud at a single continuous vast, wild northern realm. Almost orthographic from a steep 65 degree angle, dramatic three-dimensional relief. Terrain fills the entire frame, NO horizon or sky. Realistic sculptural mountain chains with sunlit crests and blue-grey shadow, moody Nordic atmosphere, crisp painterly matte painting with natural brushwork, restrained sophisticated colors. The whole region reads as one richly textured miniature world seen from miles above. No UI, just the aerial landscape.
Arrange four major landmarks at these approximate positions, connected organically with winding rivers, forested foothills and rocky passes. Upper left at 25% across, 26% down, a luminous moss-green and gold valley of meadows, very dense tiny dark spruce forests and a winding silver river. Upper right at 69% across, 22% down, a deep icy turquoise lake with a tiny snow island nestled among dramatic snowy alpine peaks and glaciers. Lower left at 26% across, 59% down, a brooding charcoal volcanic massif with one vivid ember-orange crater and narrow glowing lava fissures streaming down through dark ash fields. Lower right at 71% across, 57% down, the rugged twisting sea coast with a sheltered blue-green bay, small offshore skerries, pine headlands, narrow pale sandy beaches and white surf, opening to deep slate sea on the right. A jagged diagonal chain of snowy peaks divides the river valley from the fjords in the center. Soft oblique light breaks through high clouds, pale mist drifts across the outer edges of the frame with a few thinner tendrils in deep valleys. Keep all four landmarks distinct and visible within the upper 70% of the image. Lower fifth recedes to subdued darker foothills, cliffs and ocean.
Natural geography only. No lettering, no icons, no markers, no signs, no paths drawn on top, no structures, no characters, no frame, no divisions, no vignette, no paper.
```

## Fishing huts

The [Fisherman's Hut](../godot/art/fishing-hut.png) and [boathouse](../godot/art/boathouse.png) were drawn in GDScript on a pixel grid, including the woven net and pennant frames. Both use the original [drying rack sheet](../godot/art/hut-stores.svg) shared with the Hunter's Hut.

## Research icons prompt

```text
Create one production-ready SPRITE ATLAS for a fantasy colony game. A perfectly regular contact sheet of exactly 42 individual painted, square, old-school fantasy RPG ability icons packed edge-to-edge. Landscape aspect ratio 7:6. Exactly SEVEN equal columns and SIX equal rows, no gutters, no margins, no outlines around tiles, no borders, no vignettes or circular framing. Fill the entire canvas. All square cells are exactly the same size, each icon isolated to one cell.

Art direction: Use simple and iconic as in the supplied vintage fantasy icon examples. A single bold, chunky, very tightly cropped object taking up the WHOLE square, anatomically legible silhouette and strong dark outline, one clean bright edge highlight, 2 or 3 big planes of saturated color and one shadow. Hand-painted with confident broad strokes. Items appear oversized in dramatic diagonal close-up, touch two or three edges, handles can run off the edge. Interiors are simple. Each cell has its own near-black background with just one broad swath of a related color. Designed to be immediately readable at 32 x 32 pixels. Vary color and silhouette. NO sparkles, NO filigree, NO scenery or people, NO detailed textures, NO gold frames, no circular coins or medallions, no text, letters, logos, numerals or UI. Do not copy any existing game icon. All original art.

Place exactly these seven icons in each row, from LEFT to RIGHT.
Row 1: a large ripe golden wheat ear / blue watering can tilted down / steaming orange stew bowl / a pair of round red apples / one tall brown leather boot / silver pickaxe on a short wooden handle / chunky olive backpack with flap.
Row 2: two stacked cut logs / square gray mason's hammer / amber hanging lantern / orange flame rising from a log / wooden lookout tower with a blue roof / white snowy mountain summit against blue / blue iron kite shield with silver edge.
Row 3: single steel knight helm in profile / red pennant on gold pole / diagonal blade of shiny steel with a gold hilt on red / curved ivory warhorn / praying hands in cream and purple / big pink heart against magenta / silver offering chalice spilling violet light.
Row 4: lit white candle on violet / tan winged sandal in motion / burning campfire on crossed logs / bright cyan feather / fiery golden anvil / bright amber cat eye / three hot red-orange coals.
Row 5: orange phoenix bird head in profile / thick twisting brown roots tipped green / bright sprout in rich soil / curving thorny green bramble / tall fir tree / swinging brass bell / three blue sound wave arcs on dark navy.
Row 6: white arched chapel window with blue light / silver bell with blue light / amber sun / green oak leaf / open book / single purple crystal / round blue potion flask.
The final result is one aligned rectilinear grid of exactly seven columns by six rows, no blank squares.
```

## Title prompt

```text
Use case: stylized-concept
Create a single original, full-bleed widescreen 16:9 landscape painting, 2048 × 1152, for the title screen background of Ash & Altar, a medieval colony defending its last hearth. Only the painting. No text of any kind.

Art direction: the loose, sweeping gestural brushwork of a masterful dark fantasy environment speed painting. The reference mood is a huge, desolate northern valley in the last gold light under a bruised storm. Grand naturalistic proportions, deliberately simplified shapes, confident angular slab strokes, broken scumbled edges catching light, thin translucent shadow washes, exquisite atmospheric perspective. Individual brush marks very evident even when viewed small. Broad, quiet areas of paint, a few remarkably precise accents. Avoid the glossy over-detailed look of a 3D render.

An original place. Look across an immense drowned moor from a low black shelf of rock. On the left a vast near-black escarpment with a ragged crest of wind-bent firs recedes into a curtain of rain. Keep the entire left 38 percent very dark and low contrast for later lettering, with continuous natural scenery all the way to the edge. The land opens spectacularly toward the right. Far below, slivers of pewter water split around a long island of ochre grass. On it, a tiny, vulnerable timber palisade village with a solitary steep verdigris chapel roof and a handful of warm window lights. The surviving piers and a single broken span of an ancient stone viaduct stride out into the mist behind it, dwarfed by crumbling mountain shoulders. Layers fade to dust-blue. The immense sky is the heart of the picture. Wind shears monumental charcoal, slate blue and mauve-grey clouds across the top half, their torn lower edges touched by pale butter light. One luminous break low on the right, no visible sun disk. A blade of silvery warm light rakes the flank of the distant hills and just grazes the island. A scattering of tiny black rooks in the pale gap gives scale.

A small, intensely amber coal fire cupped in a squat broken stone altar on the near ledge, flame centered precisely 66% across and 78% down the frame. Wind trails a brushstroke of ash. Beside it to the right, one TINY back-turned warden in a windblown moss-grey cloak, a simple dark silhouette only 8% of canvas height, watches the distant colony. Keep the scale of the land overwhelming. Restrained, melancholy, almost extinguished warmth. Very few highlights. No dominant hero, no dragon, no giant castle, no magical beams, no orange sky, no pixel art, no lettering, signature, logo, interface, border or watermark.
```

## Cantor portrait prompt

```text
Create one original square edge-to-edge portrait of the Cantor, a grim older woman who keeps an abandoned abbey's bells. Use the supplied pair of Ash & Altar portraits as a style and framing reference only. The output must be ONE square image of ONE new character. Match their 160x160 aesthetic of fine stepped hand-placed square pixel clusters, dithered half shadows, hard rim lighting and old master chiaroscuro. A craggy, lined, angular weather-beaten face with high cheekbones, ash-grey hair in tight loose-ended braids, heavy dark indigo wool cowl with a frayed pale-gold geometric trim and a bronze bell-shaped clasp. Gaze steady, stern, slightly to the left in three-quarter view. Pale blue light from the left on her face, faint warm candlelight behind the opposite edge. Behind her, a cold misty ruined bell tower in deep shadow. Very close head and shoulders, same scale as one face of the reference. Eyes on the upper third, nearly centered. Full face readable in a small thumbnail. No text, no marks, no border, no UI, no logo, no split, no extra people, no anime.
```

## Hero portrait prompt

```text
Make an original 2:1 wide image consisting of exactly two different edge-to-edge square portrait illustrations touching side by side, hard split exactly at the middle. Portrait pair for a bleak medieval survival RPG. Intense, tangible gothic pixel art with fine stepped hand-placed square pixel clusters, 160x160 pixel aesthetic for each portrait, dithered half shadows, hard rim lighting and old master chiaroscuro. Worn iron and leather, scratched surfaces, grime, deep shadows, grave expressions, lifelike weathered adult features. No caricature. The portraits are close head and shoulders, same size, eyes visible, both faces framed fully inside their respective halves. LEFT SQUARE a stern, mature dark chestnut skinned male woodland warden, grizzled dark beard streaked with ash grey, nicked brow, looking slightly towards the right in three quarter view, scarred riveted steel pauldrons, chainmail, frayed desaturated verdigris forest green wool hood drawn over his head, a small tarnished brass clasp on his cloak. Cold pewter light carves his face, behind him a dark foggy pine forest. RIGHT SQUARE a grim determined adult woman fire mystic looking slightly towards the left, light brown skin with soot, realistic sharp eyes, loose copper-red hair spilling from inside a weathered dark oxblood red hood with worn traces of gold thread, dark leather collar, blackened iron brooch, bright amber light of flames from below on one cheek, sparks against charcoal smoke behind her. High contrast, readable even as small thumbnails. No text, no props, no borders, no UI elements, no separator line or gap, no logos, no anime, no smiling or cute elements.
```
