# Changelog

## 3.1.0 - 2026-12-16

### At your fingertips · 随手可奏 (Build 367)

- Keep Guide, Library, Timer and Sounds in the same place across all six scenes. Tap the active tool to close it or switch directly. A short hint appears on the first visit to each instrument and can be replayed from the guide.
- Centre the main transport in Stillwater. Put repeat, skip and favourite within reach. Preview a seek, lift to commit or move away vertically to cancel. A soundscape on its own shows its own controls.
- Pair each part of the ensemble with its name and show the direction of a musical reply. Keep undo, performance and saving close to the score. Move export and reset into the menu. Cancel unfinished strokes on rotation or interruption.
- Practise eight gestures silently without writing a note to the score. The illustrated guide opens at the current instrument and explains what to listen for, what to try next and how to recover.
- Adjust a paused field mix quietly and restore a cleared mix after changing tools. Set a 15, 30 or 60 minute stop without starting a second piece. Only pause the countdown when both the performance and its backing are silent.

<details>
<summary>Build 367 interaction checks</summary>

- **Layout.** The top shade reaches the edge of the canvas. The landscape cue clears the three destinations. A macOS SwiftUI harness produced 65 stills from synthetic data and Metal backgrounds at 320 × 568, 375 × 667, 390 × 844, 667 × 375 and 844 × 390 points. Toolbar geometry was checked at every whole width from 320 through 1024.
- **Exploration.** The practice touch zones follow the star path, turntable and drag destinations. Vertical gestures can scroll the guide. Completion stays local to each topic. Selecting a track ends a solo loop as well as an ensemble.
- **Listening.** An isolated test of the production timer functions with a synthetic clock covered switching the backing off, pausing both layers, resuming, fading, pausing on the last tick, expiring once and cancelling 60 times. Manual cancellation leaves the performance alone.
- **Continuity.** A synthetic controller run switched panels 160 times with 40 interruptions. The score and its transport survived. A search retains its identity when the keyboard resizes the content. The motion, thermal and power budget tests passed.
- **Regression.** The 172 portable tests passed. Existing translations are unchanged. All 105 new entries were checked in both compiled languages. The iOS test bundle was compiled for a generic device. Physical touch, audio routing and sustained thermal behaviour still need device observation.

The shaders and render scale are unchanged. The same M1 Metal detail probe at 585 × 1266 paint and 878 × 1899 presentation measured the following water-pass medians in milliseconds.

| Condition | Build 366 | Build 367 |
| --- | ---: | ---: |
| Day | 4.135 | 4.226 |
| Rain | 4.482 | 4.479 |
| Touch | 4.258 | 4.268 |

Both phases passed for all six scenes. The maximum Tide channel difference from full redraw remained 1/255. The probe excludes SwiftUI and these medians exceed the 4 ms target.

</details>

### Across the water · 回声织谱 (Build 366)

- Let one voice answer another by dragging between the five engraved symbols. Repeat to reverse the melodic contour, then release the thread. The answer follows the harmony and the sounding level of the caller. Loops cannot feed themselves. Each section remembers its own arrangement, including in saved editions, recitals and audio exports.
- Sweep completed constellations and railway bells in one gesture, trade two flowers' chords and openings, or pass the lead between two lanterns. A withdrawn gesture restores the previous envelopes. Earlier scores open with their original notes and no links.
- Light the landing and its reflection, open water lilies under a passing ripple, follow a planet across the dial and a balloon above the railway. A shoal moves through the bells, a butterfly visits the conservatory and curtains of light gather over the lake organ.
- Shape the onset and body of glass, chime and wood separately. Give six recorded sounds their own replies, positions and tails with 42 cues from the existing local master. Only an audible sound can join a lake reply. Changing a sound preserves other lanes and clears the outgoing echo.
- Cull hidden ridges, reeds, petal layers and transparent parts of the bells. Draw each moving answer as a narrow strip over the resolved scene. Reproject it on rotation, clear it on interruption and check its removal against a clean Metal frame. Hold paired detail through brief GPU pressure while retaining the power and heat limits.

