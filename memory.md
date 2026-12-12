# Wildmap — Project Memory

The single source of truth for what is **locked** and what is **planned**.
Read this before any work. Update it whenever a decision is made or changed.

---

## 1. What Wildmap is

A small, lightweight, **offline** GTA-style open-world game for **Android (mobile)**,
built for Vikas's own use. Storyline plus full open freedom.

- Owner: Vikas
- Repo: github.com/gcloud-vikas/wildmap
- Separate project from the multi-game app (github.com/gcloud-vikas/game).

---

## 2. Locked decisions

### Platform and engine
- Android mobile game (touch controls).
- Engine: **Godot 4.5.1**, Compatibility (OpenGL ES 3) renderer — runs on low-end phones.
- Android build: non-Gradle export, **arm64-v8a only**, package `com.vikas.wildmap`.
- Planned later: custom stripped engine template to cut size further (needs Android NDK).
- Fully offline. No ads, no in-app purchases, no accounts, no network features.

### Size
- Goal: **as little storage as possible**.
- Targets: best under **10 MB**; acceptable under **50–100 MB**.
- Working target for the Godot build: **~30–50 MB**. Under 10 MB is a later stretch goal
  (would need a hand-written lightweight engine).

### How size is kept low (rules for all work)
- **World is procedurally generated from a seed** — not stored as map data.
  Key landmarks are placed by hand on top of the generated world.
- **Low-poly art with flat colours** — no detailed textures.
- **Story told by text / subtitles** — no voice acting.
- **Sounds generated in code or kept as tiny files**; little or no music.
- Phone UI uses simple flat icons drawn in code.

### Saves
- Exactly **2 save slots**:
  1. **Main save** — overwritten every time the game saves.
  2. **Backup save** — one backup copy.
- Saves are tiny (a few KB). No other save files.
- Cheats never lock, flag or block saving.

### World
- **One huge, fully open map. No locked places / no areas gated by progress.**
- Biomes, all in one world:
  - City
  - Snow
  - Desert
  - Farm
  - Forest (dense trees, trekking trails, hills, dirt tracks for bikes)
  - Mountains (trekking and climbing)
  - Water: rivers, lakes, coastline (swimming)

### Player actions
- Walk, run, **jump**, **sit**, **climb** (steep rock and ledges, not every wall),
  **trek** (hills and mountains), **swim** (drown if under too long), **eat**.
- Eating restores health (food stalls, shops, farm food). Hunger is **optional**,
  not a forced drain.

### Vehicles
- Cars, bikes (motorbikes), helicopter.

### Combat and police
- GTA-style weapons.
- Cops and a wanted level.
- **NPCs drop cash when they die.**

### Story
- Storyline with missions, delivered through the in-game phone (contacts, messages)
  and text/subtitles.

### In-game phone and cheats
- In-game **touchscreen smartphone** — swipe between home-screen pages, tap apps.
- Opens with one button, closes with a swipe down. Game pauses or slows while it is open.
- **Each cheat is an app icon.** Tap to activate; tap again to turn off for toggles
  (god mode, infinite ammo, etc.). A small toast confirms.
- Cheat apps are grouped into folders/pages: **Weapons, Vehicles, Player, World, Police**.
- A **cheat list** inside the phone shows every cheat (nothing hidden).
- Special apps:
  - **Vehicle spawner** — scrollable list; tap a car/bike/helicopter and it spawns next to you.
  - **Teleport map** — tap any spot or biome to go there.
- Normal apps alongside cheats: **Contacts, Messages** (story missions), **Map**.
- Planned cheats: full health and armour, all weapons, infinite ammo, money,
  clear/raise wanted level, spawn any vehicle, change weather and time of day,
  teleport, super jump, slow motion, god mode.

---

## 3. Build plan (phases, in order)

Each phase ends with something playable.

1. **City + movement** — one city; walk, run, jump, sit, climb; drive cars;
   touch controls; camera; main + backup save.
2. **Combat + phone** — weapons, cops, wanted level, NPC cash drops, eating for health;
   the touchscreen phone with cheat apps (vehicle spawner grows as vehicles are added).
3. **Full world** — snow, desert, farm, forest, mountains, water; swimming and trekking.
4. **More vehicles** — bikes and helicopter (added to the spawner app).
5. **Story** — missions through phone contacts/messages and subtitles.

---

## 4. Current status

Phase 1 is built and passing all 18 automated gameplay checks.

Done in phase 1:
- Procedural city from seed `20261213`: 8×8 blocks, roads with lane markings, buildings
  (windows drawn by a shader, no textures), parks with paths, trees, benches,
  a low wall and a climbing rock; ladders on some buildings up to the roof.
- Player: walk, run, jump, climb (ladders, rock faces), mantle onto ledges up to ~2.4 m,
  step up curbs, sit on benches or on the ground. Body built from boxes, animated in code.
- Cars: parked around the city, enter/exit, drive, steer, brake/reverse, handbrake,
  auto-flip when stuck upside down.
- Touch controls: floating joystick (left), drag to look (right), JUMP/BRAKE, RUN,
  ENTER/EXIT, SIT/STAND, SAVE. Keyboard works too for PC testing.
- Saves: main + backup only; autosave every 60 s and when the app is paused/closed;
  falls back to backup if main is damaged.

Size:
- APK (arm64) ≈ 25.7 MB. Game content is well under 1 MB; the rest is the Godot engine
  (`libgodot_android.so` ≈ 70 MB uncompressed). Shrinking the engine is the main
  lever for the 10 MB goal.

Next: Phase 2 (combat + phone with cheat apps).

### How to test
- Gameplay checks: `godot --headless --path . -- --test`
- Screenshots: `xvfb-run godot --path . --rendering-driver opengl3 -- --shots <dir>`
- Android export: `godot --headless --path . --export-release Android build/wildmap.apk`
  (keystore path/user/password via `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars; keystore is
  not stored in the repo).

---

## 5. Change log

- 2026-12-13 — Project defined, name **Wildmap** chosen, repo created, memory.md written.
- 2026-12-13 — Forest biome added to the plan.
- 2026-12-13 — Phase 1 built: city, movement, climbing, sitting, cars, touch controls, 2-slot saves.
