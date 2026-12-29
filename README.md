# ECHOES OF THE DROWNED CITY — أصداء المدينة الغارقة (v2.0.0)

Cinematic Arabic (RTL) mobile survival-horror vertical slice, built with **Godot 4.4.1** (Mobile renderer, landscape, arm64-v8a).

## Story
**ليان**, a rescue diver, searches a flooded coastal city on a stormy midnight for her brother **سالم**, a radio operator who vanished after a broken distress signal. **الغارق** — a tall, distorted aquatic creature with glowing red eyes — hunts the flooded streets.
Flow: menu → playable intro (radio) → flooded street & rescue station (3 clues: سالم's radio, torn map, wall warning) → batteries/flashlight → 3-switch generator puzzle (cyan/orange/red, order from the map; wrong order = blackout) → floodgate → first sighting → chase (red alarm, rising water, sprint) → hiding (ambulance / storage room / maintenance tunnel, breathing + visibility meter) → lighthouse radio room → ending «لم تكن المدينة تغرق وحدها...».

## Features
- Quaternius rigged characters + 85 real animations (Walk/Jog/Sprint/Torch/Crouch/Zombie etc.); Kenney vehicles; ~30 Poly Haven models/textures
- Flashlight with battery drain (warm/orange/red states), pickups, journal, save/continue
- Touch controls: left joystick, right swipe camera, flashlight / sprint / interact / hide / pause buttons
- Arabic UI with Amiri & Cairo fonts, subtitles, settings: master/music/SFX/ambience volume, brightness, graphics quality (منخفض / متوسط / عالٍ), vibration
- Mobile-safe rain, fog, mist particles, wet-road shader, lightning, camera shake, red emergency lighting
- 24 CC0 audio files (rain, waves, thunder, buzz, radio, footsteps, doors, breathing, creature, chase and ambient music)

## Download
- APK (arm64, signed): https://github.com/abdu1279/echoes-of-the-drowned-city/raw/apk-release/EchoesOfTheDrownedCity-v2.0.0-arm64.apk
- Source ZIP: https://github.com/abdu1279/echoes-of-the-drowned-city/archive/refs/tags/v2.0.0.zip
- Release: https://github.com/abdu1279/echoes-of-the-drowned-city/releases/tag/v2.0.0

## Build
Godot 4.4.1 + Android export templates + JDK17 + Android SDK. `godot4 --headless --path . --export-release "Android" build/EchoesOfTheDrownedCity-v2.0.0-arm64.apk` (provide your own keystore; none is stored in the repo).

## Screenshots
See `docs/screenshots/` (menu, gameplay, ambulance & tunnel hiding, radio room, creature reveal, 20:9 layouts).

## Credits
All assets are CC0 / OFL — see [SOURCES.md](SOURCES.md).