<details>
<summary>Build 366 local rendering measurements</summary>

Apple M1, macOS Metal, synthetic 390 × 844 point portrait surface, thermal state fair and Low Power Mode off. Each fixed run alternated the two shader revisions in a common renderer with the same score, no answer links, 585 × 1266 paint and 878 × 1899 presentation. The 60 Hz test submits frames on a timer. The continuous test submits the next frame immediately after completion. Each uses 400 frames per scene and omits the first quarter and the first two frames of each ten-frame block.

| Scene | 60 Hz fixed 365 | 60 Hz fixed 366 | Continuous 365 | Continuous 366 | 60 Hz adaptive 366 | Adaptive p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Stillwater | 4.047 | 4.253 | 2.116 | 1.885 | 4.004 | 6.247 |
| Atlas | 5.243 | 5.194 | 2.165 | 1.897 | 3.587 | 6.274 |
| Rail | 5.121 | 5.089 | 2.093 | 2.187 | 3.800 | 6.163 |
| Tide | 5.053 | 5.057 | 2.594 | 2.219 | 3.892 | 5.617 |
| Conservatory | 5.604 | 5.739 | 2.359 | 2.194 | 3.922 | 4.822 |
| Lake Pavilion | 3.919 | 4.332 | 2.301 | 2.411 | 4.480 | 7.460 |

Times are GPU milliseconds, means except for p95. The adaptive run used the nominal frame budget and dynamic scaling for 372 frames per scene, measuring the last 248. Fixed 60 Hz means still exceed the 4 ms goal. GPU clock changes affect the measurements. These short tests cannot establish sustained device temperature or iPhone frame rate.

Eighteen paired stills before and after the final culling pass showed a maximum channel difference of 1/255. Both sample phases matched across all six frozen scenes. A folded reply appeared and cleared without leaving pixels behind. The cached Tide path stayed within 1/255 of full redraw across rotations, weather and bell drags.

</details>

### Stillwater · Six landscapes at play (Build 365)

- Tide now separates the stationary basalt reflections and transmission from the moving water. Two cropped, private half-float surfaces follow the existing samples. Dragging repaints one in place. Resizing, switching scenes and power limits release the cache.
- A small per-frame table finds the bells, currents and duet strings that can reach a pixel. It preserves their original order, all seven tentacles, full weather response and movement.
- Across the other scenes, skip hidden mountains, sky, bridge and architectural work where the foreground fully covers them. Retain translucent edges, the same render scales, adaptive timing and full-size offline output.
- Added a Metal comparison against a full redraw in both orientations, with eight bells, six weather settings and transitions into and out of a drag.

### Stillwater · Light and materials (Build 364)

- Repainted the cloud canopy, folded ridges, pine branches and reed heads. The celestial dial has a glazed face and continuous engraving. Warm light catches the inner edges of viaduct arches and the brass of the switches.
- Replaced dense flecks in Tide with sparse bubbles at different depths. Light passes through the bells, petals and conservatory panes. The lake pavilion has finer silk, softer mountain silhouettes and a clearer rose window.
- On supported displays the live renderer stores two offset samples in 10-bit color, with a single landscape pass per frame at up to 1.5x. It reconstructs the picture and draws the musical lines, touch feedback and moving sound symbols at up to 2.25x. Energy, heat and GPU time still limit the work.
- The reconstruction skips earlier samples during object drags, scene changes, large light changes and interruptions. The reduced-motion view uses a single stationary sample. Offline exports retain their original dimensions.

### Stillwater · Motion and fine detail (Build 363)

