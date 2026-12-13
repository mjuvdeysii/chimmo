# Changelog

## 3.1.0 - 2026-12-14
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
