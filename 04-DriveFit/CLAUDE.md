# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Drive Fit is a Flutter app for training beginner drivers. It targets Android, uses Material 3, and has a Korean UI with a dark dashboard theme (bg #0F172A, cards #1E293B, accent #3B82F6). Dart SDK `^3.13.2`. Runtime packages: `shared_preferences`, `flame`, `webview_flutter` and `http`. Assets: `assets/web/`.

## API keys / external APIs

- For development, run with `flutter run --dart-define-from-file=config.json`. Copy `config.example.json` to `config.json`; `config.json` is git-ignored. The keys are read in `lib/core/config.dart` (`AppConfig`).
- **Production: never put API keys in the app binary.** dart-define values can be pulled out by decompiling the app. Keep the keys on your own server (a proxy) and have the app call that server.
- `services/weather_service.dart`: OpenWeatherMap `GET /data/2.5/weather?lat&lon&units=metric&lang=kr`. The `q=` city-name lookup is deprecated, so the app uses a preset list of city coordinates. Condition codes map to the driving environment: 2xx–5xx → rain, 6xx → snow, 7xx → fog, everything else → clear. In JS, `setWeather(kind)` changes the sky, the fog, rain and snow particles, and the brake grip.
- `services/coach_service.dart`: Gemini `POST https://generativelanguage.googleapis.com/v1beta/models/{GEMINI_MODEL}:generateContent` with the `x-goog-api-key` header. The default model is `gemini-3.5-flash-lite`, a stable model per the docs checked on 2026-12-07; `gemini-2.x` is deprecated or shut down. `saveAndEvaluate` saves the record with the local rule-based feedback first and overwrites it once the AI feedback arrives.
- **Every API call returns null on failure**, with a timeout and try/catch. The simulation keeps running; weather can be chosen by hand and feedback falls back to `localFeedback`.
- `DriveRecord` fields: `id`, `stats` (collisions/redLights/laneDepartures/unsignaledChanges), `success`, `weather`, `evaluation`. `RecordStore.summary` gives the average and best scores.
Known environment issue: Avast Web/Mail Shield intercepts HTTPS, so Gradle fails with an SSL PKIX error. To build, copy the JBR `cacerts`, add the Avast root certificate to the copy, and point `JAVA_TOOL_OPTIONS=-Djavax.net.ssl.trustStore=...` at it. Setting `Windows-ROOT` alone does not work with this JBR.
Flame gotcha: Flame calls `update(0)` while mounting, and a notify at that moment triggers a "setState during build" error. `ParkingGame` therefore skips updates when `dt <= 0` and does its setup in the constructor.

## Architecture

- `lib/core/car_state.dart`: `CarState` (a `ChangeNotifier`) is the single source of car state and physics: engine, `Gear` P/R/N/D, `Signal`, steering -1..1, pedals, speed in km/h (negative when reversing), x/y/heading in metres and radians, and distance. `tick(dt)` runs the physics. The training rules live here, for example starting the engine and changing gear both need the brake pressed. Instructions to the user go to `message` via `say()`.
- `lib/widgets/controls.dart`: `DriveLayout(car:, view:, overlay:)` places the view and controls by orientation (portrait: `ControlPanel` below; landscape: `SteerCluster` left, `PedalCluster` right, overlaid on the view when `overlay`). Parts: rotary `SteeringWheel` (±270° visual = steering ±1), `GearShifter`, `EngineButton`, `SignalButtons`, multi-touch `Pedal`, `Speedometer` (CustomPainter). The `SimLoop` mixin runs a 33 ms timer. `widgets/charts.dart` (ScoreRing, ScoreLineChart, HBarChart) and `widgets/weather_widget.dart` (WeatherPanel, LiveWeatherCard). `HomeScreen` is a shell with a bottom NavigationBar (홈/기록). `RoadScreen` locks landscape + immersive mode and restores on dispose.
- Every driving screen follows the same pattern: create its own `CarState`, call `startLoop(_step)`, check the mission in `_step`, then call `RecordStore.add(DriveRecord(...))` when the mission is done.
  - `basic_controls_screen.dart`: a 7-step checklist; each step must be done in order.
  - `parking_screen.dart` + `lib/game/parking_game.dart`: the parking simulation runs on **Flame** (`ParkingGame` with a fixed-resolution camera; 1 m = 10 units in `ppm`; the lot is 22×32 m with 12 spots). It drives `car.tick` from Flame's `update` instead of `SimLoop`. Two courses come from `Course`: perpendicular (front-in, `goalHeading` 0) and reverse (back-in, `goalHeading` π). A collision is when a car corner is inside an obstacle or an obstacle corner is inside the car; the car is rolled back to its previous position. Parked = fully inside the target spot, heading error under 0.15 rad, stopped, and in P. The score subtracts collisions, time, angle and offset. The HUD goes to Flutter through the `game.hud` ValueNotifier. In R, the car shows reversing guide lines.
- Steering uses a bicycle model: `wheelBase` 2.7 m and `maxSteer` 35°, which gives a minimum turning radius of about 3.9 m (`turnRadius`).
  - `road_screen.dart` + `assets/web/road.html`: the 3D road is **Three.js r149 (local `assets/web/three.min.js`, UMD global `THREE`) inside `webview_flutter`**, loaded with `loadFlutterAsset`. In this mode the physics, collisions and rules run in **JS**; Flutter's `CarState` only holds the inputs. Messages:
    - Flutter → JS: `setInput(car.toInput())`, sent only when the input changes, and `reset()`.
    - JS → Flutter: the `DriveFit` channel sends JSON `{type: ready|state|event|result}`. `state` arrives about every 100 ms and its speed is written back through `car.syncSpeed`, so the speedometer and gear rules keep working.
    - World (JS): driving is on the right side of the road, x 0–7 (two lanes, 3.5 m each), going toward −Z. Traffic lights stand at `LIGHT_Z`, with the stop line at that z and the crosswalk just past it. `OBSTACLES` places construction zones. The finish line is `GOAL_Z`, and the result is sent when the car stops past it.
    - Detection: obstacle or building AABB hits, the curb, running a red light (the car's front crossing the stop line on red), crossing the centre line or the road edge, and changing lanes without the turn signal.
- `lib/core/records.dart`: `RecordStore` saves records to SharedPreferences as a JSON string list (`drive_records`). `records_screen.dart` shows totals and the record list.
- `lib/theme.dart`: `AppColors` and `buildTheme()`.

## Progress

- [x] Home screen with 4 menus; basic controls; 2D parking; 3D road driving; driving records. `flutter analyze` is clean and the tests pass.
- [ ] Not done yet: an actual device run or APK build, sound and haptics, more parking courses, traffic lights and other cars on the road.

## Commands

```bash
flutter pub get                              # install dependencies
flutter run                                  # run on the default device (add -d windows / -d chrome / -d <device-id>)
flutter analyze                              # lint (flutter_lints via analysis_options.yaml)
dart format .                                # format
flutter test                                 # run all tests
flutter test test/widget_test.dart           # run one test file
flutter test --plain-name "홈 화면에 4개 메뉴 표시"   # run one test by name
flutter build apk                            # or: appbundle, ios, web, windows, ...
```

## Lint configuration

`analysis_options.yaml` includes `package:flutter_lints/flutter.yaml` and excludes `build/` and every platform folder (`android/`, `ios/`, `web/`, `windows/`, `macos/`, `linux/`) from analysis, so only `lib/` and `test/` are linted. No custom lint rules are enabled.

## Environment notes

- The project is not a git repository yet.
- Development happens on Windows (the project lives at `E:\driveapp\drive_fit`).