- Filter receding ripples, reflected pine needles and moving rain at their projected size. Smooth the fine highlights on the astronomical dial, distant train, glass bells, conservatory water and lantern reflections.
- Keep the faster draw rate through a performance, its final ripple and scene changes. Smooth irregular display callbacks on the scenery clock alone. Music, gestures and playback position keep their original timing.
- Resolve high-contrast edges along their direction on the live canvas. Reuse the outgoing frame when turning to another scene. Keep direct rendering for power-limited devices and full-resolution exports.
- Avoid encoding an unchanged arrangement again on a scene change or pause. Check the stored bytes before reusing a saved copy so edits from another window remain visible.

### Stillwater · 远汀 (Build 362)

- Play the lake. A horizontal stroke follows the key of the current piece. Moving closer to the reeds lowers the register. A phrase from across the water answers the contour and rests. Tap Answer to keep it or tap again to recover the original.
- Let the lake carry a phrase into Orbit, Passage or Tide. Slide along the far bank to shift the light. A tap on the water clears the controls and the score. Drawings, reverse playback and seven strings live in the Fieldscore menu.
- Mountain folds, a pine promontory and a boat replace the two instruments on the bank. Ripples travel through the reflection. The same landscape appears in pictures, widgets and the night view. Reworked the astronomical dial, viaduct, ocean, conservatory and concert hall.
- Trace a sound by its spectral profile. Rain, stream, wind and surf use separate stereo sources. Moving voices have distinct early reflections. Touch and export share the same four resonant instruments with individual partial decay times.
- Scrub along a density map of the actual notes in a piece. Keep the playback clock separate from the landscape. Existing scores, pictures and the recording collection stay on the device.

### Fieldscore · 野序 (Build 361)

- The new identity follows the curves of a wind harp from the app icon to the valley, widgets, keepsakes, night view and website. The application identifier, shared storage and existing musical works stay in place.
- Touch the brass harp to recall a drawing or the green harp to reverse the phrase. Slide between the frames to open a continuous, playable bridge. A sweep catches the strings between successive finger positions. The seven notes follow the key of the current work.
- Listen for a loon over resonant lake ice, cranes passing above a shallow stream, wolves answering an owl across the timberline, or hot springs bubbling beneath a chorus of insects. Four new scenes open from the windmill.
- Combine any six of twelve foreground voices with one optional background. Owl, cranes, loon, wolves, lake ice and springs each have their own painted miniature. Opening a saved picture restores the sound identities as well as the paths, including pictures made with the original six voices.
- Mix 92 edited passages from 27 public domain field recordings with the local acoustic models. Different takes, pauses and distances vary over time. Shore birds can now fall silent while the waves continue. Reworked whale calls, dry firewood, wind chime decay and the individual strikes of cave drops.
- Load the PCM master when preparing the audio graph. Playback needs no network connection or file decoding on the render thread. See [recording credits and edit points](FIELD_RECORDINGS.md).

### Where the Sound Goes · 给声音画一条路 (Build 360)

- Touch a painted bird, reeds, a water lily, a hearth, a chime or a cave to hear an individual reply. Each voice also has longer variations that emerge during extended listening.
- Drag a voice across the stereo field or push it towards the horizon. Draw a stroke for a return journey or join its ends to make an orbit. Six independent routes follow the audio clock, with distance, air absorption and early reflections.
- Tap the seven beads along a route to compose calls and replies. Each crossing sounds a marked bead. Changing a bead leaves the voice in motion.
- Hand-drawn routes, weather and levels stay with local keepsakes. Save a scene to the album directly, revisit it from its picture, or undo the most recent move. Previous bookmarks and prints still open.
- The live Metal scene listens to each voice separately. Sustained GPU load can now lower the live render scale within the thermal budget. Offscreen prints retain their original resolution.

### A Song in the Mist · 雾里鲸歌 (Build 359)

