# ECHOES OF THE DROWNED CITY — أصداء المدينة الغارقة

> **A cinematic Arabic RTL mobile survival-horror vertical slice built in Godot 4 for Android.**

## Direct Android APK Download

- **Latest Signed Release APK (`v1.0.0`, arm64-v8a + armeabi-v7a)**:
  **[Download EchoesOfTheDrownedCity-v1.0.0.apk](https://github.com/abdu1279/echoes-of-the-drowned-city/releases/download/v1.0.0/EchoesOfTheDrownedCity-v1.0.0.apk)**
- **Source Code Archive**:
  **[Download EchoesOfTheDrownedCity-Source-v1.0.0.zip](https://github.com/abdu1279/echoes-of-the-drowned-city/releases/download/v1.0.0/EchoesOfTheDrownedCity-Source-v1.0.0.zip)**
- **GitHub Release Page**:
  **[v1.0.0 Release Notes & Checksums](https://github.com/abdu1279/echoes-of-the-drowned-city/releases/tag/v1.0.0)**

## In-Engine Screenshots

| Main Menu (Live 3D Arabic RTL) | Cinematic Intro & Arabic Subtitles |
|---|---|
| ![Main Menu](docs/screenshots/01_main_menu.png) | ![Intro Cutscene](docs/screenshots/02_intro_cutscene.png) |

| Flooded Coastal Avenue & Touch Controls | Drowned Stalker Chase |
|---|---|
| ![Gameplay Avenue](docs/screenshots/03_gameplay_avenue.png) | ![Stalker Chase](docs/screenshots/04_stalker_chase.png) |

| Hiding Cabinet Slatted Peep-View | Emergency Seawall Keypad Puzzle |
|---|---|
| ![Hiding Cabinet](docs/screenshots/05_hiding_cabinet.png) | ![Keypad Puzzle](docs/screenshots/06_keypad_puzzle.png) |

| Escape Boat & Lighthouse Beacon Climax Ending |
|---|
| ![Climax Ending](docs/screenshots/07_climax_ending.png) |

---

## Overview | نبذة عن اللعبة

**أصداء المدينة الغارقة (ECHOES OF THE DROWNED CITY)** is a playable 3D third-person survival-horror vertical slice set in **Al-Marjan Harbor (`ميناء المرجان`)**, an abandoned coastal port city half-swallowed by a midnight storm surge. Playing as rescue diver **Tariq (`طارق`)**, you follow a crackling emergency radio transmission from your sister **Layla (`ليلى`)** to restore three flooded coastal power breakers, piece together the emergency seawall gate code from watchmen's logs, evade and hide from **The Drowned Stalker (`المتربّص الغارق`)**, and sprint across the storm-lashed Lighthouse Pier to the Escape Boat.

### Key Features
- **Full Native Arabic RTL Experience**: Built-in HarfBuzz/ICU Arabic text shaping using bundled **Amiri** & **Cairo** (SIL OFL 1.1) fonts, RTL menus, settings, clue journal, keypad puzzle, HUD objectives, and live **Arabic Subtitles**.
- **Mobile Touch Controls + Desktop Fallback**: Floating left virtual thumbstick, right-screen touch camera look, sprint, stealth crouch, flashlight toggle, context-sensitive interact/hide button, plus full WASD + mouse support.
- **Real Animated 3D Characters**: Quaternius Universal Base Character rigged with 86 skeletal animations (`UAL1_Standard` + `UAL2_Standard`, CC0) for both protagonist Tariq (holding a Poly Haven `vintage_flashlight` & `Backpack`) and the gaunt glowing-eyed Drowned Stalker (`Zombie_Idle`, `Zombie_Walk_Fwd`, `Zombie_Scratch`, `Sprint`).
- **Flooded Coastal City Atmosphere**:
  - Photorealistic CC0 Poly Haven 3D architecture, cars, barriers, streetlamps, iron seawall gate, utility boxes, hiding cabinets, lanterns, and PBR textures (`asphalt_02`, `brick_moss_001`, `anti_slip_concrete`, `blue_plaster_weathered`, `box_profile_metal_sheet`, `black_painted_planks`) + `zwinger_night` HDRI sky.
  - Custom GLSL **Floodwater Shader** (`shaders/water_flood.gdshader`) with animated concentric raindrop ripples, dark coastal Fresnel reflections, and ocean swells.
  - Custom **Volumetric Light Cones** (`shaders/light_cone.gdshader`) for flashlight, flickering streetlamps, and the sweeping 26m Coastal Lighthouse Beacon.
  - Custom **Horror Post-Overlay Shader** (`shaders/horror_post.gdshader`) with vignette, crimson chase heartbeat pulse, wound flash, and slatted hiding-cabinet peep-view.
  - Dynamic lightning storm flashes, 3D falling rain curtain, and multi-layered CC0 horror audio crossfading (rain, ocean waves, horror ambience, chase score, heartbeat, heavy breathing, footsteps, thunder, storm siren, monster moans/screams).
- **Complete Survival-Horror Gameplay Loop**:
  1. Cinematic 3D intro cutscene with Layla's Arabic radio subtitles (skippable).
  2. Explore 5 interconnected coastal zones & discover **4 Arabic lore clues** saved to your Journal (`المذكّرات`).
  3. Stealth & Hiding: turn off your flashlight, crouch silently, and slip inside **4 walk-in harbor cabinets** with first-person slatted peep-view while the Drowned Stalker stalks past.
  4. Restore **3 Flooded Power Breakers** (escalating harbor lighting & Stalker aggression).
  5. Solve the **Emergency Frequency Keypad Puzzle** (`4-7-2`) at the Seawall Gate.
  6. Survive the **Final Chase** under the wailing storm siren & rotating Lighthouse Beacon to trigger the real-time 3D **Escape Boat Climax Ending** & playthrough statistics screen.

---

## Controls | أزرار التحكم

| Action | Mobile Touch | Keyboard / Mouse |
|---|---|---|
| Move | Left Virtual Thumbstick | `W A S D` / Arrow Keys |
| Look Around / Peek while Hiding | Drag Right Half of Screen | Mouse |
| Sprint | Hold `ركض` Button | `Shift` |
| Stealth Crouch | Tap `تسلّل` Button | `C` |
| Toggle Flashlight | Tap `المصباح` Button | `F` |
| Interact / Repair / Hide / Exit | Tap Glowing Context Button | `E` |
| Clue Journal | Tap `المذكّرات` (Top-Left) | Click `المذكّرات` |
| Pause / Settings | Tap `إيقاف مؤقت` (Top-Left) | `Esc` |

---

## Project Architecture

```text
echoes-of-the-drowned-city/
├── project.godot                       # Godot 4.4 GL Compatibility + Android config
├── export_presets.cfg                  # Android APK export preset (arm64-v8a + armeabi-v7a)
├── default_bus_layout.tres             # Master, Music, Ambience, SFX audio buses
├── icon.png                            # 512x512 Android launcher icon
├── scenes/
│   ├── main_menu.tscn                  # Live 3D coastal city title screen
│   └── game_world.tscn                 # Full playable vertical slice scene
├── scripts/
│   ├── autoload/
│   │   ├── game_state.gd               # Persistent settings, health/stamina, progression signals
│   │   ├── story_data.gd               # Arabic RTL narrative, clues, subtitles, credits
│   │   ├── audio_manager.gd            # Dynamic rain/ocean/horror/chase/heartbeat audio engine
│   │   └── theme_helper.gd             # Arabic OFL fonts & dark-gold coastal horror UI theme
│   ├── characters/
│   │   ├── character_rig_helper.gd     # Quaternius rig + 86 UAL1/UAL2 animations assembly
│   │   ├── player_controller.gd        # 3rd-person survivor controller, flashlight, stealth, hiding
│   │   └── stalker_ai.gd               # Dijkstra street-graph horror AI with sight & sound detection
│   ├── world/
│   │   ├── world_builder.gd            # Flooded coastal city, lighthouse, gate, storm & interactables
│   │   └── interactable.gd             # Clues, breakers, hiding cabinets, keypad terminal, escape boat
│   ├── ui/
│   │   ├── game_hud.gd                 # Post-overlay, RTL objective HUD, subtitles, pause/death/ending
│   │   ├── touch_controls.gd           # Virtual thumbstick, look drag & mobile action buttons
│   │   ├── clue_journal_ui.gd          # Arabic RTL lore dossier reader
│   │   ├── keypad_ui.gd                # Emergency frequency keypad puzzle
│   │   └── settings_panel.gd           # Audio, sensitivity, graphics quality, subtitle & haptic settings
│   └── scenes/
│       ├── main_menu.gd                # Live 3D menu camera & transitions
│       └── game_world.gd               # Intro cutscene, escalation director & climax ending
├── shaders/
│   ├── water_flood.gdshader            # Animated floodwater with concentric raindrop ripples
│   ├── light_cone.gdshader             # Additive volumetric fog light beams
│   └── horror_post.gdshader            # Vignette, chase pulse, damage flash & hiding cabinet slats
├── assets/                             # Verified CC0 & SIL OFL 3D models, rigs, textures, audio, fonts
├── README.md
└── SOURCES.md                          # Complete verified asset attribution & license table
```

---

## Building from Source (Godot 4.4+)

1. Install **Godot Engine 4.4.1-stable** (standard build) and matching **Android Export Templates**.
2. Install **Android SDK** (`platform-tools`, `build-tools`, `android-34`/`35`) and **OpenJDK 17/21**.
3. Open the project in Godot 4 or export headlessly:
   ```bash
   godot4 --headless --path . --import
   godot4 --headless --path . --export-release "Android" build/EchoesOfTheDrownedCity-v1.0.0.apk
   ```
4. Install on an Android device via USB debugging (`adb install -r build/EchoesOfTheDrownedCity-v1.0.0.apk`) or transfer the APK directly and allow installation from your file manager.

---

## Asset Provenance & Licenses

All third-party 3D models, rigged characters, animations, PBR textures, HDRI sky, audio files, and Arabic fonts are 100% legal and free under **CC0 1.0 Universal** or **SIL OFL 1.1**. See **[SOURCES.md](SOURCES.md)** for the full itemized table of all 53 assets with authors, licenses, and direct URLs.
