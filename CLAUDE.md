# CLAUDE.md

Pangea: a geography game for Android (Flutter, plus a one-method Kotlin channel for the version). Written for the
user, who likes testing and learning geography. They asked for something fun with a vibrant UI, then (after v1.0.0)
for a modern one: the first look (Lilita One, rainbow map, colored glows) was "fun but not modern". v1.2.0 laid NASA
imagery over the map; that was a misreading: "more earth than map" meant **a globe**, and the texture was removed in
v1.3.0 (back to the two-tone map, plus a 3D globe). See Design. English or French: the phone's language, or the
one picked in Settings (`language`/`tr()` in `lib/world.dart`). Offline, no network permission.

## Toolchain

Same as Sablier and LLLearner: Flutter 3.47.7 (`~/SDKs/flutter-3.47.7`), Android SDK in `%LOCALAPPDATA%/Android/Sdk`.
On one PC the JDK is Android Studio's (`$LOCALAPPDATA/Programs/Android Studio/jbr`, with the AVD
`Medium_Phone_API_36.0`); on the other there's no Android Studio nor emulator: JDK in `~/SDKs/jdk-21`, everything set by
`~/SDKs/env.sh`, and a Pixel 7 Pro over adb. `.secrets/` isn't there, so release APKs built there can't update the
published app.

```sh
. ~/SDKs/env.sh                                              # or the same exports, by hand
flutter analyze && flutter test                              # world: geo math; games, daily, home (sizes, text scale)
flutter build apk --debug --target-platform android-arm64    # phone
dart format -l 120 lib test                                  # 120-col lines
flutter build apk --debug --target-platform android-x64      # emulator; package com.eylexander.pangea.debug
flutter build apk --release --target-platform android-arm64  # ~19 MB
python tool/build_world.py <dir>                             # assets/world.json (see Data)
```

## Releasing (same scheme as the other apps of `../fdroid`)

