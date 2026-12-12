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
- Engine: **Godot 4**, with unused engine modules stripped out of the export to cut size.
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

- Repo created and connected.
- `memory.md` written (this file).
- Next: Phase 1.

---

## 5. Change log

- 2026-12-13 — Project defined, name **Wildmap** chosen, repo created, memory.md written.
