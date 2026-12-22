# Globe home, daily run, stamps (v1.4.0)

Approved 2026-12-22: bug fixes, look A (Home built around the globe), and three additions. Branch `globe-home`.

**Why.** The user finds the app plain and wants more reasons to come back. Goals: a Home that looks like Pangea and
nothing else, short daily play, visible progress. Not goals: a new font, new game colors, accounts, network, new
dependencies, changing the daily mystery order. It would fail if it turned cartoonish again (v1.0) or textured (v1.2).

## Approaches

- **A (chosen):** the globe is Home. More work, clearly different.
- **B:** same layout, polished. Safer, barely noticeable.

## Design

- **Color:** neutrals move from violet to the sea. Light: surface `F1F5F8`, card `FFFFFF`, line `DAE2E9`, ink
  `10202E`, muted `546473`. Dark: surface `0A1119`, card `141D27`, line `25313D`, ink `EDF3F8`, muted `94A3B1`.
  On Home and in the Atlas every country wears its continent's color: pale until found, full once found.
- **Type:** Plus Jakarta Sans, sentence case everywhere (no all-caps labels).
- **Layout:** left aligned. Globe, found count, continents, today's two cards, then the games as one list.
- **Principle:** the globe is the one bold thing. The rest stays quiet.
- **Motion:** the globe turns slowly, faces the continent picked, and stays still when the phone asks for less motion.

## Rules

- **Daily run:** five questions, the same for everyone on a given day, whatever the difficulty (Normal's pool):
  flag, capital, shape, "which one borders X", "which has the most people". Never uses that day's mystery country.
  Resumable, one try, share text without names. It doesn't touch the mystery streak.
- **Stamps:** computed from what the store already knows, so past progress counts. Five continents, 25 / 100 / 197
  countries, a perfect road trip, a 7-day streak, a perfect daily run, 10 in a row in Higher or lower. A new one is
  shown once, back on Home. Those already earned when updating aren't announced.
- **Race your best:** Flags, Capitals and Shapes remember the score at each second of the record game. Records from
  before have no such trace: compare with a steady pace to that score.

## Tasks (each: failing test, fix, tests pass, commit)

1. Globe drawn at the stable scale (keyboard); territories open from the Atlas; French sort.
2. Higher or lower starts over once all countries were seen; Vatican `< 1 km²`; Pin it faces the continent again;
   Rush cancels its pending question; mystery free play follows the difficulty.
3. Remove what only the old flat map used; the mystery game uses the shared `CountryInput`.
4. `question.dart` (prompt and option card, from Rush) and `run.dart` (daily run).
5. `stamps.dart`, its page and announcement.
6. Race your best in Rush.
7. Home, palette, sentence case, day change at midnight.
8. Check on the phone, light and dark; CLAUDE.md, README, version 1.4.0.

## Watch for

- The keyboard opening on Neighbors and Road trip: the globe keeps its size.
- Small screens and large system text: no overflow.
- Midnight passing with the app open: Home shows the new day.
- Leaving the daily run half way: it resumes, and answers can't be redone.
- A continent with few countries (Oceania): no endless pair in Higher or lower.