- Package `com.eylexander.pangea`, GitHub `Eylexander/pangea`, listing in
  `../fdroid/metadata/com.eylexander.pangea/{en-US,fr-FR}/`. Push a `v*` tag: `.github/workflows/release.yml` calls
  the shared `Eylexander/fdroid/.github/workflows/flutter-apk.yml` (versionCode = run number, so keep the file's name).
- **Release notes are written by hand**, the user asked for releases that read as human-made: short, plain, first
  person, no emoji headers or "What's Changed" lists. The shared workflow generates notes; replace them right after
  with `gh release edit vX.Y.Z -R Eylexander/pangea --notes-file …`. The F-Droid listing also keeps a changelog per
  version, same tone (`../fdroid/metadata/com.eylexander.pangea/<locale>/changelogs/<versionCode>.txt`, versionCode
  = the release run's number: v1.0.0 = 1, v1.1.0 = 2, v1.2.0 = 3, v1.3.0 = 4, v1.3.1 = 5, v1.3.2 = 7: rebuilt once, 6 is gone), but F-Droid clients don't show them for this
  repo; see `../fdroid/CLAUDE.md`.
- Keep `version:` in pubspec.yaml in step with the tag (CI overrides it, but debug builds show it in Settings).
- Release key: `.secrets/` (git-ignored), the shared key, SHA-256 `db171ead…`. CI gets it from the
  `RELEASE_KEYSTORE_BASE64` / `RELEASE_KEYSTORE_PASS` secrets. Never regenerate or lose it.
- Launcher icon: adaptive vector only (`res/drawable/ic_launcher_*.xml`: a globe with a yellow pin on a
  pink-violet-blue gradient), same paths in `tool/icon.svg` for the store PNG. minSdk 26 because there is no PNG
  fallback. `rsvg-convert` isn't installed here: render the SVG with the `@resvg/resvg-js` npm package.

## Data

`tool/build_world.py` → `assets/world.json` (700 KB):

- Natural Earth 10m admin-0 countries (public domain). 250 map units; 197 are played (`q: 1`): UN members plus
  Vatican, Palestine, Kosovo, Taiwan. Somaliland and Northern Cyprus are merged into Somalia and Cyprus (`MERGE`).
  Territories (Greenland, Puerto Rico…) can't be answered. Antarctica is left out.
- Names: Natural Earth's `NAME_EN`/`NAME_FR`, with overrides and typing aliases in `COUNTRIES` (the script asserts
  that table has exactly the played countries). Capitals in both languages are hand-written there.
- Rings are Douglas-Peucker simplified (tolerance scales with the country's size), quantized to 0.001° and
  delta-encoded. Specks of islands next to big countries are dropped. Polygons are sorted so the first `main` are the
  silhouette: the biggest one plus those big or close to it (Corsica in, French Guiana out; longitudes taken around
  the biggest so Chukotka stays with Russia).
- `nb`: land neighbors, from the full-resolution outlines (neighbors share border vertices; holes count, so Lesotho
  borders South Africa). Western Sahara isn't played but is crossed (`PASS_THROUGH`): Morocco borders Mauritania.
  French Guiana makes France border Brazil and Suriname; Ceuta and Melilla make Spain border Morocco.
- `lv`: difficulty level. Score = log10(population) + 0.6·log10(area), +0.7 in Europe and the Americas, −1.5 for small
  island states, +2 for the `FAMOUS` list. Top 70 = 1 (Easy), next 75 = 2 (Normal), last 52 = 3 (Hard only).
- `area` is computed (km²), `pop` is Natural Earth's estimate, `lx/ly` its label point: used for distances and
  directions in the mystery game, and for the rings of tiny countries.


## Architecture (`lib/`)

| File | Role |
| --- | --- |
| `home.dart` | Home: the globe (faces the continent picked, turns for the world), found countries, stamps, today's two games, the games list; refreshed at midnight and on resume; announces new stamps |
| `question.dart` | `QuestionPrompt` and `OptionCard`, shared by Rush and the daily run |
| `run.dart` | Daily run: `dailyRun(day)`, five questions from `Random(day * 7919 + 2027)`; page, resume, share text |
| `stamps.dart` | `allStamps` (computed from the store), `StampView` (perforated stamp), the collection, `takeNewStamps` |
| `world.dart` | `Country` (decoding, point-in-polygon with holes, distance to border, `view`, `level`, neighbors), `World` (load, search, `pool(region, difficulty)`, `distances`), `Region`, `Difficulty`, `EqualEarth` projection and its inverse, haversine/bearing, `tr()` |
| `store.dart` | `Store` (SharedPreferences): settings (difficulty, theme, language), records per game, region and difficulty, "known" countries, misses per game (weights the picks), daily guesses and streak, road trip stats, `resetProgress` |
| `map.dart` | `MapPalette`, `regionColor`, `WorldMap` (flat Equal Earth map for Close-up only: InteractiveViewer + painter, animated `focus` re-applied when the map is resized, zoom up to 300×), `ShapeView` |
| `globe.dart` | `Globe`: 3D orthographic globe (drag with inertia, pinch, tap → country or `onTapPoint` → lon/lat, idle `spin`), `MapMark` pins and great-circle lines, `lookAt`/`frame` (countries and points) animated turns with a slight pull-back, `GlobePalette` |
| `ui.dart` | Design tokens and widgets: `Mode` (icon, names, accent), `display()`, `panel()`, `floating()`, `tint()`, `fieldDecoration()`, `Bouncy`, `Shake`, `Confetti`, `Pill`, `ModeBadge`, `RegionPicker`, `Segmented`, `CountryCard`, `BigButton`, `IconSquare`, `Results`, `GameBar`, number formats |
| `main.dart` | Startup and theme (neutral surfaces, Plus Jakarta Sans; theme mode from Settings) |
| `rush.dart` | Flags / Capitals / Shapes: 60 s, four choices from the same region, x1–x5 combo, −3 s per miss, live lead over the record game (`Pace`: score at each second; steady pace for records from before v1.4) |
| `pin.dart` | Ten countries on a blank globe (region framed, or the world turned to a random longitude): 1000 points within 50 km, else `1000·e^(−km/800)` |
| `guess.dart` | Mystery country (daily or free play): six guesses, km + arrow + warmth %, region hint after 3 misses, share text |
| `route.dart` | Road trip: `Trip` (BFS distances, `detour`, `linked`, `shortest`, `pick`) and its page, on the globe |
| `neighbors.dart` | Neighbors: five countries, name each one's land neighbors on the globe, three strikes per country |
| `higher.dart` | Higher or lower: population or area, more or less than the previous country, streak until a miss. Each stat has its own icon and color (indigo people, teal area), shown in a pill between the cards and on the buttons: players missed which one was asked |
| `closeup.dart` | Close-up: the flat map starts on a bit of a country's border and zooms out in 5 steps (500 → 100 points) |
| `atlas.dart` | The globe to explore, found countries in their continent's color, search sheet, country cards |
| `settings.dart` | Difficulty, language, theme, progress and reset, version (channel `pangea/app` in `MainActivity.kt`), credits |

- Difficulty: Easy plays level 1, Normal ≤ 2, Hard everything with level 3 picked twice as often. A continent with
  fewer than 8 countries at a level (Oceania on Easy) gets the next level too. Road trips: 2–3 / 3–5 / 4–7 borders,
  with 6 / 4 / 3 spare guesses. A continent without land routes falls back to the world.
- Records are stored per difficulty; Hard keeps the v1.0/v1.1 keys (`best.<mode>.<region>`) since those games
  played every country.
- The daily run depends on the day only (Normal's pool, never the day's mystery country). Changing the pool, the
  question order or the seed changes every run, like for the mystery. Answers count for the game they come from.
- Stamps already earned at the first start of v1.4 aren't announced (`stamps.seen` missing); after a reset it's empty,
  so they are.
- Rows with a tap ripple go in `RowsPanel` (a Material): on a colored Container the ripple is hidden, and tests fail.
- The daily country is the same for everyone and ignores difficulty: day 1 = 2026-01-01 (local date), countries with
  an area ≥ 2000 km² shuffled once with `Random(2026)`. Changing that pool or seed changes every future day.
- Flags are emoji (Noto Color Emoji on Android): no flag assets. They're bitmaps, so keep them ≤ ~120 px.
- Guess rows are colored by distance on a log scale (`heat`; inside Europe every guess is 90 %+ warm, so the
  percentage alone doesn't tell neighbors apart).
- `Country.view` is where to zoom for a country: its main land (Portugal without the Azores).
- Stacks with a full-screen map and a floating card: wrap the card in `Align`, or the Stack shrinks to the card.
- `WorldMap.focus` skips maps squeezed by the keyboard and remembers the box; it's applied again (immediately,
  stopping any animation) when the map's size changes. A running animation planned for the old size used to land
  after the resize and leave the map showing space beyond the pole. The box is read when the post-frame callback
  runs, not at build: Close-up's next round resizes the map (options grid back) and the stale box used to win,
  so the map then animated from the old country to the new one for ~2 s, showing where it was.
- `Globe.frame` sizes each country from `mainBounds` (capped at 0.2 rad), not `bounds`: overseas parts (French
  Guiana) made France "span the Atlantic" and every frame with it too far out. Neighbors also skips neighbors more
  than 3000 km apart (France–Brazil).
- The globe's scale comes from its width and the tallest height seen at that width: the keyboard (Neighbors, Road
  trip) used to shrink it, which looked like zooming out on every answer. The painter must use that radius, not its
  canvas size: v1.3.2 only fixed the touch math, so it kept shrinking until v1.4.0.
- Close-up starts at 18% of the country's size (closer, the simplified outlines are straight lines) and keeps the
  border point in view until the last step (moving to the center early showed only the country's color).

## Design

- Font: Plus Jakarta Sans, static weights 400–800 (`assets/fonts/`, OFL). Titles and numbers go through `display()`:
  ExtraBold, tight negative tracking, tabular figures. No display/cartoon font.
- The globe is the one bold thing on Home; today's two games are blocks of their color, the rest is a quiet list.
- Surfaces are neutral with a hint of the sea (theme in `main.dart`): cards are `surfaceContainerLowest` with a hairline `outlineVariant`
  border (`panel()`). No colored shadows or glows anywhere; only cards floating over a map get a soft neutral shadow
  (`floating()`).
- Each game has one accent (`Mode.color`), used for its icon badge, tinted tile (`tint()`), timer, buttons and
  silhouettes. `BigButton` picks dark or white text from its color's brightness (the ink button is light in dark
  mode). No gradients. No all-caps labels. Icons are Material rounded icons; emoji are
  only flags (and the share text).
- Flat maps (`MapPalette`, Close-up only): white/slate land on a soft ocean, hairline borders, no graticule.
  Color means something: the answer (green), the pin (accent dot with a white ring).
- The globe (`GlobePalette`): a softly shaded sea (lighter toward the top left, no glow), faint graticule, plain land.
  Road trip and Neighbors draw **only** the countries in play (`showAll: false`): the two ends, then each country
  named appears, and the globe turns to frame them. Users found the framing too far away: Neighbors frames the
  country with its whole neighborhood (named or not) plus only the **latest** wrong guess; Road trip frames both
  ends, stops on a shortest way or one step off, plus the latest stop (`minReach: 0.2`). A far-off wrong answer
  pulls the globe back once, not for the rest of the round. The Atlas and Home show every country in its continent's color, pale until found (`atlasFill`); Home's globe
  spins on its own (not with reduced motion). Its ticker only runs while spinning or gliding, so an idle screen stays idle.
- Answers: outlined option cards that turn into a green or red tint with a matching border and icon.

## Status (2026-12-22)

v1.0.0 (versionCode 1), v1.1.0 (2) and v1.2.0 (3) are released and listed in the F-Droid repo.

v1.3.0 verified on the API 36 emulator (debug, light and dark, French): home (8 tiles, spinning globe on the Atlas
card), Road trip on the globe (only the trip's countries, detour colors), Neighbors (found, wrong, strikes, the
globe pulling back to a far-off wrong guess), Higher or lower (reveal), Close-up (zoom steps, points), the Atlas
globe. Not checked: Neighbors' and Close-up's end screens, the globe's performance on a real low-end phone, the
share text pasted in another app, the themed icon.

v1.3.1 (user feedback after 1.3.0): Road trip and Neighbors too zoomed out, Higher or lower's category unclear,
Close-up's next round animated across the map (gave the answer away), Pin it still on the flat map. All four
fixed and checked on the emulator (Pin it on the globe with the great-circle line, Close-up starting zoomed in
0.3 s after Next, both stats in Higher or lower, Neighbors Switzerland → Japan → back, Road trip France → Bulgaria).

v1.3.2 (user feedback): Neighbors looked zoomed out on each answer (the keyboard shrank the globe), Close-up's
borders too coarse and its middle steps all inside the country. Fixed, analyze and tests pass; not checked on the
emulator.

v1.4.0 (not released yet, branch `globe-home`): Home around the globe, daily run, stamps, race your best, and the fixes
listed in `docs/superpowers/specs/2026-12-22-globe-home-design.md`. Checked on a Pixel 7 Pro (debug, dark, French): Home,
Neighbors with the keyboard (the country keeps its exact size), a whole daily run, picking a continent. Light mode,
stamps, the Atlas and the race line only as rendered by the tests' engine on the PC. Not checked: smoothness in a release build,
a new stamp and midnight on a phone.

## Emulator gotcha

After the keyboard had been used and the APK reinstalled, the whole app sometimes shows grayed out (window
composited half transparent over the wallpaper) until the emulator is rebooted. Settings and the launcher look
normal. It isn't the app: same APK, fine after `adb reboot`.

## Ideas

Sounds, capitals on the map, more languages, a daily road trip, landlocked/coastal quizzes, timezone or hemisphere guessing.