- Rebuilt the five weather voices around distinct attacks, distances, movement and silences. The former white noise position now sings a whale duet under the mist sky. Existing recorded weather selections still open.
- Six independent sound sources bring dawn birds, insects, frogs, a wood fire, wind chimes and cave drops. Layer them with one another and an optional weather bed, listen solo, mix levels and save a combination on the device. Four scenes offer starting points.
- A hand-drawn motif or a phrase from any of the 40 works can grow into five sections. Each section keeps its own score, tempo, voicing and fader curves. Extend to eight sections, loop, reorder, undo or keep a version with a bookmark.
- Perform from the beginning in full screen. The changing score guides the journey across five landscapes, with flights of light following audible notes. Leaving the performance restores the open page. Stereo WAV masters retain changes in tempo and the decay between sections.
- A sail, egrets and a distant landing reflect on the lake. Tighter bounds for the ceramic figures reduce the work of rendering the meadow.

### Five Places, One Score · 湖上合奏 (Build 358)

- Arrange a four-bar piece across five connected landscapes. Open Mix in the meadow or take a kite to any instrument. Moving between parts keeps the beat. The original solo pages are available separately for drawing a new route.
- The star dial voices a theme, its reverse or its mirror. The railway plays the pulse straight, swung or on the offbeat. The glass reef replies in unison, a beat late or inverted. The same opening notes appear as a staff in all five places.
- Four enamel blooms in the glasshouse choose the harmony and voicing of four bars. At the lake pavilion, lantern height sets the level of each part. Tap to mute, or write an evolving curve over the loop. Tempo ranges from 56 to 120 BPM.
- Keep an independent draft for each of the 40 pieces and another for improvisation. Open My arrangements in the library to keep editing. Journal cards preserve complete arrangements independently. Share two turns and their final resonance as a local 48 kHz, 24-bit stereo WAV.
- Lowered the cost of the star dial, railway and reef shaders. Live frames adapt to Low Power Mode and thermal pressure. The audio clock, print size and offline mix are independent of the drawable resolution.

### A Melody Comes Home · 旋律归来 (Build 357)

- The meadow, three acts and widget launches now share one stage. Removed the separate three-tab player, mini-player and duplicate queues. Tap a title for the 40 opening scores, search, listening notes, favorites, history, instruments and filtered playback. Use the clock for focus, intervals and sleep. The windmill handles the six skies, twelve mixes and optional hum tuning.
- Swipe from Mie to Mou. Seven porcelain figures play in the key of the current work. Their notes rise as kites and travel into any act.
- The atlas gains a moving aurora, a sailing boat and individually tunable stars. Revisit a lit star to add an arpeggio or a low reply. Every star stays playable after completing the route.
- Change tempo at green stations. Once the railway connects, hang bells anywhere along the line. Balloons and a distant viaduct follow the mountain light.
- Link jellyfish to add a delayed answer, invert it or dissolve the thread. Chain voices or make pairs. Undo, saved pages, live playback and film export share the same musical events.
- A local postcard now remembers the scene, the arrangement and the light. Bring its lead melody back into the meadow, edit it or send it to another world. Older cards still open and can restore their light and weather. Image exports remain standard 1200 × 1540 PNGs.

### In the Grass · 草里的三扇门 (Build 356)

- The meadow has three destinations. A brass armillary sphere, a steam train and a translucent jellyfish live among the blades of grass. Tap to visit or drag a kite onto one to carry a phrase there. A gold thread follows the finger. The next scene opens in a ripple from the landing point.
- Draw directly in the sky. Pitch follows height and the touch speed shapes each attack. The last notes answer in reverse, as they do in Freehand. The most recent improvisation is kept on device separately from saved drawings and page arrangements.
- Tap Mie to hear earlier drawings or the three original preludes. Tap Mou to turn the notes and their rests around, then tap again to restore them. Drag from the windmill to try the six skies. Slide across the lake to move the light or tap to hide and restore the controls.
- Replaced the three modal sheets for the library, mixer and passage editor with controls in the painting. Tap the title to browse all 40 opening melodies. The scissors keep the current phrase for trimming and preview. The full player is in the top left menu.
- The first ordinary launch after the update opens the meadow. Progress, saved arrangements and all three sketchbooks remain in place. Reduced Motion skips the transition. A static scene and film exports incur no transition pass.

### Wind Score · 风的乐谱 (Build 355)

- A playable meadow opens Star Loom. The kites follow the melody and timing of all 40 chamber scores. Play a note or sweep across several kites to capture an improvisation.
- Select a passage from a work, a gesture or a saved drawing. Drag across the miniature score to isolate a phrase and preview its porcelain voice. A chart or railway remembers its own arrangement without losing progress. A passage can also seed a reversible underwater arrangement.
- The six soundscapes change the weather in the meadow, three acts and freehand skies. Open the mixer inside the stage to change music, background sound, wave level and timer. The complete Listen player remains available. Only one Metal surface is active at a time.
- Kites can be exported as a locally scored film. Preserve timing through the full 48-note drawing limit. Films contain synthesized notes from the chosen passage or arrangement. Capture of the screen, microphone and backing track stays off.
- Fixed the silent end of the nature fader, independent layer switching and long timer formatting. Keep track interpolation inside Metal and redraw still skies on phrase changes. Added bilingual controls, local data disclosures, score tests, playback tests and an expanded macOS proof tool.

### Star Loom in three acts · 星弦三幕 (Build 354)

- Celestial Atlas turns eight illustrated sky charts into playable one-stroke puzzles. Follow any valid trail by touch or drag. A graph check locates a way forward or backs out of a dead end. Distance, revisits and the last three stars shape the brass chimes, bass answers and meteor coda.
- Cloud Railway brings eight cut-paper mountain railways. Rotate enamel turntables and send a train along the connected route. A red signal marks the first break. Station stops answer the wooden mallet score, with fireworks at the terminus.
- Glass Tides has three independent underwater scores. Place up to eight jellyfish on a twelve-second loop. Drag for pitch and pulse count, tap to shift a single entrance, and drag off either side to remove. Plant a completed chart or railway in the sea, then reshape its melody live. The garden keeps 24 undo steps.
- A local journal separates unfinished attempts from completed routes. The Star Loom menu recalls unlocked pages and the three freehand skies from Build 353. The help button, action labels and VoiceOver controls adapt to the act. The new entrance appears once after the update and then follows the last choice.
- Each scene has its own Metal pipeline and instrument. Film export uses the same notes and animation with an independent portrait camera. Expanded the native proof harness and added synthetic graph, rail, clock, journal and timbre tests.
- Repainted the original meadow with snow ridges, a windmill, orchard trees and wind-swept foreground flowers. Refined both porcelain faces and contact shadows. The landscape player places the artwork next to the controls. The six OLED variants retain a black zenith.

### Star Loom · 星弦 (Build 353)

- The first launch opens a silent, playable night sky. Celadon Passage, Apricot Express and Iris Nocturne each have an original prelude, a five-note tuning and a local score. Tap Listen to return to the player. The app remembers the last entrance, and widget links still open the player.
- Draw pitch, stereo position and dynamics with a finger. The last three notes answer in reverse. A separate pool of 16 plucked ceramic voices can join a playing work in its key without changing its queue or mixer. Undo, clear, replay and repeat work on each sky. VoiceOver can choose and place notes without drawing.
- A new Metal scene layers a pearl planet and moving rings over a mirrored railway, observatory, drifting lights and the two porcelain figures. The canvas runs at up to 1.5x, 30 fps at rest and 60 fps during direct interaction. Reduce Motion redraws on demand.
- Export a 720 × 1280, 24 fps H.264 film with a 48 kHz stereo AAC score using the same Metal scene and resonator. Only the score contributes audio. Export runs locally, supports cancellation and hands the result to the system share sheet.
- Added score, synthesis and movie tests plus native macOS proof tools. The original meadow, chamber library, timers, widgets and OLED viewing remain available.

### Earlier builds · 2026-12-14
- Fine-Art Atmosphere Elevation & Radical UI Denoising Redesign (Build 352):
  - Elevated `MeadowSkylightShaders.metal` and `docs/index.html` to museum-grade Studio Ghibli / Makoto Shinkai fine art while preserving cool **3.75 ms** live M1 GPU performance: applied wind-curl domain warping ahead of cumulus massif envelopes with continuous solid-core perimeter erosion (eliminating smooth pillow shapes), added 3-zone sunlit cream-apricot to periwinkle-cerulean cloud chiaroscuro and sweeping diagonal high-altitude cirrus strokes, introduced true warm-vs-cool aerial perspective across all 5 planes (cerulean zenith, misty aerial-blue far mountains, sunlit warm jade hills, and sparse 5-petal painted daytime meadow wildflowers outside Mie & Mou's grounded seating zone), and softened wind wisps.
  - Radically denoised all 3 tabs and Full-Screen viewing into an uncluttered Apple Music Classical x Dieter Rams listening sanctuary: expanded the Tab 1 hero painting (`1.26` aspect ratio) and removed floating pills stamped over the sky, streamlined the top header to 2 quiet controls (Timer + 5-tool Sanctuary `...` menu), converted flanking transport controls and Heart/Mixer buttons into pure borderless ink icons centered around the sole 62pt sculpted porcelain Play/Pause dome, unified the 6 natural soundscapes into a single recessed porcelain tray with a gliding active capsule, consolidated Tab 2 Library from 8 crowded sections into 3 breathing museum shelves with unified hairline-grouped tracklists, refined Atelier cards, and upgraded the persistent Mini-Player into a frosted porcelain glass pill.
- Ghibli Painted Meadow Visual Leap & Apple Music Classical UX Craft (Build 351):
  - Upgraded `MeadowSkylightShaders.metal` and `docs/index.html` to museum-grade Studio Ghibli / Makoto Shinkai atmosphere while cutting live M1 GPU render time even further to **3.29 ms** average (hoisted clump terrain/wind sampling + 16-direction Perlin LUT): continuous sculpted billowing cumulus clouds with zero edge seams, directional sunlit mountain ridge facets and distant treeline silhouettes, painterly wind-combed emerald velvet meadow turf, verdant satin grass blades with sunlit tips, and grounded dual-lobe contact + sun-cast meadow shadows seamlessly seating Mie & Mou into the hillside with zero floating gap.
  - Crafted Apple Music Classical listening ergonomics across all 3 tabs: bespoke tactile Mint-Celadon porcelain track progress scrubber (expanding on touch with bead highlight and VoiceOver adjustable seek), composer Program Notes (`曲目赏析`) half-sheet with live melody contour and Up Next preview, lightweight 3-bar live porcelain equalizer indicator (`ChimmoLiveEqualizerBars`) on the Mini-Player and active library rows, persisted Recently Played (`最近播放`) and Favorite Works carousels, 4-instrument discovery (`钢琴 / 大提琴 / 竖琴 / 八音盒`) in Library and 40-piece Archive, and a new `我的音乐藏馆` collection hub in the Atelier tab.
  - Added Phase VII unit test coverage (`testPhaseVIIMusicPlayerTransportPlayModePositionPreservationAndRecentHistory`) verifying unified playback, position preservation, seek clamping, 4-second previous-track restart rule, play mode cycling, and backward-compatible recent history persistence.
- Cool-Run GPU Thermal Optimization, Sculpted Porcelain Exposure Calibration & True Music-Player UX Overhaul:
  - Cut live GPU power and thermal load by 30x+ while preserving 3A visual craft: added lossless opaque hillside early-out culling, replaced the 6-step cloud god-ray raymarch loop with analytical angular sunbeams, streamlined multi-octave cumulus clouds and 3 lush wider grass strata, added bounding-sphere rejection and 1-tap ceramic crevice AO to Mie & Mou raymarching, capped live `MTKView` scale at `1.5x` (keeping offscreen 1200x1540 keepsakes and 1024x1024 lockscreen artwork at full native resolution), and added adaptive 30fps calm ambient / 60fps interactive transition pacing.
  - Eliminated SwiftUI full-tree redraw churn during playback by isolating 1-second track timing into `TrackPlaybackClock`, removing unused `@Published` note-pulse and acoustic-energy churn on `ResonanceViewModel`, and pulling live synth envelope directly from `MeadowMetalLiveCoordinator.draw(in:)`.
  - Calibrated Dehua white-celadon porcelain Mie and deep indigo kiln-glaze Mou exposure and clearcoat specular energy conservation across Metal, SwiftUI/CoreGraphics fallback, and WebGL (`docs/index.html`) so Mie reads as warm sculpted ivory porcelain and Mou's indigo dome has silky satin shading with zero blown-out white clipping.
  - Rebuilt the entire app around intuitive Music Player ergonomics: unified Now-Playing playback keeping active natural soundscapes without split-brain audition banners, pause/resume preserving exact track position, Repeat All / Repeat One / Shuffle modes with automatic track advance, isolated interactive track progress scrubber, classic 5-button transport bar (`PlayMode / Prev / Play-Pause / Next / Queue`), dedicated Timer & Focus half-sheet (so pressing Play never hijacks listeners with a forced 25-minute Focus countdown), Play All & Shuffle actions in the 40-piece Chamber Repertoire, persistent Mini-Player dock across Library & Profile tabs even when paused, and Lock Screen remote transport/scrubber parity.
- 3D Volumetric Metal Prairie Skylight, Sculpted Dehua Porcelain Cast & Optical Mint-Celadon Overhaul:
  - Replaced 2D flat vector sky/hill polylines and scratchy paper line overlays with a native 60fps iOS 18 Metal real-time volumetric shader (`MeadowSkylightShaders.metal`): linear HDR lighting, filmic tonemapping, invisible sub-LSB anti-banding dithering, Rayleigh/Mie atmospheric scattering, volumetric crepuscular god rays, multi-octave billowing cumulus clouds, five-plane 3D-lit mountain ridges with drifting cloud shadows, dense wind-swept meadow grass clusters, and all 6 micro-climate weather physics (Fresnel coastal sea bay, mossy alpine brook with caustics, fine tapered drizzle and wet glints, volumetric amber storm lightning, silk wind ribbons, and valley sea-of-clouds mist).
  - Sculpted Mie (Dehua white-celadon porcelain) and Mou (deep indigo kiln glaze) via real-time 3D raymarched SDF inside the meadow diorama with sun-coupled clearcoat specular, warm subsurface scattering, soft ambient occlusion, and grounded contact shadows; upgraded the offscreen 1200x1540 Meadow Keepsake, 1080x1350 Resonance Card, and 1024x1024 Lock Screen artwork pipelines to render directly from the same Metal GPU engine.
  - Eliminated harsh cartoon outlines across Mie & Mou badges, all 7 musical note ceramic figurines, and the shared widget/fallback canvas; upgraded app-wide ambient backdrops to perceptual iOS 18 `MeshGradient`, refined 2.5D porcelain tactile keycaps, optical OLED Amber night lamp silhouettes, and upgraded the official web theater (`docs/index.html`) to a parity real-time WebGL fragment shader.
  - Added iOS 18.0–27.x runtime availability guards in the offline audio engine so `MARKETING_VERSION 3.1.0` builds cleanly with zero compiler warnings across all iOS 18+ devices.
- Pure Vector Meadow & Skylight Storybook v3.0, Mosshi 2.5D Mint-Celadon Craft, Full-Length Polyphonic Repertoire & Lock Screen Media Overhaul:
  - Replaced blocky scanline grids and legacy borrowed motifs with an original 100% smooth-vector picture-book world (Meadow & Skylight / 山坡与天光): five-plane analytical rolling hillsides, sunlit ridge rims, valley mist, C1 cubic Bezier clouds, distant wind-gliding horizon birds, two-layer wind-depressed prairie reeds with sunlit blade highlights and close-foreground parallax depth reeds, and 2.5D Dehua-porcelain Mie & slate-indigo glazed Mou with natural asynchronous blinking, porcelain side-ears, bisque blush, and specular eye catchlights.
  - Infused Mosto Works signature BG5 Mint-Celadon glaze (#F1F7F4 / #FAFDFB / #216E61 day, #0A1315 / #101E20 / #7AD4C2 nocturnal kiln teal) across every view, interactive widget, Live Activity, 1200x1540 Meadow Keepsake & 1080x1350 Resonance Card PNG exporters, Web studio (`docs/index.html`), and abstract 2.5D Mosshi Design Light/Dark/Tinted AppIcons.
  - Expanded all 40 bilingual chamber works (`50s–98s`) with measure-aligned continuous polyphonic harmonization (`TheoryLensEngine` adaptive bar phrasing eliminating dead harmonic gaps), unified Home / Full-Screen / Library selection, and added an inline scrubbable solo-audition player with instant scene-layering (`伴入天光声景`).
  - Overhauled Lock Screen & Live Activity media presentation: 1024x1024 edge-to-edge full-bleed meadow artwork, interactive Lock Screen position scrubbing (`MPChangePlaybackPositionCommand`), non-redundant Apple Music Classical metadata hierarchy, suppressed duplicate Live Activity banners during untimed White Noise, and unified Day/Night appearance sync across Lock Screen and Live Activity.
  - Upgraded all 6 offline natural soundscapes to Gen-2 physical modeling protected by a 22 Hz DC-blocker, hardened real-time dual-bus render continuity, and calibrated editorial serif typography, kerning, and Zen whitespace across all tabs and sheets.

## 2.2.0 - 2026-11-27
- Unified Three-Tab Kiln Ceramic Architecture:
  - Streamlined the app around Acoustic Field, Sound Library, and Kiln Atelier using cotton paper (#FBF7F0) and deep indigo night ink (#0E1326) palettes with darkened WCAG AA+ accents.
  - Added dual parallel DSP audio buses separating dry stereo L/R binaural oscillators from the chamber hall reverb bus so stereo binaural separation stays unmixed.
  - Added a real Pure Ambient Wash (No Pulse) switch inside the Wash Texture drawer for sensitive listeners who want unmodulated brown/pink sound beds.
  - Localized the entire 28-piece public-domain and original chamber archive, the 7 ceramic scale members, and all safety/legal disclosures in both Simplified Chinese and English.
  - Fixed OLED Night Lamp blind touch sweep across the full 1.5-42 Hz range, sleep-timer pause/resume state recovery, live Hum Capture waveform reactivity, and single-pass 1080x1350 static PNG card export.

## 2.1.0 - 2026-11-26
- On-Device Now Playing & Resonance Postcard Export:
  - Added offline Lock Screen and Control Center transport metadata and artwork via MPNowPlayingInfoCenter and MPRemoteCommandCenter.
  - Added 1080x1350 sRGB Resonance Postcard rendering with optional Photos add-only save and system share sheet export.
  - Updated PrivacyInfo.xcprivacy to declare only CA92.1 (UserDefaults) and 35F9.1 (SystemBootTime) with zero network traffic or tracking.

## 2.0.0 - 2026-11-26
- Offline Brainwave & Chamber Sound Engine:
  - Built 44-voice physical-modeling chamber synthesizer and lock-free stereo acoustic bed covering Delta, Theta, Alpha, and Gamma frequencies.
  - Added pure Swift + Accelerate vDSP YIN hum fundamental matching strictly in RAM without audio disk writes or network calls.
  - Added Core Haptics tactile cadence feedback synchronized with frisson charge releases and band transitions.
