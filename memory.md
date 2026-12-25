# Wildmap — Project Memory

> New session? Read **START_HERE.md** first. It has the current state, the rules, the next steps, and links to
> `docs/handover/` (working rules, request log, setup/build/test, open items, code map).

The single source of truth for what is **locked** and what is **planned**.
Read this before any work. Update it whenever a decision is made or changed.

---

## 1. What Wildmap is

A small, lightweight, **offline** GTA-style open-world game for **Android (mobile)**,
built for Vikas's own use. Storyline plus full open freedom.

- Owner: Vikas
- Repo: this repository (owner may move to a VI6 Games org; see `git remote get-url origin`).
- Separate project from the multi-game app (the "game" repo, same owner).

---

## 2. Locked decisions

### Platform and engine
- Android mobile game (touch controls).
- Engine: **Godot 4.5.1**, Compatibility (OpenGL ES 3) renderer — runs on low-end phones.
- Android build: non-Gradle export, **arm64-v8a only**, package **`com.vi6games.wildgame`**.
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

### Branding (approved by Vikas 2026-12-13)
- Name **WILDMAP**, tagline "OPEN WORLD · CITY LIFE".
- Logo: chunky multicolour ("rainbow") block letters with a dark navy outline, 3D depth,
  pixel edges and sparkles, on a cream ribbon (style from Vikas's reference splash).
- App icon: "WILD / MAP" stacked letters over sky, hills and a road; Android adaptive
  icon layers provided.
- Splash: a real in-game street scene + logo + "LOADING..." block bar +
  copyright mark **"© VI [six-pip die] Games"** — "VI" in a typewriter mono (FreeMono Bold),
  die for the 6, "Games" in a serif (Crimson Text) — as on Vikas's other game.
- Files: `branding/` (used by the game); generators in `tools/branding/`.

### Home screen and phone
- Home screen over a slow camera flight around the city: Continue (main save),
  New game, Load saved game (main / backup), Settings, Invite a friend
  (placeholder until multiplayer), My collection, About. In-game MENU button = pause menu
  (Resume, Save, Load, Settings, Quit to home screen).
- Settings: graphics Low/Medium/High, camera sensitivity, invert camera, button size,
  hunger & energy (off by default), show FPS. Stored in user://settings.cfg (not a save).
- **Cheats are hidden at the start.** Unlock like Android developer options: phone
  Settings → About phone → tap Build number 7 times → Developer options → "Cheat apps"
  ON installs the cheat page + Cheat List on the phone home screen. OFF removes them and
  switches cheats off. Unlock state is saved per game.

### Saves
- Exactly **2 save slots**:
  1. **Main save** — overwritten every time the game saves.
  2. **Backup save** — one backup copy.
- Saves are tiny (a few KB). No other save files.
- Cheats never lock, flag or block saving.

### World
- **One huge, fully open map. No locked places / no areas gated by progress.**
- **Island 9 km × 9 km (81 km², about GTA V's size)**, generated from noise and streamed in
  128 m chunks around the player (detail drops with distance; collision only nearby;
  chunks are built on background threads so there is no stutter).
- Layout follows a **climate gradient, cold north → hot south** (north up), so neighbours
  always make sense: snow mountains along the far north → forest belt → green meadows
  around the city → dry grassland (savanna) in the west → desert with mesas in the
  south-west running down to a desert coast; farmland in the east; beaches south and
  south-east; sea all around; rivers and lakes across the lowlands. Snow only touches
  forest; desert only touches dry grassland and the coast.
- Roads: 4 highways out of the city + a ring road linking every region.
- **City is 12×12 blocks (~640 m)**, tallest towers downtown, suburbs of houses along
  the highways just outside it.
- **18 settlements, each suited to its region** (every one has a road; GPS reaches all):
  forest — Pinewood (village), Timber Camp (lumber camp), Elk Ridge (village);
  snow — Frostpeak Lodge (ski lodge + cabins + lift), Igloo Camp (igloos, hut, campfire),
  Glacier Bay (port); dry grassland — Prairie Rest, Coyote Flats (villages);
  desert — Dune Rock (town), Oasis Springs (palms, pool, adobe, market stalls),
  Saltwater Cove (port); farm — Greenfield (town), Millbrook and Oakfield (barns, silos,
  farmhouse), Port Marlin (port); coast — Sunny Bay (village), Harbor Point (port),
  Lighthouse Point (lighthouse). Ports sit on the shore with warehouses, container
  stacks, a crane, two piers and moored boats.
- Helicopters wait at towns, ports, the ski lodge and the hospital roof.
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
- Bikes: street bike, dirt bike. Rider is visible and leans into turns; physics keeps
  the bike upright. Helicopter: stick = fly/turn, UP/DOWN buttons = climb/descend.
  Helicopters wait on the hospital roof (ladder at the back) and next to every village;
  parked bikes in the city and villages; all in the phone spawner.
- **Rare collectibles**: 20 rare cars hidden around the island (hypercars, supercars,
  muscle, rally, monster trucks, classics) **+ 5 rare super bikes** (Raptor RR, Blackbird,
  Ghost 1000, Inferno V4, Comet ZX), each with its own name and colour.
  Garage shows 10 cars + 8 bikes; extras are stored inside and the Garage app delivers them.
  Drive one into the **home garage** (next to the starting park) to add it to the
  collection; collected cars stay parked there and the phone's Garage app can deliver
  them. Collection is saved. The garage moves into the player's home when homes arrive
  in phase 5.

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

### Body movement (realistic within the low-poly style)
- Elbows, knees and a bending spine; proper walk/run cycles with planted feet, arm swing
  opposite to legs, body lean when running.
- Gestures: wave, raise hand, point, hands-up, hail a car, head turns to look at people.
- Idle life: breathing, weight shift, looking around. Emotes and several dances.
- All animated in code (no animation files).

### Enemies
- Rival gangs holding turf, muggers/street thugs, people you angered (rivals, bosses),
  wild animals (wolves, bears) in forest and snow.
- Encounters come from the life director: ambushes, turf chases, trouble at parties.
  Gangs remember you until the feud is settled.
- **Fight** (punch, kick, block, dodge, all weapons; friends/partners/other players can help)
  or **escape** (run, car, climb roofs, swim, hide indoors; enemies lose you out of sight).
- Win: cash drop, respect, sometimes their turf. Lose: wake at hospital minus some money.
  Nothing is ever locked. Later: truce with or join a gang (unlocks its missions).
- Phone cheat app to call off police/gangs.

### Endless life (keep the player engaged)
- Avatar creator: face, skin tone, hair, body, clothes, colours; change looks at shops.
- Regular life: money, food, energy. Buy and upgrade homes (room → apartment → house;
  snow/beach homes too).
- Part-time jobs for money and food: taxi, delivery, farming, fishing, shop counter,
  construction. Volunteering (beach clean-up, helping people, firefighting) earns
  reputation and friends.
- Activities: shopping, fishing, beach, parties, dancing, clubs, racing, trekking.
- Relationships with NPCs or other players: friends and partners (multiple allowed);
  they call/message on the phone; meet, date, gifts, parties; hugs and kisses.
  **Nothing sexual or nude** — anything beyond kissing stays off-screen.
- **Life director**: tracks what the player has been doing and keeps offering fresh
  things — friend calls, invites, job offers, street events, festivals, weather,
  new goals, enemy encounters — without repeating the same thing too often.

### Multiplayer
- Local rooms, no internet or servers (stays offline). One phone hosts, others join.
- Connection: **Wi-Fi / phone hotspot first, Bluetooth as backup** — like Nearby Share,
  pick whichever works. Plan: Android Nearby Connections (Bluetooth + Wi-Fi Direct,
  works offline) through a small Godot Android plugin.
- Note: the plugin needs Godot's Gradle Android build, which needs the Android SDK
  (Google's servers are blocked in the cloud workspace) — sort out when phase 8 starts.

---

## 3. Build plan (phases, in order)

Each phase ends with something playable.

1. **City + movement** — DONE.
2. **Body + combat + phone** — DONE.
3. **Full world** — DONE.
4. **More vehicles** — DONE.
5. **Life** — DONE.
6. **World comes alive** — DONE (0.7.0). traffic on every road (cars, bikes, buses, trucks); random
   encounters instead of a fixed ambush timer (varied type, place and timing, often nothing);
   dirt/mud tracks and off-road trails; special places in every corner (caves, hidden hideouts,
   government palace, science lab, military base, ruins, shipwreck, observatory, waterfall…)
   each with something to find or do; campsites to eat/sleep away from home; second driving
   control style (left/right arrows + accelerate/brake buttons) as a setting.
7. **Interiors** — DONE (0.8.0). walk inside homes (bed to sleep, fridge to store food, wardrobe for
   clothes, furniture upgrades), hospital (heal), shops, cafés.
   Add-ons (Vikas, 2026-12-13): fridge/wardrobe storage for bought food and clothes; a mall
   (shops, food court, café, cinema); hair salon (hair style + colour); body/gender options in the
   avatar (male/female body, more hair styles); fuel stations + optional fuel gauge (setting,
   like hunger); NPC outfits by region (beach wear on the coast, light clothes and hats in the
   desert, jackets and beanies in the snow).
   MORE STYLE (Vikas, 2026-12-14): facial hair (stubble, moustache, goatee, short beard, full
   beard); tops (t-shirt, shirt, hoodie, jacket, suit + tie, kurta, tank top, dress, saree);
   bottoms (jeans, shorts, skirt, track pants, lungi/dhoti optional); swimwear (trunks,
   swimsuit, wetsuit) worn automatically for swimming if you like; winter wear (puffer jacket,
   scarf, gloves, snow boots, beanie); sportswear (tracksuit, running kit, cycling, racing
   suit + helmet); accessories (sunglasses, glasses, cap/hats, earrings, necklace, watch,
   backpack); shoes (sneakers, boots, sandals, heels, formal); makeup (lipstick, eye colour);
   tattoos on arms. Outfit sets per activity (beach, snow, gym, party, wedding, work) saved in
   the wardrobe; event outfits from the Island Challenge.
8. **Relationships + life director** — friends, girlfriend(s) (NPC or player), dates at
   cafés, she follows you until you say bye, take her home or drop her anywhere, calls.
   Romantic moves (hold hands, hug, slow dance, kiss — nothing beyond kissing on screen),
   a friends gang with bro moments (high-fives, hangouts, banter), cinema/movies, pubs/bars.
   Profile set up on New game: name, country, avatar; an in-game phone number = the country's
   real calling code + 10 generated digits (e.g. +91 98765 43210), never real contacts.
   Friends/partners are added to Contacts automatically; share your number with them; real
   players swap numbers over Wi-Fi/Bluetooth (with multiplayer).
9. **Story** — first mission offered on the phone right at the start; missions through
   contacts/messages and subtitles, spread across the whole map.
   MAIN STORY (agreed with Vikas, ~70 missions, 8 chapters, unlocks by in-game days + rep):
   1 Fresh off the ferry (city, cousin Sam) · 2 Garage days (Marco, rival racer Dex, rare cars)
   · 3 Turf war (Red Cobras vs Blue Wolves, betrayal, choose Cobras/Wolves/neither, 3 finales)
   · 4 Coastline (Detective Asha vs smugglers: cove, Harbor Point, wreck dive, lighthouse)
   · 5 Dust and gold (Echo Cave map, Coyote bandits, Old Silver Mine) · 6 Cold trail (plane
   black box, blizzard survival at a campsite, observatory coordinates) · 7 Nova (lab break-in,
   prototype, Fort Granite heli escape, double agent) · 8 The Palace (allies unite, expose the
   corrupt official, island-wide chase). Epilogue: own a business (garage/café/club) for income.
   Side chains: partner, friends gang, Sam's café, rare car collector, hermit's legend, racing
   league, farm life, volunteering, gang truce.
   PARALLEL STORY "The Island Challenge" (proposed 2026-12-14): an adventure league across every
   region with group events (mountain trek to Starview peak, swim race Sunny Bay → lighthouse,
   desert rally, forest orienteering at the ruins, snow survival race, mudpit dirt-bike
   championship, heli photo hunt, island triathlon finale); choices at ~5 decision points
   (help/sabotage the rival, team or solo, keep/share/return the treasure) → 4 endings
   (Legend, Fortune, Guardian, Disgraced). Trophies app (~30 achievements with rewards) and
   event outfits (trekking gear + backpack, swimwear/wetsuit, racing suit + helmet, ski jacket
   + goggles, explorer hat, rally suit, champion jacket, marathon kit).
   RANDOM MINI STORIES (Vikas, 2026-12-14): short 1-3 step stories the life director starts at
   random times and places (any region), built from templates filled with random people,
   places, vehicles and rewards, so they vary each time; some have a choice with 2 outcomes;
   repeatable with variations. Ideas: lost dog in the forest, stranded hiker on a mountain,
   broken-down bus of tourists, runaway horse at a farm, wedding party needs a driver,
   fisherman's boat adrift, kid's kite on a roof, street musician's stolen guitar, mystery
   letter → buried box, old man's last wish to see the lighthouse, food stall rush hour help,
   snowed-in igloo family, desert water delivery, ghost lights at the ruins (night only),
   rival street racer challenge, lost wallet owner search, beach cleanup, birthday surprise
   for a friend, film crew needs a stunt driver, festival fireworks setup.
   PEOPLE STORIES (Vikas, 2026-12-14), each 4-8 missions, unlocked by meeting/closeness:
   - Best friend: road trip round the island, helping him start over after losing his job,
     the big fight and making up, standing by him at his wedding.
   - Friends gang (3-4 friends): bro nights at the pub, cinema marathon, beach party, camping
     trip with a ghost story at the campsite, a prank that goes wrong, group mountain trek.
   - Relatives: cousin Sam (café dream, her first car), Uncle Dev (a fisherman at Harbor Point,
     the storm night rescue), Grandma in Millbrook (farm harvest, her old photo album → a trip to
     the places in the photos), little sister visiting (school project, fair day, keep her safe).
   - Partners (several possible, NPC or player): first meeting → dates (café, cinema, beach
     sunset, mountain view, dance) → meet her friends/family → a jealous ex or a misunderstanding
     → anniversary surprise → moving in. Each partner has her own personality, favourite places
     and arc. Romance on screen stays at holding hands, hugs, slow dance and kissing.
10. **Activities** — fishing, beach, parties, dancing.
11. **Multiplayer** — local rooms over hotspot / Bluetooth.

---

## 4. Current status

Phases 1–6 are built. All 137 automated gameplay checks pass.

Releases: push a tag `vX.Y.Z` (or run the workflow by hand) → GitHub Actions builds the signed
APK/AAB and publishes release "Wildmap X.Y.Z" with notes from docs/releases/vX.Y.Z.md and a
fixed-name `Wildmap.apk`, so `<repo URL>/releases/latest/download/Wildmap.apk`
is always the newest build. Needs the WILDMAP_KEYSTORE_BASE64 / WILDMAP_KEYSTORE_PASSWORD secrets.
This chat session cannot create releases or see Actions runs itself (proxy blocks it); it can
push tags and read the releases list. versionCode = major*10000 + minor*100 + patch (0.8.0 → 800),
same locally and in CI, so builds from either always install over older ones.

0.8.0 — Interiors + fixes (phase 7):
- scripts/interiors.gd: walk-in rooms built at ORIGIN (7000, 2, 7000) past the map edge, door
  fade, EXIT returns you outside; saves while inside store the outside door position.
  Home (bed SLEEP/nap/save, FRIDGE meals, WARDROBE change/save/wear outfits, LAPTOP furniture
  Basic→Cozy $2.5K→Modern $7.5K→Luxury $18K per home, WATCH TV), hospital (DOCTOR $50 heal),
  gun & clothes shops (BUY at the counter), cafés (coffee/sandwich/cake/take-away), Wildmap Mall
  (Threads, Glamour Salon = hair only $30, FreshMart meal packs for the fridge, Food Court,
  Bean Cafe, Starlight Cinema = short movie + 2 h). City: Bean & Brew Cafe (park+1,+1) and
  Wildmap Mall (park+0,-1) blocks; town shops rotate gun/cafe/clothes/cafe.
- Avatar: male/female body, 8 hair styles, beard, trousers/shorts/skirt, hats (cap, beanie,
  sun hat, cowboy) + colours. Modes: all (creator), clothes (shops/wardrobe), hair (salon).
- NPCs: 45% female, regional clothes (coast shorts/sun hats, desert light clothes/hats,
  farm/dry cowboy hats, snow jackets+beanies, forest jackets), cops in caps, soldiers in helmets.
- Fuel (Settings → Fuel, off by default): tank drains with throttle, empty = no engine;
  10 fuel stations ("Fu" on the map) on the highways and the ring road; stop under the canopy
  to fill ($1 per 4%). Fuel bar on the HUD.
- Fixes: traffic queues behind anything stopped (parked cars, you, people) and overtakes
  parked cars via the other lane, never pushes; trekking (floor angle 62°, slower uphill, slide
  off too-steep slopes, only real cliffs are climbable); vehicle camera keeps your chosen angle
  (bus/truck camera higher and further back); abandoned traffic cars are removed when far
  (lag over time); convertible (open roof, driver visible) in traffic and the spawner.
- Smoothness: cached map markers, button layout 8x/s, traffic look-ahead every 3rd frame,
  far NPCs animated at 1/3 rate.

0.7.1 — boards, flat ground, night lights, crash diagnostics:
- No floating text: scripts/boards.gd builds real boards when within 230 m of the player —
  WELCOME TO / LEAVING boards where roads enter every settlement and on the 4 city highways,
  FOR SALE $X / MY HOME yard boards at homes, wooden signposts at special places, names
  mounted on town shop fronts and stall awning plates. City wall signs stay.
- Flat ground: every settlement/suburb building (and the path in front of a house) sits on a
  flattened pad (`terrain._house_pad`, kept clear of roads).
- Night: street lamps (city block corners/sides + island roads near homes + settlement centres;
  heads are one MultiMesh), 6 real OmniLights follow the nearest lamps, glowing head/tail lights
  on every vehicle (scripts/glow.gd shared materials), real SpotLight headlights on the vehicle
  you drive, slightly brighter moonlight/ambient.
- Crash diagnostics (scripts/diag.gd): file logging on phones, heartbeat (memory, objects,
  chunks, npcs, cars, position) every 15 s, running-flag to detect an unclean exit; home screen
  shows "Wildmap closed by itself last time" → copies a report to the clipboard; also
  Settings → Copy problem report. Settings → Background loading (Off = terrain on main thread)
  to test whether worker threads cause the phone crash. tests/soak.gd (`-- --soak 7`) roams the
  island; 7-minute run on desktop: no crash, memory flat ~57 MB.

0.7.0 — World comes alive (phase 6):
- Traffic (scripts/traffic.gd): sedans, taxis, vans, sports cars, bikes (with riders), buses,
  trucks, police cars on city streets and island roads (not dirt tracks). Own road graph;
  kinematic movement in the right-hand lane with rounded corners; stops for people/cars ahead;
  spawns 70-170 m away, despawns past 240 m; count by quality [7, 11, 15]. Crashing into one
  (relative speed > 3 m/s) or taking it (carjack: driver jumps out and runs) makes it a normal
  physics car. New player vehicles: bus, truck.
- Random street events (npc_manager start_event) every 70-260 s, weighted by place/time, often
  nothing: gang ambush (1-4, random side), mugging (save the victim: +$150, rep), thief chased by
  cops ($300 bounty), gang fight, dropped wallet, bandits outside the city (more at night).
- Villagers roam every settlement (up to 5, when within 100 m). NPCs outside the city roam a
  point (`roam_center`, `roam_r`) instead of city blocks.
- Dirt/mud tracks (`terrain.road_dirt`, width 6 m, brown on the map): one to every special place,
  plus 8 cross-country trails between settlements. GPS uses them; traffic doesn't.
- 22 special places (`terrain.places`, flattened pads): Government Palace, Nova Research Lab,
  Fort Granite Military Base, Starview Observatory, Temple Ruins, Shipwreck Beach, Smugglers' Cove,
  Old Silver Mine, Frozen Cave, Echo Cave, Plane Crash Site, Radio Tower Hill, Mudpit Offroad Park,
  Hermit's Hideout + 8 campsites. scripts/places.gd: discovery (toast + map "*"), name signs,
  a stash crate each (OPEN: cash/weapons/armour; observatory & radio tower reveal all places),
  guards (soldiers, security, gangs), restricted areas (base = 3 stars, lab = 2), place vehicles
  (heli + van at the base, dirt bikes at mudpit/cove/some camps). Saved under "places".
- Campsites: SLEEP in the tent (until morning, heals, saves), COOK $3 at the fire. Map "T".
- Settings → Driving controls: Joystick or Buttons (< > arrows + GAS / BRAKE / HAND).

0.6.1 (from Vikas's phone test):
- Pause freeze fixed: closing ANY dialog un-pauses (Settings/Load opened from Pause used to
  leave the game paused forever with no buttons working).
- NPCs never spawn on the player: `_road_point_around` returns null when no open ground
  (e.g. at sea); no ambushes while swimming or driving. Camera never goes under the sea.
- Wanted level: police search around `crime_pos`; out of sight the stars drop one by one
  (every 6 s, every 3 s once >250 m away); cops >160 m off give up.
- Bike rider sits on the seat with hands on the grips (pose solved by IK, see humanoid "ride").
- Vendors stand behind every food counter (spawned within 90 m). Police station block
  (BLOCKS/2+1, BLOCKS/2-2) with 2 police cars.
- Name signs (Label3D, scripts/signs.gd): HOSPITAL, POLICE STATION, MY GARAGE, BULLSEYE GUNS,
  THREADS CLOTHING, STREET FOOD; FOR SALE $X / MY HOME on homes; town shop names; village names.
- Map + minimap icons from `life.map_markers()`: H home (yellow for sale, green owned),
  G guns, C clothes, F food, + hospital, P police, Ga garage; legend in the phone map.

Phase 1 (city + movement):
- Procedural city from seed `20261213`: 8×8 blocks, roads, buildings (shader windows),
  parks, benches, low wall, climbing rock, ladders to roofs.
- Walk, run, jump, climb, mantle, step up curbs, sit; drive cars; touch controls;
  main + backup saves (autosave every 60 s and on pause/close).

Phase 2 (body + combat + phone):
- Skinned humanoid (one draw call per person): elbows, knees, spine; walk/run cycles,
  breathing idle, head look; wave, raise hand, point, hands up, eat, phone call,
  punch/kick combos, block, pistol/rifle aim, hit reaction, 3 dances.
- Pedestrians walk the pavements and cross streets; flee from gunfire; ~20% fight back.
- Health + armor, hospital respawn (fee 50 + 5%), food stalls (EAT $5 = +35 health).
- Weapons: fists, bat, pistol, SMG, shotgun, rifle; auto-aim; ammo; pickups from drops.
- Cash drops from knocked-out people; car hits hurt people.
- Police: 0–5 wanted stars, cops chase and shoot, lose them by staying out of sight.
- Gangs: Red Cobras (blocks 0-1,6-7) and Blue Wolves (6-7,0-1), turf painted on curbs;
  hostile on their turf; ambushes every 2.5–5 min; fight or escape (out of sight / far).
- Phone (PHONE button): swipe pages, Contacts, Messages, Map (tap to teleport), Moves
  (emotes/dances), Cheat List; folders Weapons / Vehicles (spawner) / Player / World /
  Police; toggles show green. Game runs at 10% speed while the phone is open.
- Day/night (1 game hour = 1 real minute), lit windows at night, moonlight;
  rain and fog weather.
- Vehicles: sedan, sports, van, taxi, police car.
- HUD: health/armor bars, money, wanted stars, weapon box (tap to switch).

Phase 3 (full world):
- 9 km island with all biomes, roads, villages, rivers, lakes, sea (see World above).
- Swimming (front crawl, treading water, climb out at shore); cars flood in deep water.
- Trekking up hills; steep terrain is climbable like rock faces.
- 20 rare cars + home garage collection + phone Garage app; phone Map shows the whole
  island (tap to teleport) with a city view toggle.
- Fixed: leaving a car could fling it into the air and kill the player.

Size:
- APK (arm64) ≈ 26 MB; game content well under 1 MB, the rest is the Godot engine.
  The 81 km² world adds almost nothing because it is generated, not stored.

Phase 4 (vehicles): street bike, dirt bike, helicopter, 5 rare super bikes, garage bike
rack, helipads (hospital roof + every village).

GPS & map (added on request between phases):
- Road graph of the whole island (city grid + highways + ring + branches), A* routes.
- Phone Map: your arrow (with heading), tap to set a destination marker, pink route,
  route distance; buttons City/Island view, Find me, Clear marker, Teleport there.
- HUD minimap (turns with the camera): streets, roads, route, destination, north,
  distance left. Tall pink beacon at the destination; "You have arrived" on arrival.
  Re-routes automatically if you leave the route.

Phase 5 (life):
- Character creator (skin, hair style/colour, shirt, trousers, shoes, build) on New game;
  wardrobe at home (free) and clothes shops ($50).
- 8 homes for sale ($2.5K City Loft … $45K Sunny Bay Beach Villa) with FOR SALE / HOME
  signs; at home: sleep till morning (heals, restores energy, saves), wardrobe, save.
- Shops: gun shops (weapons, ammo, body armour) and clothes shops in the city and towns;
  food stalls everywhere.
- Jobs (phone → Jobs): taxi driver, delivery rider (timed), farm hand (hay bales,
  cash + meal). Volunteering: beach clean-up, firefighter, help a neighbour →
  reputation. Checkpoints use a glowing ring + GPS; job status shows on screen.
- Optional hunger & energy (setting): eat to fill hunger, sit/sleep to rest; starving
  slowly hurts, no energy = no running.

Next: Phase 6 (relationships + life director).

### How to test
- Gameplay checks: `godot --headless --path . -- --test`
- Screenshots: `xvfb-run godot --path . --rendering-driver opengl3 -- --shots <dir>`
- Region screenshots: `... -- --world-shots <dir>`; top-down + island map: `... -- --mapshot`;
  bikes/helicopter: `... -- --vehicle-shots <dir>`
- Android export: `godot --headless --path . --export-release Android build/wildmap.apk`
  (keystore path/user/password via `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars; keystore is
  not stored in the repo).
- **CI builds (GitHub Actions, on demand):** Actions tab → "Build Wildmap" → Run workflow
  (version name, platforms all/android/ios, optional GitHub release). Produces a signed
  APK + AAB (Ubuntu runner, Godot 4.5.1) and an IPA (macOS runner; unsigned unless the
  Apple signing secrets are set). Version code = 100 + run number. Secrets needed:
  WILDMAP_KEYSTORE_BASE64, WILDMAP_KEYSTORE_PASSWORD; optional APPLE_TEAM_ID,
  IOS_CERT_P12_BASE64, IOS_CERT_PASSWORD, IOS_PROFILE_BASE64, RELEASE_TOKEN.
  Workflow: `.github/workflows/build.yml`; version helper `tools/ci/set_version.py`.
- Commits are authored as Vikas's GitHub account, not "Claude"
  (from 2026-12-13; older commits keep their original author).
- Signing: release APKs are signed with Vikas's Wildmap key (alias `wildmap`), which he
  keeps outside the repo. Every update must use the same key or Android refuses to
  update (uninstalling would delete saves). First signed build: 0.6.0 (2026-12-13).

---

## 5. Change log

- 2026-12-13 — Project defined, name **Wildmap** chosen, repo created, memory.md written.
- 2026-12-13 — Forest biome added to the plan.
- 2026-12-13 — Phase 1 built: city, movement, climbing, sitting, cars, touch controls, 2-slot saves.
- 2026-12-13 — Added: realistic body movement, enemies (fight/escape), endless-life systems,
  relationships, life director, local multiplayer. Package renamed to com.vi6games.wildgame.
- 2026-12-13 — Multiplayer: Bluetooth added as backup to Wi-Fi/hotspot (Nearby-Share style).
- 2026-12-13 — Phase 2 built: skinned animated people, pedestrians, combat, police, gangs,
  food, hospital, phone with cheat apps, day/night, weather, 5 vehicle types.
  Fixed: touch controls had zero size on screen (invisible) since phase 1.
- 2026-12-13 — Map must be big (GTA-sized) to avoid boring repetition; budget 50–100 MB.
  Rare super cars/bikes to find and park at home as a collection.
- 2026-12-13 — Phase 3 built: 9 km island, biomes, roads, villages, water, swimming,
  climbable slopes, 20 rare cars + garage collection.
- 2026-12-13 — Phase 4 built: bikes, dirt bikes, helicopter, 5 rare super bikes.
- 2026-12-13 — Vikas: city and homes too small for the island → city 12×12, suburbs,
  18 region-appropriate settlements incl. ports, ski lodge, igloo camp, oasis.
  GPS (location arrow, destination marker, routes, minimap) added.
- 2026-12-13 — Phase 5 built + home screen + pause menu + settings. Branding approved
  (rainbow block logo, VI Games mark). Cheats hidden behind phone developer options.
- 2026-12-13 — Map re-laid along a climate gradient (snow was next to desert — Vikas:
  illogical). Added dry grassland region and Prairie Rest village. Engine braking added.
- 2026-12-13 — 0.6.1: phone-test fixes (pause freeze, NPC spawning on player while swimming,
  wanted decay, bike rider/hands, camera under water) + vendors, police station, name signs,
  map icons.


## 0.9.0 (2026-12-14) — DONE
- Stories/people system (story.gd, story_data.gd, people.gd, profile.gd) — see docs/story.md.
- LAN multiplayer: scripts/net.gd (ENet port 47800, UDP broadcast discovery 47801, join by IP fallback,
  10 Hz state sync, remote puppets + kinematic cars, host clock/weather, share numbers, player friends/partner
  saved in save "net", moments together). Menu "Invite a friend" and phone app "Play together".
  Android permissions INTERNET / network state / wifi state / multicast. Bluetooth: not possible without a
  native plugin — not offered. Two-instance check: `godot --headless --path . -- --mp-host` and `-- --mp-join`.
- Beach party (scripts/beach_party.gd) at Sunny Bay 20:00–02:00, DANCE at the bonfire.
- Dog (adopt on home laptop, follows you, saved), business income from biz_* flags daily,
  goodnight hug + breakfast together when sleeping at home with a live-in partner, partner shown inside home.
- Tests: 197/197.


## 0.10.0 (2026-12-14) — DONE
- Sounds (scripts/audio.gd, all synthesised), music (scripts/music_gen.gd: original theme in A minor Am-F-C-G,
  versions theme/dance/chill + sting; 16 kHz; generated on a worker thread after SFX), car radio (RADIO button,
  3 stations), home-screen theme, venue music. TTS voices (scripts/voice.gd, DisplayServer.tts_*; project setting
  audio/general/text_to_speech=true; spoken when a dialog title is a CAST name).
- Multi action buttons: player.context_actions() / life.actions(); buttons action, action2, action3.
- Lifts (traffic.lift_candidate/ask_lift/end_lift, player.board_lift/leave_lift, player.passenger) and
  auto drive cheat (player.auto, _autopilot, car.speed_mul). Map Teleport is a cheat now.
- Parking bays (city_gen PARK_OFF 4.85, painted lines), traffic LANE 2.6, narrower block check.
- Phone perf: settings.apply sets VIEW [3,4,5], lamp lights [0,3,6], physics ticks [30,40,60] and
  max 2 physics steps per frame on mobile (`--phone` arg simulates). Starvation floor 20 HP; hospital feeds you.
- Crash trace: user://trace.txt (flushed per line), previous run in trace_prev.txt, included in the report.
- Nearby Connections (Bluetooth + Wi-Fi Direct) NOT done: needs dl.google.com, maven.google.com,
  repo1.maven.org allowed for this workspace (Android SDK + play-services-nearby + Gradle build).
- Tests: 221/221 (normal and --phone).


## 0.11.0 (2026-12-15) — DONE
- Cutscenes (scripts/cutscene.gd): kinds cook, tv, cinema, parents, dinner_date, night, dress. Built at SET
  (-7000,2,7000), own camera + shots, letterbox, captions, TTS, tap to skip; pauses the tree (cutscene runs
  PROCESS_MODE_ALWAYS). Sitting actors: y = seat top + SIT (-0.88). Lying: rotation.x = +PI/2, feet at foot end.
- people.scene(), together(id, kind, done), partners(), home_partners(home_id), parents_of(); up to 3 partners
  (2nd/3rd need close >= 85); rel.home = home id. Story steps: "scene", "together", "life"; anchor "home:<id>".
  story.invite(who, kind) + _partner_invites (every 4–10 min). Home: partners posed by hour.
- Declined (keep declining): bathing help, love-making/sexual content. Sleepover is fade-to-black, non-sexual.
- Crash work: diag.read_exit_reasons() via AndroidRuntime/ApplicationExitInfo (guarded by user://exit_check.flag),
  heartbeat mem = android.os.Debug.getPss. MSAA off on phones Low/Medium; autosave 40 s.
  Crash cause still unknown at this point: wait for a 0.11 report with the "exit:" line.
- Tests: 241/241.

## Next (agreed 2026-12-15, not built yet)
- Scene plan and the bath/shower/love content rule: docs/scenes.md. Build: washroom in homes (shower + bathtub),
  shower/bath alone and together, love (blanket, fade), gift scene for every gift. Then candidates from docs/scenes.md.

## 0.12.0 (2026-12-15) — DONE
- ROOT CAUSE FOUND for log spam/likely crashes: frozen (kinematic) VehicleBody3D traffic cars made their
  VehicleWheel3D transforms NaN every physics frame -> "Condition !v.is_finite()" errors (thousands/sec) and
  invisible wheels ("bike with no wheels"). Fix: car._puppet_check() swaps physics wheels for plain mesh holders
  while frozen and restores them when unfrozen. Test runs now have 0 NaN errors (`--nanscan` finds any).
- Scene library: scripts/scenes_data.gd (SCENES, MISSION_SCENES, scene_for), generic sets/props/beats in
  cutscene.gd (_generic, _build_set, _prop, _beat), camera Environment per time, own sun (main sun hidden).
  Story: start/end scenes via SD.scene_for; flag biz_* -> business; gift -> gift/birthday; move-in, dog, buy home,
  hospital, cell (died with 2+ stars), swordfish. Washroom in home (interiors._washroom_menu, _frosted),
  bed menu with partner (Goodnight / Cuddle up -> "love"). cutscene.skip_all for tests.
- Tests: 243/243.

## Next build — breakups (BUILT in code 2026-12-15, not in an APK yet)
- You can break up (talk menu, confirm) and a partner can break up with you, but it must be rare and low-key:
  partner only leaves after long neglect (about a week of game days with no contact, closeness very low) and after
  2-3 warning messages; a single missed birthday never causes it. Breakup = short calm scene or message, they move
  out, awkward line when met, can win them back later. p2 (jealous ex) uses your real ex if any.
- Phone map zoom (BUILT in code, phone_ui._draw_zoom_map, not in an APK yet): pinch zoom + drag pan + / - buttons + "me" recenter; tap places pin, long-press/hold to adjust, pin snaps to nearest road; more detail (street/shop names) when zoomed in.
- Breakup code: people._check_neglect (daily), ignored_invite, break_up(id, by_you); rel keys last_contact, pending, ignored, warned, ex, ex_until. Warn at neglect 4 and 6, leave at 9 (neglect = ignored messages/invites + days without contact - 2). Tests 251/251.
- HOLD: Vikas said no APK build until he says (2026-12-15).
- 2026-12-15 (code only, no APK): road corners filleted (terrain._fillet_corners: ring corners and track bends, not
  near towns/junctions), bridges over rivers (terrain road_bridge, _add_bridge with deck/railing collision, terrain under a
  bridge not flattened), fixed road split bug (junction cut snapped to nearest split point, not first within 25 m).
  Vehicles: lower centre of mass, roll influence 0.06, anti-roll torque + downforce on ground, speed-based steering
  (0.55 -> 0.07 rad at 42 m/s), bike lean from steer_in. tests/flip_test.gd (`-- --flip`).
  Auto drive: brakes with a 5 m/s2 curve to stop at the marker, pulls over right in the last 45 m, then handbrake "Parked".
  Dateables spread: riya cafe, zoe beach:Sunny Bay, nisha mall, elena park, aarav pub, leo beach:Lighthouse Point,
  daniel clothes, vikram v:Millbrook. Homes: loft (city, $2.5k), suburb (Coyote Flats $12k), harbor (Harbor Point $15k),
  pinewood ($18k), ranch (Oasis Springs $28k), chalet (Frostpeak $35k), villa (Sunny Bay $45k). Tests 252.

## 2026-12-15 batch (code only, no APK yet)
- Phone: answerable calls (Answer/Decline, talk replies), message threads (read per chat), Settings (Wi-Fi, Bluetooth, airplane, silent, ringtone, message tone, wallpaper), About phone, Camera + Gallery (captured photos only), Calendar (birthdays, anniversaries, plans, morning reminders), Health (steps, fitness, needs), Rides (cab/bus anywhere).
- Life: toilet need (home, mall restrooms, café, pub, gym, Paradise Beach), Iron Gym in the mall (join $250, workouts, Tue/Thu class), weekend plans with friends (volleyball, football, karaoke, board games, hike, boat trip, picnic for two).
- World: Paradise Beach (tourists, snack bar, restrooms), Island Marina (rent jet ski / speedboat), Wildmap Airport + "Family Calling" (only flight off the island), wildlife everywhere, intro film on new game (rewatch from Memories).
- Characters: new outfits (open/Hawaiian shirt, crop top, party dress, jumpsuit, blazer, one-piece, denim shorts, sparkly skirt, board shorts, sarong, patterns), eyes/brows/ears, baked shading on all boxes.
- Up to 3 players per phone (Switch player on the home screen).
- Later on 2026-12-15/16 (code only): glam outfits + Toned build + new hair; sleepwear incl. summer sets (bed and bedtime
  scenes, partners under the blanket); 6 new dateables (sofia, jade, luna, kai, marcus, adrian); climbing (lighthouse,
  radio tower, watchtowers, airport tower: landmarks.climbs); Rohan & Meena baby arc rb_1..rb_10 (covered scenes:
  scan with bare bump, birth under a sheet, baby always wrapped / onesie / bubbles); background pregnant women and
  families with kids (scenery only, never harmable); cheat Mission picker (World folder) with body switch;
  car fling / under-ground rescue (car._sanity), one terrain chunk per frame, coast anchors cached. Tests 284/284.
- Content line (kept): no nudity for adults (towels, foam, swimwear, blankets, sheets), never any child nudity,
  nothing sexual.
- Still open: APK build when Vikas says; crash cause to confirm from the next build's report; Nearby play needs
  dl.google.com, maven.google.com, repo1.maven.org allowed; GitHub release needs keystore secrets + Run workflow;
  ideas not started: gang truce/join, separate premium boutique, stripped engine for a smaller APK.
- 2026-12-16 mission verification: tests/mission_check.gd (`-- --tscript=mission_check`, every mission spot: 1087 OK)
  and tests/mission_play.gd (`-- --tscript=mission_play [--only=id]`, plays all 206 missions; 0 stuck).
  Spots now snap: story.vehicle_spot (clear road lane) / foot_spot (open ground, pavement in the city).
  CRASH FOUND + FIXED: story._cleanup freed mission vehicles even with the player inside -> player used a freed
  vehicle -> engine signal 11. Now kept as parked cars; player._vehicle_gone() exits safely if any vehicle vanishes;
  is_driving() checks the vehicle is valid. Likely the phone crash while driving; confirm with the next build.

## Partners' routine, school, VI6 Playhouse (Dec 16)
- people.whereabouts(id): "home" / "hangout" / "out", per 3-hour block and day; one place at a time. Hangouts only spawn when "hangout"; home only when "home". Hangout spot and pose change per day.
- people.home_activity(): cook, eat, tv, phone, laptop, desk, read, nap, sleep, bath (foam, swimwear), shower (frosted glass), changing, workout. No two partners do the same; one on the bed in the daytime. force_acts is for tests/screenshots only.
- Interiors partner spawn sets global_position after _spawn (seats/bed/tub no longer snapped to the floor = sofa float fix). Bath yaw 0.
- School (SCHOOL_BLOCK) and VI6 Games Playhouse (PLAYHOUSE_BLOCK) are city blocks in city_gen near the start park, each inside a compound wall with one gate. world.school_info / playhouse_info feed landmarks.
- landmarks: VI [dice-6] GAMES logo, SCHOOL menu (weekend fair), PLAY menu, kids scenery (no physics; school weekdays 8-15, playhouse 9-19).

## Performance step 1: pre-built terrain (2026-12-16, code only)
- Vikas agreed to use the size budget (100 MB cap) for performance, stability and polish for a public release.
- Measured: a full-detail chunk took about 24 ms to compute on desktop (heights/noise ~40%, colours/props the rest); turning it into nodes takes 0.2 ms.
- tests/bake_world.gd (`godot --headless --path . -- --no-bake --tscript=bake_world`, about 110 s) writes world/terrain.bin:
  6,400 chunks, heights (2 cm steps, u16) + vertex colours (sRGB bytes) at 32x32, zstd per chunk, 7.3 MB.
- terrain.load_baked() runs at the end of main._ready (after every system added its flat pads). It checks a generator fingerprint
  (heights/colours at 10 points, seed, city size, pad and house counts); if anything changed without a re-bake, the file
  is ignored and chunks are computed as before. `--no-bake` turns it off.
- Chunk terrain from the bake: 2.5 ms instead of 22 ms (8.6x). Heights match within 1 cm and colours within 0.3%.
- world/terrain.bin is NOT committed (.gitignore). CI bakes it before exporting (Android and iOS jobs); local builds must
  run bake_world first. Export presets have include_filter="world/*.bin". At the next build, check that the APK
  contains world/terrain.bin.
- Tests 292/292 (adds "pre-built terrain matches the generator"). mission_check 1087/0.
- Flaky test seen once: the taxi "passenger gets in" (passed on re-run).

## Performance step 2: spawn hitches (2026-12-16, code only)
- New profilers:
  - tests/profile_drive.gd: frame CPU while driving 45 s through the city and out. Run it as
    `godot --headless --fixed-fps 60 --path . -- --tscript=profile_drive [--off=traffic,npcs,...]`. --fixed-fps is needed:
    headless otherwise sleeps about 7 ms per frame.
  - tests/profile_sys.gd: per-system ms/frame, worst frame and frames over 2 ms.
  - tests/spawn_cost.gd: spawn and build costs.
- Found: script logic is about 1.3 ms of the 2.9 ms frame (desktop); the rest is engine/physics. Hitches came from spawning:
  a person's body mesh took about 1.35 ms to build, and traffic spawned up to 3 cars in one frame.
- Humanoid body meshes are cached per look (Humanoid._mesh_cache, static, capped at 400). The same look builds in 0.05 ms instead of 1.35 ms.
- npc_manager._look gives passers-by one of 20 looks per kind and area (city or biome), so the cache hits.
  _warm_looks() builds one look per frame for the current area before anyone needs it. Humanoid.warm(look) builds
  without a scene.
- Car bodies and lights are cached per type+colour (car._mesh_cache). Fixed an old bug: the muscle/rally/monster/hypercar
  extra stripes were added after the mesh was built and never showed; they show now.
- Traffic spawns one car every 0.17 s instead of up to 3 at once; traffic bike/convertible riders use pooled looks.
- npcs.prewarm(pos) at load builds the city and start-area looks up front (npc frames over 2 ms 9 → 2).
- Result (desktop, driving): average 2.86 → 2.25 ms, 95th percentile 4.66 → 2.92 ms; traffic frames over 2 ms 11 → 0.
  Tests 292/292.

## Baby story pacing, growing bump, couples (2026-12-16, code only)
- Vikas: don't put the pregnancy right after the marriage; show the phases with a growing belly over missions; other couples
  should kiss and dance too, not only the player.
- The rb_ arc has been re-timed: news on day 32 (wedding is day 15). New missions rb_0 Newlyweds (day 20), rb_2b The Bump
  (day 44, beach photo) and rb_3b Baby Shower (day 55, couples dancing). Bump stage flags meena_bump1..3. The full table is in docs/story.md.
- Humanoid "pregnant" accepts a stage 1..3 (true = 3). New scenes: rb_newlyweds, rb_bump, rb_shower. The scan uses stage 1.
- landmarks._update_couples: up to 2 couples near the park, beaches and villages: stroll holding hands, kiss, hug, slow-dance.
- Tests 296/296; mission_check 1090/0; mission_play --only=rb_ 13 played, 0 stuck.

## 0.13.0 batch: the improvement list, all done (2026-12-16)
Vikas said "include all these" for the 10-point list. Code done:
- **Driving:**
  - Steering returns faster.
  - Stability assist corrects only over-rotation, and grip assist acts only on small slides; both fade out above 32 m/s and when the car leans.
  - Camera recentres behind the car after 3.5 s, leans into turns, widens the view at speed and jolts on a crash.
  - Traffic plans smooth stops (v = sqrt(2·4·(gap−3))), uses indicators (car.set_indicator, Glow.indicator) and drives slower in rain.
  - Flip test: old and new handling each roll the sports car 2 of 30 runs (the full-lock 47 m/s test is on a knife-edge).
- **Combat:**
  - Sticky aim assist (player.aim_target) that prefers attackers, with red lock-on brackets in the HUD.
  - NPC hit stagger and knockback (_stagger, _push).
  - Cover: something solid within 1.6 m towards the shooter cuts damage 60%.
  - Enemies strafe, back off and retreat (gang members under 25% health).
- **Living city:**
  - Crowd size by hour and rain (npc_manager.crowd_target).
  - Joggers, phone and coffee walkers (_pick_role, look_over).
  - Umbrellas and hurrying in rain.
  - Park hot dog cart and busker (landmarks street life: HOT DOG $4, TIP $2).
- **Missions:**
  - Checkpoints (story._checkpoint, CHECKPOINT_STEPS); "Retry from checkpoint".
  - Side-effect steps (SIDE_STEPS) run only once per attempt.
  - Replay finished missions from the phone (no rewards).
  - New "roadblock" step; minis "stakeout" (tail) and "hot_car" (roadblock + escape).
- **Tutorial:** scripts/tutorial.gd, 10 tips that advance as you do them. Skip; replay from Settings. Holds story calls until done (flags.tutorial_done).
- **Sound:** gravel and tyre-squeal loops when driving, city hum, quiet chill music at Paradise Beach and the park.
- **Graphics:**
  - Water: fresnel sky reflection and wave normals (water.set_sky).
  - Purple/orange dusk.
  - Per-area air (sky_weather.AREA_AIR).
  - Softer snow colours (terrain re-baked).
- **Saves:** atomic writes (tmp + rename); backup code (WILDMAP1:size:base64 zstd) to copy and restore on another phone. Restoring keeps the old main save as the backup.
- **Release:**
  - docs/release/ (store listing, privacy policy, content rating, terms of use).
  - In-game Terms and Privacy agreement before the first game (scripts/legal.gd, POLICY_VERSION; user://legal.cfg), readable from About.
  - Text size setting.
- **Vikas's extra asks in this batch:**
  - The intro has no spoilers (no Sam, no pier meeting).
  - Outfit details: collars, buttons, hoodie, zips, jean pockets, belts, 5 tee prints including the VI6 dice.
  - Hair: texture (strands, highlights, ombre), hair type (straight, wavy, curly), 9 new styles for everyone, 6 more colours.
  - NPCs use all of the new options.
  - People on foot stop at the water's edge (chasers, wanderers, followers).
  - Scenes: couples face each other when they hug or kiss (tests/scene_audit.gd follows moves and turns).
- **Fix:** quitting while music was being generated crashed (audio._exit_tree waits for the jobs).
- **Tests:** 307/307; mission_check 1180/0.

## 2026-12-16 late evening: ads, logos, Untitled Needleworks
- **Logos are identity: never redraw them.** Use `scripts/logo.gd` (textured quads): VI = branding/vi_games_logo.png
  (made by tools/branding/vi_logo.py, same drawing as the approved (c) mark, gap between I and the dice), VI_C = copyright.png,
  UN = branding/un_logo.png (Vikas's patch + wordmark), UN_PATCH = un_patch.jpg. Studio name in text: "VI6 Games" (Vikas, 2026-12-20).
- In-house ads only (scripts/ads.gd). Ad counting: one anonymous report when online; server choice pending.
- Untitled Needleworks (Vikas's fashion brand): "boutique" city block at park+(-1,-1); interiors._build_boutique; avatar.UN_ITEMS
  (un_item / un_owned bitmask in the avatar save); humanoid "brand":"un" puts the patch picture on chest, back collar, back pocket.
- Humanoid look keys: "mannequin" (no face), "bare" (no garment details). Design sheets: tests/mannequin.gd + tools/mannequin_sheet.py -> docs/fashion.
- Saves: 3 players x (main + backup) = 6 files.

## 2026-12-16 night: swimming
- RUN in water = FAST (player.SWIM_FAST 2x); touch button label FAST while swimming.
- Sinking car (VehicleBody3D below SEA-1.6): player gets out and swims (player._do_drive). Safety: NORMAL/SIT below SEA-1.15 always swims.
- mission_play: coast minis use port villages (as the game does); swim steps hold RUN. All minis play, 0 stuck.

## 2026-12-16 night: nearby rooms (Bluetooth / Wi-Fi Direct)
- Vikas added WILDMAP_KEYSTORE_BASE64 / WILDMAP_KEYSTORE_PASSWORD secrets on GitHub.
- android/nearby plugin (Java) built by GitHub -> addons/wildmap_nearby/bin AAR (CI commits it). Export plugin adds it to Gradle exports only.
- scripts/nearby_peer.gd = MultiplayerPeerExtension over the plugin (note: _get_packet_peer must report the NEXT packet's sender).
- Room menu: "Host a nearby room" / "Host a Wi-Fi room"; nearby rooms listed in blue. Release APK on GitHub uses Gradle so it has nearby.
- Legal POLICY_VERSION 2 (nearby + permission wording); everyone re-accepts once.

## 2026-12-16 night: real-player partners (Play together)
- Joining never moves anyone or changes saves; same island on every phone. Each phone keeps its own time/weather (host can turn "Share my time and weather" on).
- net.player_menu: wave, high five, selfie; friends: gift (from your gifts; lands in theirs), hug, dance, invite to my home; partners: kiss, slow dance, cook/TV together at home, break up; Block.
- Two-person moments ask the other phone (Yes / Not now): net.ask -> _req -> _req_yes -> _do on both phones; each moves only its own player.
- Home visits: interiors.enter("home", ..., {guest_level}) shows host's furniture, only EXIT works (interiors.is_guest). Players see each other only in the same place: net.where() = "" / kind / "home:<id>". Leaving the room walks a guest out.

## 2026-12-17: Untitled Needleworks collection from Vikas's drawings
- Sheets: docs/fashion/designs/<id>.jpg (drawn on our templates). tools/fashion/items.json lists id -> sheet, body, slot, logo spot.
- tools/fashion/fashion_import.py -> fashion/<id>.png (front|back|side atlas, alpha = cloth) + .bin (skinned voxel "visual hull" mesh, 2 cm, greedy faces, planar UVs) + fashion/meta.json (main hue, slot, hem, logo spot, under-layer).
  Bare body = per-pixel median of all sheets of that body (two template versions exist). Background flood-fill + grey rules drop template differences.
  Bones: inside box / nearest; sleeves always go with the arm; joints (elbow, knee, hip) drawn twice so bending never opens a gap.
  After re-running it: `godot --headless --path . --import` (else Godot keeps old textures). Body boxes: tests/body_boxes.gd -> tools/fashion/body_boxes.json.
- scripts/garment.gd: mesh loader, colour shader (hue shift; colour wash for white/grey/black; Black/White), layer bias (shoes < bottom < top < hat < neck < wrist),
  bottoms cut above a long top's hem (UV.v = rest height), base_look (skin under open pieces, cloth colour under closed ones).
- avatar: UN_ITEMS (26, f_/m_), slots exclusive (dress = top+bottom, tuxedo = top+bottom+shoes), worn + colours saved as text (un_wear, un_cols), try-on in store.
  Changing basics in a wardrobe takes the piece over them off; saved outfits remember pieces. Swimming takes them off.
- Only sold at Untitled Needleworks (interiors._build_boutique, 12 mannequin looks). Export: include fashion/*.bin, fashion/*.json.

## 2026-12-17: 0.13/0.14 crash investigation (Samsung SM-E346B, Mali-G68)
- Pattern in all 4 reports: 60 fps for minutes in menus; right after the intro, the first 6 traffic vehicles spawn,
  fps falls to 17-35, terrain jobs 14-20, mem +100 MB, then native crash (reason 5, status 11). Two "killed by signal 9" too.
- 0.12.0 vs now, same scene, headless: static memory 82 MB vs 121 MB (+40 MB); not enough alone to explain it.
- Not reproducible here (no phone GPU). Next step: diag.gd decodes Android's tombstone (getTraceInputStream, tombstone.proto)
  into the report: signal, crashed thread name, frames (library +offset, Godot build id). Symbolize libgodot_android.so
  offsets with Godot 4.5.1's Android debug symbols. tests/tomb_test.gd checks the decoder.
- A 0.12.0 worktree for comparisons: `git worktree add /tmp/w012 330fe22`.
- Code review (2026-12-17, everything changed since 0.12.0, looking for engine-crash patterns): no deep recursion;
  terrain worker threads only build plain data and no gameplay code changes terrain data at runtime; textures/meshes
  are made on the main thread; traffic riders are freed. Person meshes are 1.6x heavier than in 0.12 (~2000 vs ~1200 verts).
  Found and fixed a big load spike: entering a building or a cutscene (staged off the map) unloaded all land and rebuilt
  it on return (that's what reports show right before crashes: chunks 49 -> 32, jobs 14-20). Terrain now keeps its land
  while you're off the map; traffic waits until the ground around you has loaded. Not proven to be THE crash: the
  tombstone in the next report will say.

## 2026-12-17: getting ready ahead + developer console
- Terrain "ahead" (terrain._ahead_keys): 3x3 full-detail chunks with collision around nav.destination (missions, jobs,
  rides, map marker) and a 5 s look-ahead when driving > 18 m/s; max 18 extra chunks; queued after the ring around
  you (ring 99), so it only uses idle time. tests/ahead_test.gd: marker land ready, teleport there 0.7 ms.
  Off-map (buildings / cutscenes) keeps the current land (no unload/rebuild).
- Developer console (scripts/dev_console.gd, main.console): a Godot 4.5 Logger catches every engine/script error and
  warning with file:line and the script call stack (worker threads too), shows a corner badge + console overlay
  (Errors only / Copy / Clear, live hb stats), saves user://console.log (+ .prev of the last session) and adds both to
  problem reports. Settings -> Developer console (on by default in testing). Before public release: ENABLED_DEFAULT
  false + settings default false. A clean new-game session (intro + city + traffic): 0 errors, 0 warnings, so the
  phone crash is native (engine/driver): the tombstone decoder will name it.

## 2026-12-17: Android back froze the app
- Report: on the home screen, opening Settings / Switch player / any page and "closing" it left the app stuck.
  The X already returned home (checked with simulated taps). The phone's back gesture was the problem: Godot's default
  quit_on_go_back quit the app, which on Samsung left it frozen on the last frame.
- Now project.godot config/quit_on_go_back=false and main._on_back(): console -> close; dialog -> close (home pages go
  home); home screen -> "Leave Wildmap?"; phone -> close; menu -> home; in game -> pause menu. tests/back_test.gd.

## 2026-12-17: THE crash found - looping sounds read past their buffer
- 0.14.1 reports (2 crashes) had the tombstone: SIGSEGV SEGV_ACCERR in thread 'AudioTrack', page-aligned fault address.
  Symbolised with Godot's own `Godot_native_debug_symbols.4.5.1.stable.template_release.android.zip` (GitHub release
  godotengine/godot-builds 4.5.1-stable; build id 51ca91226c11fafc matches): AudioStreamPlaybackWAV::decode_samples<short>
  <- _mix_internal <- AudioStreamPlaybackResampled::mix <- AudioServer::_mix_step <- AudioDriverOpenSL::_buffer_callback.
- Cause: Godot 4.5.1 mixes a loop up to and including sample loop_end and does not pad AudioStreamWAV data. audio.gd set
  loop_end = sample count, so every loop read 2 bytes past the buffer. Harmless unless the buffer ends on a page
  boundary -> Android kills the app. Random timing, typically right after the intro when the city hum loop starts.
- Fix: audio.gd `_wav` appends PAD=8 samples (start of the sound again for loops = seamless wrap; silence for one-shots).
  tests/audio_pad_test.gd checks all 33 sounds (12 loops). Rule: any AudioStreamWAV made in code must be padded.
- How to symbolise next time: download the symbols zip above, `llvm-symbolizer --obj=arm64-v8a/libgodot_android.so <offsets>`.
- 2026-12-17: version 0.14.2 (1402) set with Vikas's ok, for the sound-crash fix.

## 2026-12-17: 0.14.2 feedback (code only, not built)
- Calls: phone_apps._show_call re-shows the call after any other box closes (ring loop), X/back declines, incoming_call waits out cutscenes; story._send_offers waits for a free screen instead of a fake "is calling" toast.
- Shopkeepers behind counters were built with yaw PI (facing the wall): now 0.0 (yaw 0 = facing -Z, toward the room).
- Needleworks menus use avatar._un_open (left panel + main.preview_avatar); closing removes unbought try-ons.
- Fashion importer: alpha dilated by ceil(VOX*PPM)+1 px (hull faces reach one voxel past the outline), colour bleed from a 4 px eroded core. Re-run importer + godot --import after changes.
- Opening: play_intro = intro_city, intro_call, intro_ferry, arrival, pickup_drive, park_lunch; story._first_job marks c1_1 done (+$50, fed) and starts c1_3. c1_3 after c1_1 (day 0), c1_2 after c1_3, c1_4 after c1_2. c1_1 no longer has the arrival start scene.
- dialog_ui: a row with "prev" draws < value > arrows (left hit = prev, right = call). avatar._cycle(key, n, title, step). avatar.open(..., back) adds "Back: your profile"; main._new_game_profile/_new_game_look.
- npc._check_stuck: no progress for 2 s -> reverse; 3rd time and >30 m from you -> back to the corner/roam centre. Roam points must be in line of sight.
- landmarks: kids placed with a physics box test (_kid_spot), each gets a StaticBody3D capsule (_kid_body, no health). city_gen: front-middle lamp shifted 4.5 m on SCHOOL/PLAYHOUSE blocks.
- cutscene: set "playhouse", beat "bounce", prop "golf_ball", kid speakers captioned "Kid". landmarks._play_menu plays ph_* scenes.
- auto_test step 0 declines a leftover ringing call (calls now persist until answered).

## 2026-12-17 (evening): mission money + waiting missions (code only)
- story steps: ["pay", amount, "what"] and ["buy_home", home_id] (charge, mark owned, update sign; wait with an objective if short). Choice options take an optional 3rd value = cost (disabled if you can't pay).
- story.cost_of(id) sums them; available() is false while money < cost (unless done); _send_offers texts a one-time "save $X" hint (flag cash_hint_<id>).
- story._track_money: per-frame money diff while a mission is active -> _earned/_spent; "Mission complete" shows "Earned +$X  Spent -$Y" (reward included in earned). Trophy bonuses are paid after, separately.
- City Loft price 1200. Chapter 1: c1_5 after c1_2, c1_4 after c1_7 (day 3), c1_8 after c1_4.
- Waiting: an "hour" step outside its hours calls _park() (waiting[id] = step, side-steps, checkpoint, earned/spent, hours); _check_waiting every 2 s resumes when in hours and you're free, else messages once. Saved in to_save "waiting". start(id) on a waiting id resumes it. Missions app lists ⏳ waiting missions.

## 2026-12-17 (night): gender words, street couples, roads (code only)
- words.gd: {Bro}, {Brothers}; cutscene captions are filled (Words.fill) like mission text.
- Couples (landmarks): spawn and walk only off roads (_road_here = terrain.on_road or world.on_street); acts weighted to stroll/hug, kiss ~1.5 s; each member has a SceneryBody (AnimatableBody3D, group damageable, on_hit) -> act "flee" 7 s then removed; punching sets wanted 1. city_gen.on_street(x, z) = on asphalt.
- Roads (terrain): _limit_grades relaxes heights over the whole network (fixed: bridge decks, city edge, track destinations), then pins dirt tracks that run beside main roads to the road level and relaxes again. _junctions = deg>=3 or sharp bends; _crowded = pieces within reach of another. Each non-crowded piece gets a solid BoxShape surface (top +0.12 road / +0.08 dirt), trimmed 12 m off junctions. height(): road flat to edge+2.5 m (ground 5 cm under the surface), wide banks; asphalt wins over pads; bridge banks cut back to deck-0.1. Lamps skip roads. Airport jets moved.
- Checks: tests/road_check.gd (heights) and tests/road_drive.gd (raycasts on real collision; dirt tolerance 0.8 m). Terrain must be re-baked after terrain.gd changes (bake_world).

## 2026-12-17 (night, later): indoor life, public toilets, animal legs (code only)
- interiors._person gives every indoor person a SceneryBody and a _life entry (kind keeper/walker/diner/statue/dancer). _walker(ring, windows, look) walks the 12-point fountain loop, detours to the nearest shop window; _diner(table, side, look) sits on a _table chair eating. Geometry (tables) must be added before _end().
- life._build_public_toilets(): WC blocks at park corners, fuel stations, villages (spot search avoids roads/houses via _house_grid); toilets[] door points; map icon "WC"; RESTROOM action. use_toilet plays scene "toilet" (set "restroom"; beats hide/show/place/sound added to cutscene).
- wildlife: quadruped legs are separate hinged MeshInstances (_legs[kind]); _swing() per frame. people._make_dog has legs + _dog_stride().


## 2026-12-18: tattoos, Wildmap Life, two-floor mall, indoor view, movies, big bridge (code only, not built)
- Tattoos: scripts/tattoo.gd (DESIGNS 19, INKS 6, SPOTS 12 with bone/zone/size/price, GARMENT_COVERS), line-art PNGs in tattoos/ (tools/tattoos/make_tattoos.py). Humanoid draws them as alpha-scissor quads on bones, only on bare skin. avatar.gd: tattoos dict saved as "tattoos"; Ink Studio menu (ink_menu/_ink_spot) with try-on, Turn around, laser removal $60. Content line: no spots on private areas (they are always covered, so a tattoo there could never be seen).
- Wildmap Life (city_gen LIFE_BLOCK, type "life"): one big building like the mall, two floors: Ink Studio + Juice Bar downstairs, Iron Gym + Yoga Studio upstairs (yoga_class scene, set "yoga"). Gym removed from the mall; the old standalone gym is gone. City fingerprint kept (block built into a throwaway to keep the RNG sequence).
- Mall: two floors (UPPER_Y 3.6): escalators (carry you), stairs, light post-and-rail balcony railings. Ground: Threads, Glamour Salon, FreshMart, Bean Cafe, Restrooms (no keeper). Upstairs: Food Court, Gift Shop, Starlight Cinema. Stations check the floor.
- Shopkeepers: every keeper faces the customer (yaw = atan2(-n.x, -n.z)); tests/keepers_test.gd covers all room types.
- Indoors: interiors._indoor_view swaps the game camera to a plain dark backdrop (copy of the world environment, no fog) and hides the sea; cleared on leave/teleport. clamp_inside keeps the try-on camera within the room. tests/indoor_view_test.gd (43 spots, 9 room types).
- Movies: Starlight Cinema plays scene "cinema_show" (new set "cinema": stepped red seats, big screen) with the title as {movie}; home TV plays "home_tv" on the sofa; movie_marathon (fg_2, "at the mall") now uses the cinema set. cutscene.last_kind records the last scene asked for (tests).
- Phone chat: bubble rows, drag scrolling, opens at the newest message. Volleyball scene: near team yaw 0, far team 180.
- Big bridge: terrain.big_bridge_index() = longest paved bridge (258 m, x -3288..-3546 on z 0). _suspension(): two red towers in the river at 25%/75%, legs outside the railings, crossbeams from 9 m up, main cables (parabola between towers), hangers every 4 m, anchor blocks at the banks; no mid pillars. road_drive still 0 blockers. terrain.bin unchanged (heights untouched).

## 2026-12-18 morning: swimwear underneath (code only, not built)
- Home wardrobe row "Swimwear underneath" (< > over None + every saved outfit that is swimwear). life.swim_outfit (a copy of the outfit, saved as "swim_outfit"). player._update_swimwear uses avatar.look_in(swim_outfit) when set (Needleworks pieces come off), else the standard swimwear.
- avatar.SWIM_TOPS [9 Swimwear, 10 Wetsuit, 18 One-piece, 30 High-waist bikini], SWIM_BOTTOMS [5 Swim shorts, 8 Board shorts]; is_swim_outfit: any swim top; men also swim bottoms with a T-shirt/tank (decorum: women always need a swim top). Saved swimwear outfits show "Swimwear" under their row.
- life.to_save now returns copies (outfits, furniture, swim_outfit). player.body_look keeps the last built look. tests/swim_choice_test.gd PASS.
- Tattoos in swimwear: the high-waist bikini (30) now shows arm, back and collarbone tattoos like the bikini; on women in a bikini the shoulder-blade tattoo sits above the strap (dims back_y 0.27). Tattoos under swimwear stay hidden.

## 2026-12-18: mission scenes show what you chose (code only, not built)
- scenes_data.CHOICE_SCENES maps mission -> {choice flag: scene or [scene, lines]}; choice_scene(mission, flags). story._complete plays it in place of the plain end scene. story._run_flags holds the choices made in this run (replays can choose differently); after loading mid-mission the saved flags are used.
- New outcome scenes: side_cobras / side_wolves / side_none (c3_6), trek_team / trek_solo (ic_1), orient_fair / orient_cheat (ic_4), chest_keep / chest_share / chest_give (ic_7), biz_garage / biz_cafe / biz_club (c8_7), rohan_garage / rohan_stall (bf_3), rohan_walks (bf_4 "I've had a lot going on"; sorry keeps make_up), sam_cafe_paid / sam_cafe_work (sam_1), parents_cafe with "ports" lines for the lie (_p1), ex_calm / ex_fight (_p2), stargazing (_p4 "just enjoy the stars"; propose keeps proposal).
- New props: chest (open treasure chest), stall (street food stall with awning). tests/choice_scenes_test.gd PASS.
- Next (Vikas, 2026-12-18): scenes for every mission that shows something (fights, races, finds, story moments); plain drop/pickup/drive missions can stay without.

## 2026-12-18: mission moment scenes, scene audit, mark-as-completed cheat (code only, not built)
- 27 new end scenes for missions that show something (MISSION_SCENES): hired (c1_5), grandma_hug (c1_6), park_rescue (c1_7), dex_loses (c2_6), asha_meet (c2_8), cobra_payday (c3_2), farm_hideout (c3_4), confession (c3_5), cobra_rising / wolf_pack / no_masters (c3_7a/b/c), truce (c3_8c), night_boats (c4_3), ledgers (c4_4), lighthouse_ambush (c4_7), cove_raid (c4_8), varga_reveal (c4_9), kids_medal (c6_6), asha_hospital (c6_8), inside_man (c7_4), lin_safe (c7_7), gathering (c7_9), allies (c8_2), varga_arrest (c8_5), meet_gang (fg_1), prank (fg_5), anya_hug (anya_1). The mission talk lines these scenes now show were removed from the missions (33 lines), so nothing is said twice.
- tests/scene_audit.gd checks every library scene line by line from the camera: speaker in the picture, not hidden behind someone, facing the people or the camera, nobody inside anyone, camera not inside anyone; INTENDED lists the scenes where looking away is meant (fishing, steering, the screen...). Found and fixed real bugs in old scenes too: baby_care / baby_feed / gym_weights / ph_ballpit / ph_golf / truce / confession / lin_safe / orient_fair etc. people facing away; headlines newsreader with her back to the camera; ph_trampoline and wk_boat seen from behind; hidden speakers (allies, business, rb_bump, rb_shower, the_ex, kids_medal, ledgers, ex_calm, baby_scan); off-screen speakers (briefing, rb_newlyweds, wk_football, wk_karaoke, yoga_class, plane_flight, ph_golf, night_boats). tests/scene_flow_dump.gd prints every mission with its scenes and lines for a flow review.
- Cheat "Mark as completed" (mission picker, and a "Complete Mission" icon in the cheat World folder): story.cheat_complete() skips the steps left but keeps what they leave (home bought free, first choice answer unless already chosen, flags, outfits, trophies, people met, closeness, memories), then the normal ending. tests/cheat_complete_test.gd PASS.

## 2026-12-18 noon: tattoos sit on the skin, clothes cover them naturally (code only, not built)
- Vikas: "tattoo must be on the skin not on the cloth; if any strap or cloth comes over it, let it come; show what is visible."
- humanoid records every box on tattoo bones (chest, spine, arms, shins); humanoid._ink_masks looks along each spot's face at the outermost box per cell (16x16): skin -> ink shows, cloth (strap, band, sleeve, painted top) -> that part hidden. The ink sits just above the outermost skin. Computed lazily (_masks_of) only for people with tattoos (~7 ms per new look on the sandbox CPU). tattoo.gd material is now a ShaderMaterial (design x ink, cut by the mask). Zones (Ink Studio "under your clothes" note) come from the masks. Removed the earlier "raise the back tattoo above the bikini strap" hack: tattoos stay where you put them.
- Fixed by this: collarbone tattoo no longer drawn on tank tops/dresses (it was on the cloth). Needleworks garments still hide whole zones (GARMENT_COVERS). tests/ink_mask_test.gd PASS.
- UN pieces and tattoos: the Needleworks meshes now cover the ink by their own shape (no whole-zone hiding): open backs (halter / plunge dresses) show back and nape tattoos, necklines show what's bare, sleeves and trousers hide what's under them.
- BUG FIXED (decency): under a UN top worn alone, Garment.base_look used the bikini (top 9) for women, which also made the hips skin-coloured and the legs bare, so a crop shirt with your own trousers looked like nothing below the waist. The base under a UN top is now a skin-toned tank (top 6) for everyone; your own bottoms stay.
- There are no Untitled Needleworks swimwear/bikini pieces yet (the 26 pieces are dresses, tops, jeans, shorts, caps, shoes, jewellery).

## 2026-12-18 afternoon: Needleworks swimwear (code only, not built)
- Two design sheets Vikas sent on 16 Dec (missed before): f_string_bikini "Teal String Bikini" $140 (slot dress) and m_swim_briefs "Navy Swim Briefs" $80 (slot bottom); appended at the END of UN_ITEMS (indices 26, 27) so saved owned/wear indices stay valid. Sheets in docs/fashion/designs/.
- Importer: items.json "drop_grey" (string bikini): grey body shading drawn on the sheet (curves, skin through bows) is never cloth; thin coloured strings are thickened by painting the grey within 3 px with the string colour (thicken_strings in load). The visual hull loses the thin front neck straps (the side view draws them going to the back of the neck), so from the front the top reads strapless; ties and back bows are there.
- avatar.UN_SWIM: outfits with these count as swimwear ("Swimwear underneath"); look_in keeps them; if you're wearing them when you jump in, you swim in them. Tattoos: no zone hiding (they cover by shape). tests/un_swim_test.gd PASS.

## 2026-12-18 afternoon: fg_7 "Riverside Rumble" (code only, not built)
- Vikas's mission: the gang on the grass by the river (x:-3300,-40, under the big bridge), rivals start a fight, you and your friends fight them, a bullet hits you, friends get you to hospital, surgery (bullet out, bandage), a few days in hospital, discharged.
- Steps: goto river -> scene river_rivals -> fight (6 rivals, fists/bats) WITH Rohan, Kabir, Priya, Tara fighting beside you -> scene shot_down (you fall, friends chase the shooter, Tara calls) -> warp hospital (new step: teleport + health full) -> scene surgery -> scene recovery (bandaged, friends visit, doctor) -> days 3 -> memory + closeness. Giver Rohan, after fg_6, $300.
- New engine pieces: fight step 7th element = friend ids who fight with you (civ NPCs with their looks, can't be knocked out, always on the nearest rival, removed after); "warp" step; set "riverbank" (river, far bank, the red bridge); scene options "patient" (men shirtless, women in a hospital gown) and "bandaged" (look key "bandage": chest wrap + shoulder strap); the "mode" beat with "lie" now really lays someone down where they stand.
- Hospital set: the black heart monitor that blocked every hospital scene moved to a stand by the wall at the head of the bed; baby_scan's scan machine moved to the head end.
- npc.gd fix: an NPC whose target was freed while it was staggered read a freed object (error spam); now it stops and wanders.
- tests/river_mission_test.gd PASS; scene audit PASS.
- Patient looks (Vikas: "let female go shirtless instead of gown, blood needed"): declined topless for women (content line: no adult nudity); instead women get a light-blue surgical drape band across the chest (no gown), shoulders and upper chest bare. "patient" scenes add a bullet wound with a little blood high on the LEFT chest (look key "wound"); "bandaged" shows the dressing with a small blood spot over it. Men shirtless as before.

## 2026-12-18 evening: a real minimap (code only, not built)
- Vikas: "the minimap shows a plain screen, no rivers; I end up in the river or hitting hills, rocks, trees."
- terrain._compute_chunk now makes a minimap picture per chunk (one pixel per vertex, from the ground's own colours, hill-shaded; water blue, deeper darker) -> terrain.map_tiles[chunk]; _add_props records trees/rocks/small plants -> terrain.map_marks[chunk]. Both dropped when the chunk unloads. Worker-thread work, no extra noise maths.
- touch_ui: the minimap is drawn in its own clipped Control (_mini, _paint_minimap): sea-blue base, city grey, terrain tiles (rotated with the camera), village houses (brown), trees (dark green dots), rocks (grey), then roads, route, places, arrow as before.
- tests/minimap_shot.gd makes pictures (river by the bridge, forest, city, coast).

## 2026-12-18 evening: Serene Spa (code only, not built)
- SERENE SPA front in Wildmap Life (ground floor, east wall at z 7) -> life.spa_menu(): Full body oil massage $40 (scene spa_massage, energy +50, 1 hour) and Head and shoulder massage $20 (spa_shoulders, energy +20).
- spa_massage: set "spa" (warm room, massage table head at -Z, candles, towels); scene option "massage": [i] = face down ("lie_down" mode, new), back bare, towel round the hips to mid-thigh (look key "towel_wrap"), both genders; the front is against the table, nothing else shows (content line kept). Tattoos on the back show.
- scene_audit knows "lie_down". tests: scene_audit PASS, suite 331/331.
- Bed scenes (Vikas: "in cuddle and sleep they go far away; they should come close or kiss"): "love" (Cuddle up) and "night" (Goodnight) now roll the two onto their sides towards each other and close the gap (new beat "roll": degrees about the body's head-to-toe line, negative = face +X); love ends on a soft goodnight kiss line. The old turn_lie made their heads swing apart.

## 2026-12-18 evening: whole-island entrance audit (code only, not built)
- Vikas: "check overall for faults: mall entry blocked by a street light, a snow home on a hill with no stairs, etc." and "if a foot path is floating make it stairs that follow the slope".
- tests/reach_audit.gd checks all 88 entrances (homes, shops, WCs, places): solid things in the 3 m in front of the door (lamps, trees, rocks, boards; people/cars and the ground itself skipped), door height against the ground, and the walk from the door to the nearest road (too steep, or water). tests/reach_pics.gd renders spots (--at=x,y,z,fx,fz;...).
- Found: Frostpeak chalet on a cliff ridge (186% slope to road), Suburb house (213%), Pinewood and Ranch steep; 6 WC huts hanging off slopes or in holes (one 8.5 m off a cliff). City doors, mall, Life centre, shops: clear.
- Fixes: life._walkable_home(): a home for sale is the nearest house of its kind with a level door and a walkable, dry way to the road (others only as a last resort); life.nearest_road_point(). WC huts: up to 40 tries for a spot where the 4 corners and the door are within 0.6 m of level and dry, plus a grey plinth under the hut. terrain._structure: house front path is six 1 m slabs that follow the ground (snapped 18 cm risers, solid down into the ground), so it is flat on flat ground and stairs on a slope, never floating.
- Result: reach_audit PASS, suite 331/331, scene_audit PASS, road_check clean. Pad count unchanged (bake still valid; CI re-bakes anyway).

## 2026-12-18 night: shores, road corners, changing rooms, beach life, hidden console (code only, not built)
- River/sea exit (Vikas: "stuck between swim, walk or climb at some places"): tests/shore_exit_test.gd swims to the bank at 70 river/coast spots. Before: 17 stuck (swim<->walk flicker at depth ~1.2 m; climb<->walk ping-pong on banks between 62 and 65 deg). Fixes in player.gd: leave the water only where ground is above SEA-0.95 (re-enter below SEA-1.15: hysteresis); terrain is climbable when n.y < 0.5 (just steeper than floor_max 62 deg, so no can't-walk-can't-climb band); a climb looks 1.6 m ahead and holds the face (slanted banks), steps onto the slope when the face levels off; swimming into a face too tall to pull up onto starts a climb. After: 70/70 (one is a long cliff climb, steady).
- Roads (Vikas, again: "broad / curved corners on highways and at + and T, we can't turn at speed"): terrain._fillet_corners: highway bends trimmed up to 130 m (was 85), tracks 40 m; bends near a junction get a smaller curve (trim <= distance to the junction - 65 m) instead of none (was: none within 110 m). New terrain._build_corner_arcs: for each junction outside the city, each pair of neighbouring roads (25-155 deg apart) gets a curved strip across the inside corner (r 34 m roads / 16 m tracks, walked along the road pieces), heights blended from the roads (_blend_road_height), skipped on steep hillside junctions; corner_arcs + _arc_grid; _road_info considers them (shapes the ground) but a road always wins inside its own width, and a main road's level wins on its asphalt over a steep track joining it (fixed a bump at a track junction). Drawn as asphalt without centre line, no solid box. Not in traffic/nav graphs. bake_fingerprint includes the arcs (re-bake: CI does it). road_drive: tracks' last metres on a main road's asphalt are checked at the main road's level.
- Changing rooms (Vikas: "any changing rooms near beaches? add where people picnic or swim; turn off the outfit change when you fall in water"): life._build_changing_rooms: 14 striped huts (2 at Paradise Beach, seaside villages, all 8 campsites) on level dry ground; CHANGE button -> Into swimwear / Back into your clothes (player.change_swimwear; swim_changed stays on in and out of the water). Settings "Swimwear in the water" now defaults Off (new key auto_swimwear2): you swim in your clothes unless you changed. Map marker "CR".
- Beach life (Vikas: "NPCs sunbathe, walk in swimsuits, lie on the chest with bare back"): landmarks._beach_look/_lie/_towel/_add_walker; Paradise Beach now has face-down sunbathers on towels (top undone: bare back, front against the towel, swim bottoms on), strollers along the water, plus the old ones in swimwear; seaside village beaches (not snowy Glacier Bay) get sunbathers (half face down), strollers and a swimmer in the daytime while you are near. Adults only, decorum kept.
- Developer console (Vikas: "console on/off in a developer menu only I can open by a specific action"): removed from Game settings; phone Settings -> About -> tap Build number 7x (Developer options, as before), then tap the "Developer options" title 10 times quickly -> studio tools (saved per device in settings.studio): Developer console ON/OFF, Open the console, Hide studio tools. dev_console now defaults Off.
- (2026-12-18 night) Studio tools now also ask for a password after the 10 taps (Vikas chose it; never write it in the repo or docs: public repo). phone_ui.STUDIO_HASH = sha256("wildmap-studio:" + password); 3 wrong tries lock it for 2 minutes; text_input.ask(..., secret) hides the typing. tests/studio_lock_test.gd (right-password check needs env STUDIO_PW).

## 2026-12-18 night: version 0.14.3 (1403)
- Vikas said "ok ready to build": export_presets.cfg (Android, iOS) and menu.gd VERSION bumped to 0.14.3 / 1403; release notes docs/releases/v0.14.3.md (the workflow uses them for the GitHub release). Vikas runs the workflow himself.

## 2026-12-19: 0.14.3 feedback (code only, not built)
- Graphics question answered (small racing games look real: baked lighting, PBR textures, post-processing, small streamed tracks; Wildmap stays procedural/blocky for size and low phones).
- Roads over water: tests/causeway_audit.gd found 28 stretches of road running over rivers/sea on banks of earth (the bridge finder skipped water crossings that touch a road piece's end). terrain._bridge_wet_runs turns them into bridges (straight chords, deck >= SEA+2.6 inside) before _limit_grades; 0 left. The 719 m coast road into Port Marlin (Vikas's screenshot) is now the second suspension bridge, white (big_bridge_style: 1 red = longest river bridge, 2 white = longest along the coast). Bridge decks and railings are solid piece by piece in every chunk they cross (_bridge_cols; long bridges were not solid near their ends until the middle chunk loaded); railings stop 16 m short of a junction end; twin bridges (two tracks on one crossing) get no railings between them. road_drive / road_check / reach_audit PASS. Homes and WC huts walk to the nearest land road (not onto bridges); WC huts also need a walkable way from the road.
- Washroom scenes (shower, bath, together): clothes off (Needleworks pieces too), towel round the hips, women a towel band round the chest, barefoot.
- Toilets: hinged doors in cutscenes (cutscene._door + beat "door" Vector2(index, degrees)). Mall/café restroom: the cubicle door swings shut behind you and opens after. New "toilet_hut" (small WC huts, from outside: in, door shuts, flush, out, hands at the basin beside the door) and "toilet_home" (your bathroom: in, door shuts, flush, hands at the sink; toilet added to the washroom set). life.use_toilet(kind) / toilet_row(kind).
- Vikas: no changing rooms; every WC / restroom lets you change into swimwear (inners) and back into the clothes you had on, nothing else. Changing huts removed; life.swim_change_rows() added to the WC huts (RESTROOM -> wc_menu), Paradise, mall restrooms, café, pub, beach showers, home washroom.
- People: hangouts never on a street/road (city: close by on the pavement); sitting on the ground only out of town off roads (Sam sat in the road). Families (parent + kid) are solid, keep off roads, turn at walls; couples turn at walls; NPCs pressed against a wall turn away within 0.5 s.
- A STREET FOOD sign floated by Wildmap Life (the thrown-away stall's sign was kept): fixed.
- Try-on: anyone between the camera and you (keeper, mannequin) is hidden while you look (main._hide_between). Shoe pieces: the plain shoe under them is the piece's main colour (no bare foot through gaps; meta base shoes_col, importer writes it).
- Tattoo anywhere: Ink Studio "Anywhere on the body" and the character creator's "Tattoos": pointer up/down + turn me, design, ink, turn the tattoo, 4 sizes ($45-140; free in the creator), tried on live, laser removal. Stored as tattoos["xN"] = [design, ink, bone, x, y, z, yaw, rot, size]; humanoid.pick_skin (ray vs the body boxes), _mask_one (ink only on bare skin), hips and thighs can take ink now. The old "Arm tattoo" switch is gone from the creator. tests/ink_free_shot.gd.

## 2026-12-20 night: low-poly look + Mission Maker (code only, not built; next build 0.15.0 / 1500)
- Vikas: "make it look like real shapes like the uploaded low-poly picture, without changing code type or graphics", "graphics levels ultra to low, low can stay blocks, no duplicate code", "make it ready for 15, no crash".
- One code path: MeshBuilder.shape (static) 0 = blocks, 1 = low-poly, 2 = rounder. Primitives add_tri (flat-shaded, faces outward from an inside point), add_blob (icosahedron, Ultra subdivided once, optional jitter), add_cone (also frustum), add_cyl, add_roof (gable), add_extrude (car profiles), add_rbox (bevelled box). Each falls back to add_box at shape 0.
- Settings: Graphics Low / Medium / High / Ultra (QUALITY 4; budget arrays use q2 = min(quality, 2)); shape_for: Low 0, Medium/High 1, Ultra 2. main sets MB.shape from settings.cfg BEFORE the city is generated (early_shape). Changing it in game: terrain.rebuild_all() (chunks rebuilt); city and people change on the next start.
- Terrain props: low-poly pines (cones + snow caps), round trees (trunk + 3 faceted balls), acacia, bushes, palms (fronds), cacti, rocks (jittered blobs). Shape branches use no extra rng calls (hash of position instead), so prop placement is identical on every level.
- Village houses: gable roof (+ gable end triangles), planks on cabins/farmhouses, chimney, white window frames and sills, door frame, porch roof on two posts (visual only; collisions unchanged).
- City trees low-poly. Cars (sedan/sports/taxi/police/supercar/hypercar/muscle/rally/monster): car._shaped_body — extruded side profile with sloped bonnet/boot and a trapezoid cabin with dark glass; mesh cache key includes the shape. Bus/truck/van/open cars unchanged.
- People: body parts with min size >= 6 cm are bevelled boxes (same outline: clothes and tattoos fit as before); heads rounder.
- Sky: brighter blue / pale horizon, sun warmer, shadows lighter (opacity 0.78) and softer (blur 1.4), mild saturation 1.05 / contrast 1.04, 14 drifting low-poly clouds (not on Low, not in fog; grey in rain, dark at night). Terrain colours brighter with soft patches (rebake: CI does it).
- Triangles per frame (look_shots, desktop view): Medium about +5-15% over Low, Ultra about +15-40%. Phones keep their smaller view distance.
- Mission Maker (scripts/mission_maker.gd, Phone > Missions > Mission Maker): name, reward ($0-2000), up to 30 steps from blocks goto / talk / car+getin / drive / fight (1-10, weapon sets) / wanted+escape / collect / survive / scene (86 scenes that need no one-off person and aren't private) / hour / toast. Saved in user://my_missions.json (phone only, max 30). Registered as story missions "my_N" (kind custom, not offered by givers); reward paid the first time, later plays are replays. tests/maker_test.gd PASS.
- Tests added: look_shots (fixed views, --tag, --shape, prints triangles), car_shot, maker_test.

## 2026-12-20 afternoon: real low-poly models for 0.16 (branch next-0.16, not built)
- Vikas: the 0.15 shapes still look like the old blocks; he wants the quality of the reference picture. Budget is zero, forever: only free assets.
- Source: Kenney asset packs (kenney.nl), CC0 (public domain, free for commercial use, no credit needed), via the GitHub mirror shorepine/kenney (sparse clone of 3d/nature, car, city-suburban, city-commercial, mini-characters into /tmp/assets_src; kenney.nl itself is blocked here). Licence in assets/kenney/LICENSE.txt.
- assets/kenney/nature (44 models: trees, pines, palms, bushes, rocks, grass, flowers, cacti, stumps), suburban (21 houses + fences, planter, path), cars (15 incl. colormap texture). About 2.6 MB imported.
- scripts/model_lib.gd: loads them once on the main thread at start (Graphics Medium+; also when switching up), flattens to triangle lists with linear colours (material colour or colormap texel per vertex), recolours the minty leaves to island greens, skips car wheel nodes, finds each model's "paint" (most used strong colour). ResourceLoader.list_directory for the exported pack (checked: the exported .pck loads all 91 models).
- MeshBuilder.add_model(name, xform, tint, paint, white): copies into the chunk's mesh (one draw call as before); paint swaps the model's whole paint colour family (hue within 0.07, keeping light/dark), white swaps near-white walls.
- Terrain props use models (terrain._model picks one by position, scales to a height): round trees, pines (snowy tint), acacia (tree_plateau), bushes, palms, cacti, rocks; procedural shapes remain as fallback, boxes on Low. New _add_clutter in the nearest chunks (res 32): grass tufts, flowers, small bushes, stones, stumps, mushrooms (Medium 70 / Ultra 140 per chunk; no collisions; not on roads, water, plots, places).
- Village houses/farmhouses/cabins: _house_model (Kenney suburban house fitted to the plot, roof in the house's roof colour, walls in its colour); solid box and the front path unchanged (vis flag in _structure).
- Cars: car.MODELS maps sedan/sports/taxi/police/van/supercar/hypercar/muscle/rally to Kenney cars, fitted to the car's size, paint = the car's colour (taxi/police keep theirs); our own turning wheels. Bus/truck/monster/bikes/open cars as before.
- City park/street trees use the tree models too.
- Not done yet: people (needs a free rigged human matching our skeleton, with clothes/tattoos refitted) and city / shop buildings.
- tests/model_sheet.gd (PREFIX=a,b SCALE=n) renders model sheets.

## 2026-12-20 evening: real people and animals for 0.16 (branch next-0.16, not built)
- Vikas: "now we can go for all living beings"; then "humans are not good looking, they are not joined", "what are the boxes beside hips? and foot are flat", "humans are weird looking".
- Sources (all CC0, free forever): Quaternius Ultimate Animated Animals (mirror Tekh-ops/Ultimate-Animated-Animals-July-2021), Quaternius Farm Animals and Animated Men/Women (mirrors tilakpatell/tilakverse-assets and chibifire-stages/quaternius-stage, USDA), Vuena/free-low-poly-animals-cc0 (cat). Licences in assets/animals/.
- Animals (wildlife.gd MODELS, Medium+; Low keeps blocks): deer, cow, horse, dog (Shiba), snow fox (white fox), goat (white alpaca), camel (sand alpaca, stand-in), cat (Vuena), sheep, boar (dark pig). Animations play by speed (Idle / Walk / Gallop / Eating when grazing); sheep and boar have idle only and bob. Rabbit, lizard, fish, dolphin, birds stay blocks for now. Animal GLBs were trimmed by tools/trim_gltf.py (4 clips, half the keys): about 4.7 MB in assets/animals.
- People (humanoid.gd, Medium+; Low keeps boxes): one joined body per sex (Quaternius Animated Men "SK_MaleCasual" / Women "SK_FemaleCasual", ~1.9k / 2.8k triangles) retargeted to our 14-bone skeleton by tools/people_mesh.py (USDA reader tools/usda.py) into assets/body/body.json (positions in our rest pose, 4 bone weights, region per triangle: 0 paint, 1 eyes, 2 hair). The look's boxes still decide everything: centred body boxes ("wraps") stretch the body (width, toned, puffy) and paint it in bands (faces are cut at band edges so lines are straight; above a limb's bands the parent bone's colour is used; straight neckline), skirts/dresses/towel wraps become flared 8-sided tubes, flat front/back details move onto the body surface, hats/glasses/beards/earrings move onto the real head (_on_head), box hair and box face features are skipped (the model brings eyes and hair, coloured by the look). Her chest bands are matched 6 cm lower (BUST_SHIFT) so bikini tops / towels cover her real bust; checked in pictures (swim lineup front and back).
- Mesh cache key now includes MeshBuilder.shape. Test "bump stages are different sizes" now measures the belly.
- Still to do: hairstyle variety (Quaternius hairstyle meshes exist: BackgroundPosedHumans S_Male/FemaleHairstyle_1-4), Needleworks garments and tattoos to refit to the new body shape, city/shop buildings, phone triangle cost check.

## 2026-12-20 late afternoon: people scan fixes + studio name (branch next-0.16, not built)
- Vikas: "look at the faces, what are white lines, why skirts are so rigid? scan full body and fix all faults"; "swimsuits need to cover only the parts, why shoulders also covered like a tee?"; "swim top is full at shoulder"; "skirts too large and covering hands"; "in game somewhere I saw VI Games, but it must be VI6 Games, correct it".
- Studio name in game text is now "VI6 Games" (all 18 strings in scripts + nearby plugin.cfg). This replaces the older note "Studio name in text: VI Games". Logos still come from the real artwork.
- People (Medium+), humanoid.gd: torso painted as one band space by height (straight lines where garments meet); neck colour decided per piece (no slivers/spikes at the neck); female bust boxes skipped; thin front/back details (shirt fronts, ties, zips, hoodie strings, pockets, necklaces) are painted onto the body as rectangles with straight cuts (chest ones fitted below the real neckline); collars skipped; shoulder-cap boxes no longer paint (arms colour shoulders); sleeveless tops and swimwear: bare shoulders outside the straps above the armpits and a scoop neck for women; shoe tops and leg band edges cut straight; glasses = two lenses + bridge on the real head; skirts/dresses/towel wraps are skinned 14-sided tubes (rings follow the thighs when walking), sized to the real hips (hem clear of the hands), smooth cloth normals, and the body under the skirt top wears its colour; hands 0.78 size.
- Not yet: hairstyle variety, Needleworks garments/tattoos refit, city/shop buildings.
- (evening) Vikas: "we can add white into eyes" -> eyes are white with a dark iris disc (eye colour) on the front of each eye (centre = eye box centre); the man's model also uses its "Eyes" material lower down, now only head eyes count (tools/people_mesh.py). Facial hair on Medium+ is painted on the real face (stubble, moustache, goatee, short/full beard by height from the eyes) instead of floating boxes.

## 2026-12-20 night: "fix it all" (branch next-0.16, not built)
- Speed: new person looks are built on worker threads (Humanoid.warm_async / flush_warm, npc_manager prefers looks already built); body shapes cached by proportions (_shape_cache) and recoloured from a palette, fast path for faces with no colour edge. A unique look took ~60-86 ms on the main thread; now off the main thread.
- Tattoos sit on the real skin (_on_skin moves each tattoo quad onto the body surface; _last_skin.surf). No box chest/stomach lines on real bodies. Lips painted (LIP_LO/HI/W).
- Needleworks on Medium+: tools/fashion/fashion_body.py rebuilds every piece on the real body -> fashion/<id>.b2 (WMG2: 4 bone weights, skinned like the body, texture projected as before; dresses/long tops get a smooth A-line tube to the drawn hem). garment.gd loads .b2 on Medium+, .bin on Low. export_presets include_filter now has fashion/*.b2 and assets/body/*.json (body.json/hair.json were not in the export list before: fixed).
- Hairstyles: tools/hair_mesh.py fits Quaternius hair meshes (BackgroundPosedHumans S_Male/FemaleHairstyle_1-4) to each head -> assets/body/hair.json; humanoid.HAIR_MESH maps our 19 styles (buzz/mohawk = painted scalp). The body's own hair stays under a styled cut (the pieces leave the back open); their faces wind the other way. Creator hides Hair type / Hair texture on Medium+ (they only shape block hair).
- Checked in pictures: outfits front/back/side, dresses, try-on, character creator, home screen, hair front/back, tattoos. Suite 330/331 (known flaky auto-drive).

## 2026-12-21: everything into 0.15.0 (main), Medium trimmed (not built)
- Vikas: "as 15 not yet built, so push all to 15" -> next-0.16 merged into main (fast-forward). Next build = 0.15.0 / 1500 with all of it.
- Phone budget for Medium (MeshBuilder.detail = graphics level 0-3; MB.far on far ring builders): ground clutter 18 per near chunk (High 60, Ultra 120); detailed nature models only in the nearest ring on Medium (simple low-poly shapes further out); city trees simple on Medium; passers-by and animals cast no shadow on Medium.
- Same-route benchmark (tests/bench.gd, software rendering on the 2-core sandbox, relative only): 0.14.2 Medium 368 ms/frame, 94k tris, 141 draws, 87 MB; new Medium before trim 430 ms, 262k, 449 draws, 194 MB; after trim 371 ms, 174k tris, 336 draws, 188 MB. Low: 0.14.2 140 ms / 51k / 99; new 146 ms / 70k / 273. Draw calls are still about 2.4x the old ones; watch on the phone.

## 2026-12-21: real motorbikes (Medium+), in 0.15.0 (not built)
- Vikas: "well i see bikes are still in old shape". No free CC0 motorcycle model was found (Kenney kits have none, Quaternius has only bicycles), so car.gd `_bike_shape` builds one procedurally: rounded engine, frame and swingarm tubes, shaped tank, seat and tail (extruded profiles), chrome forks, handlebar with grips, mirrors (street), round headlight, exhaust, mudguards, tail light; dirt bike: high mudguards + number board, no mirrors; super bike: full fairing, windscreen, belly pan. Wheels have tyre, rim and hub (`_bike_wheel`, cached per radius/level). Low keeps `_bike_blocks` (the old box bike). Light glows moved to the new lamp spots on Medium+.
- Picture test: tests/bike_shot.gd (`-- --tscript=bike_shot`, env AT="x,y,z" for the camera). Suite 331/331.

## 2026-12-21: 0.15.0 (1500) built
- Vikas: "ok let's build then". Version bumped to 0.15.0 / 1500 (export_presets Android + iOS, menu.gd VERSION).
- Found during the pre-build terrain bake: the game crashed on quit (signal 11 in a mutex) when background look builds were still running. Fix: Humanoid.wait_all() waits for every pending worker task; npc_manager calls it in _exit_tree. Bake and suite now exit clean; suite 331/331.
- Sandbox APK: plain template (use_gradle_build switched off only for the local export, not committed), unsigned export then signed with the wildmap key (v2+v3 verified), 44 MB, manifest says 0.15.0 / 1500. Sent to Vikas. GitHub build is Vikas's to run (Actions -> Build Wildmap, version 0.15.0).

## 2026-12-21 evening: 0.15.0 phone report fixes (in code, not built)
- Report: low-memory kills; heartbeat PSS 0.66 GB for 30 min in the city, then 1.3 -> 2.2 -> 3.5 GB within about a minute of fast driving in the countryside (cars=0, npcs=0, fps fell to 6). Device SM-E346B, Mali-G68. Sandbox runs (headless and rendered, carry and car at 50 m/s along his route) stayed flat (static ~220-320 MB, RSS ~1 GB steady), so the growth is in the phone's graphics driver. Mali G68/G72/G77 on Android 12+ has a known driver allocator problem with repeated GPU resource churn. New in 0.15 and only outside town: skinned animal GLB models made and freed nonstop at speed. Fix: wildlife keeps up to 6 spare models per kind and reuses them (_spare/_keep_model), and spawns nothing while the player drives faster than 22 m/s. tests/leak_drive.gd added (CAR=sports carries a car along that road).
- Clothes (Vikas: "floating items on the cloth and exposed hands through the sleeves"): tools/fashion/fashion_body.py now cuts body faces along the (slightly grown) drawn outline (clip_face) instead of keeping whole zigzag faces, marks all cloth faces solid (u + 2; the shader fills colour from a blurred read past the edge), and writes fashion/<id>.cov.json = body faces fully under the drawing. Garment.base_look puts them in look._cull (Medium+, not swimwear) and the body leaves those faces out. The Needleworks patch is moved onto the cloth surface (Humanoid._on_cloth, plus the layer bias). Earrings hang from the real ear lobes (body_data ear_x/ear_z, _on_head).

## 2026-12-21 night: crash fix, bust placement, clothes worn properly (in code, not built)
- Crash report (0.15.0, twice ~40 s after start): SIGSEGV fault 0x10 on GLThread. Symbolised with Godot_native_debug_symbols.4.5.1.stable.template_release.android.zip (github godot-builds release asset; BuildID 51ca91226c11fafc): GDScript _physics_process -> untyped call -> untyped call -> Array.size() on corrupted memory. Cause: Humanoid._warm_task built ArrayMesh (RenderingServer/GL) on worker threads; terrain workers never did. Fix: _build_mesh(look, rest, defer=true) keeps the MeshBuilder in _last_mb; flush_warm makes the mesh on the main thread; flush_warm now checks _done under the lock. Rule: never create meshes/materials/textures on worker threads.
- Vikas: "cloths still doesn't fit as they are worn ... bust ... more near collar bone". Body: tools/people_mesh.py BUST_Y 1.29 moves her chest front down (1.353 -> 1.29, smooth, back untouched). Painting: F_TORSO_Y box->real table (box bust 1.41 -> 1.30, under-bust 1.345 -> 1.22, top 1.475 -> 1.38, 1.60 -> 1.54) replaces BUST_SHIFT for her torso wraps and prints; the Needleworks patch uses it too. Garment tool: same table (inverse) for her torso in to_box. Clothes slots: coverage on the torso tests the front/back picture with x clamped to 0.8 of the box half width (no ragged side edges), side faces use front/back pictures, faces cut along the coverage edge, hands and arms below 1.0 m never covered, bottoms/shoes never cover arms. Fashion PNG imports now generate mipmaps (solid faces' fallback colour).

## 2026-12-21 night: MakeHuman sample bodies (sample only, not in the game)
- Vikas showed a sculpted anatomy turnaround ("can we get like this?") and said "fine, show me sample charecters after develop". Source: MakeHuman (CC0 since 2020: base mesh, targets, skeleton), github.com/makehumancommunity/makehuman sparse checkout of makehuman/data (3dobjs, targets/macrodetails, rigs). tools/mh_body.py: young adult, ideal proportions, ethnic mix 1/3 each, man muscle +0.35 weight -0.2, woman weight -0.1; body group only, simplified with fast-simplification (pip) to 6000 tris; man 1.73 m, woman 1.60 m. tools/mh_sample_paint.py cuts underwear on (boxer briefs; bra + briefs) and tests/mh_sheet.gd renders a front/three-quarter/side/back sheet. Universal Base Characters: the free Standard tier is the Superhero pair only; Regular is in the paid Source tier (CC0).
- Not yet done (if Vikas approves): skeleton/weights from MakeHuman's default rig onto our 14 bones, eyes, hair fit, scale to our heights, redo body painting and Needleworks pieces on the new bodies, muscle detail picture for High/Ultra.

## 2026-12-21 late night: MakeHuman bodies in the game (not built)
- Vikas: sample "looks great ... this can be used in the game now", "be careful on all body size and pregnent women too also same for kids", wants a bolder cloth layer, will draw new Needleworks pieces on the new body (v2 templates sent: docs/fashion/v2, made by tests/mannequin.gd + tools/mannequin_sheet.py).
- tools/mh_body.py <makehuman/data> <tris> [out]: m (man: muscle +0.35, weight -0.2), f (woman, smul 0.86 so she is shorter above the hips), k (child: 50/50 male/female child targets). One uniform scale from the legs (hips 0.95, thigh 0.46, shin 0.44 forced), arms down 7 deg out with natural lengths, LBS with MakeHuman's default_weights mapped to our 14 bones, fast-simplification, eyeballs = helper-l/r-eye (region 1), no hair region. Each body stores "rest" (parent-relative bone offsets): man shoulders +-0.226 at 1.417, woman +-0.157 at 1.377, heads 1.626 / 1.576 / 1.632.
- Humanoid: body_key(look) m/f/k, rest_for(look) gives the skeleton (Low keeps BONES); body_data loads body_lo.json when MB.detail <= 1; kids: look.kid (set in landmarks.gd both spots and people.gd cast "kid"), never pregnant, no Needleworks pieces, no bust box. Box looks are mapped from the box people's bone heights (old_rest) through torso_y (her F_TORSO_Y, then hips..head scaled to this body); neck_y capped at head - 0.05. Bald MakeHuman heads: style "" -> F2 / M1, scalp painted hair colour under every cut. Pregnancy on Medium+: _bump deforms the torso front (no bump boxes). CLOTH_LIFT 0.006: clothing-coloured faces get a raised copy. DEF_BOX falls back to "m" for k.
- Garment tool: to_box_rest for bodies with rest (limbs/head bone-relative onto the box bones, head scaled to the 0.28 box head with tops level, torso through inverse torso_y), BODY=body_lo.json writes only <id>.cov_lo.json; Garment.cull_for picks cov_lo when the light bodies are loaded; hat BIAS 0.032 (caps over the hair).

## 2026-12-22 early: Needleworks v2 collection in the game (not built)
- Vikas sent 50 sheets drawn on the v2 (MakeHuman) templates; 49 kept in docs/fashion/designs_v2 (the pasties+thong sheet is left out: content lines). 13 new ids, 28 redraws of existing ids, plus accessories and head close-ups (accessories not done yet).
- tools/fashion/v2_normalize.py: each sheet is redrawn by an image tool at its own scale, so every view is fitted onto the v2 template's figure (soles, head top, hips; caps by shoulder width; f_wrap_top searched wider) and written to docs/fashion/designs/<id>.jpg (the old v1 sheets kept in docs/fashion/designs_v1).
- items.json "v2": true -> fashion_import.masks_v2 (cloth = not page, not the template's cool-grey body; light pieces filled; pale halos dropped; flags light_body, pale, skirt, slit) and fashion_body reads the drawing straight on the real body (no box mapping), torso sides clamped to the real body width, real top hems written to meta.json.
- Skirts/dresses: new tube from the hips (body's own cross-section, convex envelope) to the drawn hem (front width + side depth); legs inside a closed skirt are culled; slits stay open (f_halter_dress, f_sarong).
- Shader fixes in scripts/garment.gd: POSITION written on every path (pieces with no layer bias - the shoes - were invisible); drawing colours decoded sRGB -> linear (they looked washed out under sunlight); no specular; solid-face fallback colour from coarser mips.
- Under a drawn top the body lends only its colour (look._under_un): no hood/collar/pattern boxes.
- tests/wear_sheet.gd: plain-backdrop turnaround of looks (LOOKS="f:a,b|m:c", CAM, Q, FEET).
- Low (box bodies) still reads the v2 sheets through the old voxel hull: blocky by design, some tops only partly on the box torso.

## 2026-12-22 morning: palazzo legs, accessories (not built)
- Vikas: "this pant was a plazzo and you made it skinny fit" -> fashion_body leg tubes: v2 bottoms/outfits whose legs separate below a drawn crotch get one tube per leg from just below the crotch to the drawn hem (front-picture width per leg, side-picture depth, never tighter than the leg, starts at the leg's own cross-section); legs inside are culled; the drawing's crotch gap is bridged. Tube code must run before the .b2 is written.
- f_wrap_top sheet shows the template's underwear: "y_min": 0.93.
- Shoulder tops under sleeved v2 tops read any picture a little lower (drawn shoulder line sits lower); only when the top has sleeves (halter/strappy tops untouched).
- Hood/collar block behind the neck: already gone in code since look._under_un (his picture was from before).
- Accessories from the 8 remaining sheets. v2_normalize fits head close-ups by head top + width (each panel alone). fashion_import: close-up bare body = median of that body's close-up sheets; jewellery = differs from it and is busy (local contrast), per-picture main parts only, regions per slot; thin textures (no 1-voxel grow). New slots: face (glasses: frame plate in front of the face where the side picture puts it + temples along the head), ears (earrings) and back (backpack) as solids from front/back x side pictures (marching cubes, decimated), backpack front straps painted on the chest. Game: slots face/ears/back in shop (SLOT_NAMES/SLOT_CLEARS), BIAS, base_look turns off the plain glasses/earrings/backpack. All 49 kept sheets are now in the game.
- Vikas: "what about all inners?" -> the default swimwear/inners (top 9 bikini, 30 high-waist, 18 one-piece; bottom 5 swim bottoms) on MakeHuman bodies are painted from body-shape fields (Humanoid._swim_fields/_swim_f: bust points, body centre, crotch height; faces subdivided twice and split along the field's zero line, _split_fn/_subdiv) instead of box bands; box prints/decals on the torso are dropped for those looks. Kids keep box swimwear. Needleworks swimwear (string bikini, swim briefs) unchanged.
- Vikas: "what about un inners? i shared some" -> Avatar.UN_SWIM now also has f_satin_set (full set) and f_rib_bralette (counts only with swim bottoms 5/8: never topless or bottomless); un_swim_test checks it. The string bikini on Medium+ real bodies is painted on the body (Humanoid._string_f: triangle cups + 5.5 mm trims, halter to the neck, back string, front/back panels with side strings; colours teal/coral through Garment.tint) instead of its cloth mesh, which was ragged. The pasties+thong sheet stays out (content lines). Swim bottoms only extend above the waistband when the top is bare (look bare_top), so shirts over trunks keep a straight hem.

## 2026-12-22: Charcoal Stick-On Set (f_stick_set)
- Vikas: of the left-out dark grey sheet (pasties + thong), "the lower can be same" and the top should become an inner top suited to backless / deep-neck tops. Built f_stick_set from that sheet with the pasties replaced by stick-on cups: two full rounded cups, a small clasp joining them at their lower ends (his choice, 12:47), no straps, no back band; briefs with a thong back as drawn. Pasties themselves stay out (content lines).
- Medium+: painted on the real body (Humanoid._stick_f, kind "stick"); Low: the plain two-piece (top 9 + bottom 5) in charcoal. UN_ITEMS index 49 (appended), in UN_SWIM and is_swim_outfit; tattoo coverage []; Garment.cull_for keeps the body whole under it. Sheet: docs/fashion/designs_v2/f_stick_set.jpg.
- 2026-12-22 13:26 check ("all added? verified?"): 50 sheets = 50 items = 50 shop entries, every piece has its mesh/texture/hull/cover files and a tattoo-cover entry. The f_stick_set design sheet redrawn so its band joins the cups at the lower edge (it was drawn detached). Suite 331/331, un_swim_test PASS.

## 2026-12-22 afternoon: deep check of people and scenes (Vikas: "check deep, each and everything perfect")
- New tools: tests/float_dump.gd (builds people in every look option: 38 tops, 12 bottoms, 5 hats, 18 hairstyles, facial hair, glasses, shoes, accessories, every Needleworks piece; men, women, kids, pregnant, wide; ONLY env filters) + tools/float_audit.py (splits each person into pieces, flags any piece > 1 cm from everything else). tests/all_scene_shots.gd records two frames of every library scene (--only=a,b) to /tmp/allscenes.
- Fixed on the real (MakeHuman) bodies: hats (sized for the box head, floated above the real one) now scaled to the head, pulled over the crown, peak touching the crown, helmet round the head, smaller visor; hoodie hood at the nape (was a block behind the head); box backpack against the back; track-pant / board-short side stripes follow the leg in short pieces; box earrings hang from the lobe; saree drape at the real shoulder (was a block beside the head) and the saree colour over the hips (no trouser band under the bare midriff). Needleworks earrings/jewellery: loose specks dropped at build (fashion_body.py, ears/neck/wrist only; glasses untouched).
- Scene fixes: cameras for cell, mainland_visit, love (single shot; the couple no longer roll off the bed), new_dog, moving_in, palace, ph_arcade, recovery, birthday, ceremony; road_trip sits in the car seats (was floating); trek_solo: Tara sits on a rock (new "rock" prop).
- Audit result after fixes: 0 floating pieces on the box details; remaining flags are Needleworks jewellery hanging ~1 cm off the skin (pendant, chain, bangles: as worn).
- 2026-12-23: "cuddle" (love scene, from the home bed "Cuddle up"): checked again: both lie side by side with heads on the pillow (the earlier version rolled them off the bed). Moved them closer together and added a close side shot at the pillow so it reads clearly.
- 2026-12-23: cuddle ("love") scene: they now turn half onto their sides facing each other (roll 40, new hold "cuddle_a"/"cuddle_b" in humanoid.gd: arms in along the body, head turned to the other), heads together on the pillow; bedroom-set duvet thicker (0.22) so no arm shows through; wide shot raised so both heads show.
- 2026-12-23: Vikas: "setup that too in ci cd pipeline so let's release in all places" -> desktop (Windows/Linux/macOS) export presets + CI `desktop` job + release wiring (tag push and the default Run-workflow choice build Android + desktop); keyboard keys completed (Tab phone, M menu, H horn, R radio, B brake, Space brakes while driving, F11 full screen); desktop first-run quality High. No build/export done (not asked); first desktop export happens on the next CI run.

## 2026-12-23 evening: "do not leave anything, i want the perfection" (not built)
- Every library scene (149) recorded in motion (tests/all_scene_shots.gd MOTION=1: 10 frames per scene, /tmp/allscenes/<scene>_NN.jpg) and reviewed; about 45 scenes fixed:
  - cameras pulled out of crowds / away from people's backs or arms: arrival, gym_run, baby_birth, baby_shop, beach_party, birthday, ceremony, crown, endings (disgraced, fortune, guardian, legend), first_night, gift, ghost_story, godparent, hospital, mainland_visit, moving_in, podium, proposal, rb_bump, recovery, road_trip, stargazing, starview, yoga_class; crowd member moved aside in cobra_rising / wolf_pack.
  - walking paths: baby_shop (Meena stopped walking into the table), keys and moving_in (walk round the table), rohan_walks (leaves away from the camera, not into it).
  - arrival: Sam no longer lifted 0.5 m into the camera on the hug.
  - shot_down: Rohan stops cheering when Alex is hit; Priya kneels beside Alex (not on him).
  - cove_raid: the boss now leaves in a speedboat (new "speedboat" prop + "prop_drive" beat), not walking on the sea.
  - observatory set: stars, a dark summit and the red light on the peak ("That's no star").
- Seated people no longer jump into the air on "cheer"/dance: overlay body offsets add to the pose offset (humanoid.gd) instead of replacing the sitting height (seen in park_lunch, ph_ballpit, wk_games).
- Floating furniture in scene sets now stands: new cutscene helpers _legs (4 legs under a slab) and _stool (seat with a base): flat coffee table, pub tables (pedestal), cook/cabin/office tables and stools, dinner_date chairs, lighthouse bench, cell bench, games table, bus-stop bench; gym treadmill decks, console posts, weight bench and bar rack.
- Auto drive (player autopilot): when the route is behind and the car is slow it does a three-point turn (reverse with the wheels the other way) instead of a wide circle; when stuck it backs up longer on each try and swings the other way. tests/autodrive_probe.gd (FINE=1 prints every frame between 5.5 and 8 s). The suite's auto-drive check message now says auto/driving/move.
- Swim objective reached in a vehicle: toast "Hop out and swim the last bit!" (once). mission_play steps out of the vehicle before a swim step (harness).
- Full story playthrough ch2 to the end (mission_play, PLAYSHOTS frames): 212 missions played; only stops: c1_4 needs $1,200 (the harness does no jobs: by design) and the boat swim (harness drove in; fixed in the harness).
- Knit vest label checked on the turnaround: clean.

## 2026-12-23 late afternoon: Vikas's review of the scene pictures + boarding a boat (not built)
- Vikas: "sitting in the air, cap is same as box on the head, why the delivery blanket on her is too rigid?, etc" and "if i'm in the water (swimming) and i want to climb inside the boat, how?"
- Boats: swimming within 3.5 m of a free jet ski or speedboat shows a CLIMB IN button (player.nearest_boat / _climb_into_boat; _try_enter_vehicle_at). Getting out in open water drops you back into a swim. tests/boat_climb_test.gd (BOAT: PASS).
- Hats on Medium+ are real shapes made from the head they sit on (humanoid._hat_shell: head + haircut radius measured in 32 x 16 directions from the middle of the head, cached per sex/haircut; _real_hat): cap (snug crown, seam button, curved peak), beanie (dome + folded cuff), sun hat (low crown, wide drooping brim, band), cowboy (tall crown, oval brim curled at the sides, band), helmet (thick shell to ears and nape, open face; the old goggle slab is gone). Low keeps the box hats.
- Scenes indoors take hats off (cutscene HATS_OFF_SETS: homes, hospital, office, plane, spa...).
- Birth scene: the stiff board "sheet" is a soft cloth (cutscene._soft_sheet: smooth-shaded draped surface over her raised knees, hanging at the foot end and over the mattress sides, gentle folds, both sides drawn).
- Sitting in the air fixed: every "sit" needs a seat 0.45 m above the actor's position. Wedding/best man chairs are real chairs (_chair: seat, legs, back) and the middle guest moved onto one; cell: sits on the bench; ferris: the couple ride an open car at the TOP of the wheel (floor, bench with back, sides, safety bar, roof on posts) instead of sitting on top of a box at the hub; newsroom presenter, spa_shoulders and the pub (rohan_walks) get a stool (new "stool" prop).
- Box shapes replaced: campfire (logs, stone ring, flame tongues), ball-pit balls round, campfire tent a ridge tent, the trail rock and summit stones rounded, the drive scenes' car an open-top car (doors, bonnet, boot, wheels, steering wheel, sloped windscreen).
- Hair-coloured scalp: back hairline is a clean line (no jagged faces down the nape).
- Men's Needleworks tops: a plain back neckline (items.json "back_neck": 0.22; fashion_body drops back-facing cloth above chest+0.22 within the neck's width), no cloth spikes up the back of the neck. Rebuilt: m_henley, m_knit_vest, m_hoodie, m_polo, m_camp_shirt, m_tuxedo, m_denim_jacket, m_lounge_set, m_tee (b2, cov, cov_lo).
- Suite 331/331 (one run 330/331 with the known "parks at the marker" hand-over flake), boat_climb PASS, un_swim PASS.

## 2026-12-23 evening: "all the sit, legs went inside the ground" (not built)
- Measured on the skinned real bodies (new tests/sit_probe.gd: every vertex moved by its bones; SHAPE=0 for Low): the old ground-sitting pose had the shins ~35 cm under the ground (thighs pointing down, shins further down). New sit_ground: seat on the ground, left knee raised with that foot flat, right leg out along the ground, hands on knee and lap. Kneel: the back leg's shin and toes now rest on the ground (it went 14 cm under). Bench sitting: 3 cm lower so the seat of the trousers is on a 0.45 m seat and the feet rest on the floor (they hovered 5 cm). Low gets its own small offsets. sit_probe: PASS for man, woman, boy, girl on Medium+ and Low.
- Seats made 0.45 m high to match: cutscene _stool/_chair, stool prop, cell bench, newsroom and home sofas, ferris bench, car seats; the open car's cabin floor is low so feet rest on it.
- Riverbank set: the big red bridge deck stands on piers and hangs from main cables with hangers (it was a slab in the air).

## 2026-12-23 evening: the island's own money, Vix (not built)
- Vikas: "can we have a currency new? not dollars, something from VI" -> options shown; he chose the name Vix with the coin "a V of six pips" (option C), "not inspired from any real currency", "aligned center". LOCKED: money is Vix, written "250 vix" (labels in capitals "5 VIX"); no $ anywhere in the game.
- The coin: gold, six dark pips in a V, centred (scripts/vix.gd draw_coin; docs/brand/vix_coin.svg). Drawn, not a font glyph (the game font has no safe symbol on every phone). Shown before the money on screen (HUD) and in the phone's status bar, amounts with thousands commas (Vix.amount).
- Every price, reward and line converted ($%d -> %d vix, $40 -> 40 vix); docs/story.md too. Phone Jobs app icon "J".
- Vikas: in the first scene Sam says the island has its own money -> arrival scene: Sam: "One thing first: your mainland money is no good here. The island runs on vix, so you'll need to start earning."
- tests/vix_shot.gd saves /tmp/vix_hud.png and /tmp/vix_phone.png. Suite 331/331, money_test PASS.

## 2026-12-23 night: every known issue fixed, not just listed (not built)
- Vikas: "then fix, you say that you know but still ignore, why?" (after Claude listed the unchecked items). LOCKED working rule: a known issue gets fixed in the same pass, not reported as "known".
- Light line across the upper back of men's tops (tee, polo, henley, hoodie, camp shirt, denim jacket, lounge set): not a hole in the cloth. The back_neck rule lowers the back neckline, the cloth sits ~1 cm off the skin, and the body faces just under that edge were left out as "covered", so looking down past the edge saw the background. tools/fashion/fashion_body.py now keeps (does not cover) every body face touching a face the back_neck rule left bare. Also new: fill_small_holes() fan-fills real small holes in the cloth (boundary rings under 0.25 m round that stay inside one picture's uv area; rings straddling two pictures are skipped because a fill there smears colours). All 50 items rebuilt for body.json and BODY=body_lo.json; 24 items diffed before/after on wear_sheet renders: only the streaks and a few shoe/skin pinholes changed.
- Story: full playthrough (mission_play) after today's changes: 212 played, 0 stuck (skips are the harness's race/chase/escape/follow/note kinds). Frames reviewed. The "synth is null" log line is Godot's Linux text-to-speech with no speech service (voice.gd gives up after 2 tries); harmless.
- Open-world sitting re-checked after the bench pose change: tests/sit_world_shot.gd (you on a street bench, café diners) and act_shot (home sofa, dining chairs, bed edge, bath): feet on the ground, hips on the seats. Suite 331/331 after all of it. Fixed: the home sofa was 1.0 m deep so seated people's lower legs were inside it -> seat 0.7 m deep (x -3.85); the nap/sleep blanket hovered over the mattress -> it comes down to the mattress (0.66-0.905).
- Kids' hats: rendered on the child body (wear_sheet LOOKS "k:" boy / "kf:" girl, HAT=cols shows hats 1-4 across, HAT0=1 for 2-5): all fit the head.
- Low graphics hats: stepped boxes instead of one box each (cap: band + top + button + peak; beanie: cuff + body + rounded top; sun hat: brim, band, crown, top; cowboy: brim with raised sides, band, crown, dented top; helmet: rounded top), every crown as wide as the hair so no hair pokes through.
- Flaky suite test "auto drive brakes and parks at the marker" (about 1 run in 3, drv false): the test got in with _try_enter_vehicle() (nearest car), which could pick another car or none; it now gets into its own car (_try_enter_vehicle_at(_car)).
- Also: suite test "pedestrians walk the city" failed once with 7 of 8 people out at exactly 3 s; it now waits up to 8 s for them. Suite after both test fixes: 331/331 (and 330/331 once on the pedestrians count before its fix).

## 2026-12-23 night: "so now perfect?" -> the hem left over from the kids' hat check (not built)
- Found while checking kids' hats and not fixed then: everyday tops on the real bodies (most of all kids') had trouser-coloured spikes up into the hem at the sides. Cause: faces the thigh bones own above the hip joint were painted by their centre with no cut along the torso bands. humanoid.gd: such faces (cy above the thigh joint) are painted and cut as torso. Also smooths the swimwear briefs' waistband at the hips. Before/after renders: grown-ups unchanged (22 px), girl unchanged, swimwear waistband cleaner. Suite 331/331.

## 2026-12-23 night: "fix all first ... then come to me for asking build" - every check script run (not built)
- Ran every PASS/FAIL script in tests/ (not only --test). Run them headless: rendered at 960x540 the sandbox does 1-2 fps; only indoor_view_test needs pictures (480x270 rendered is enough).
- Real faults found and fixed:
  - Mission spots on roads were 0.17 m under the solid road surface (height came from the ground under the road): items/people started inside the slab. terrain.gd ground_height() now returns the road surface top (new road_top(): same rules as the slabs in _add_roads: not on bridges, crowded pieces, junction ends (12 m), town). mission_check: 1196 spots, 0 bad (it now also says how far under the road a spot is).
  - Ink Studio on Medium+ said every spot was "under your clothes": bare_zones() looked up the skin cache without the graphics level in the key (warm() stores look + MB.shape). Fixed; ink_mask_test PASS.
  - Auto drive drove on the road's centre line (traffic keeps 2.6 m right: head-on risk) and only swerved at full speed at something in the way (a parked car killed the driver in a suite run). Now: right-hand lane (2.6 m, a quarter of the width on narrow tracks), looks 8 + 1.6*speed m ahead, brakes for anything standing up in the way (hit normal y < 0.6; ground/road slopes ignored) at about 6 m/s2, pull-over at the end 1.0. autodrive_probe: further in 14 s than before (301 m left vs 465).
  - Scenes: best_man guest moved to the chair at x -0.6 (was hiding the speaker); yoga_class last shot reframed so the teacher is in it (camera 3.0,2.1,3.6 -> -0.4,0.9,-1.0).
- Test-only fixes: legs_test accepts real model animals (walk/gallop clip plays); scene_audit counts cuddle_a/b as close on purpose and lists "love" as meant; call_test waits by real time (up to 20 s) not frames; taxi test gets into its own car and keeps it parked while the passenger gets in.
- All scripts PASS: arrows, audio_pad, boat_climb, bounce, call, chat_scroll, cheat_complete, choice_scenes, couples, floors, indoor, indoor_view, ink_mask, ink, keepers, legs, maker, money, nearby, opening, playhouse_check, reach_audit, river_mission, road_drive, route_check (bad 0), scene_audit (0 issues), shore_exit, studio_lock, swim_choice, toilet, tryon, un_swim, waiting, mission_check (0 bad). Suite 331/331.
- mission_play now gives itself the money a buying mission needs (as a player would earn with jobs): whole story 212 played, 0 stuck (skips are the kinds the harness cannot steer: race, chase, escape, follow, note; the suite covers those).

## 2026-12-23 23:xx: 0.16.0 set up for Vikas's GitHub run + new splash and a real loading bar
- Vikas: "ok, i will do in github, you make the setup, this time test in lap too before that need to update the splash screen which shows old graphics and non working loading". He runs Actions -> Build Wildmap (platforms android_desktop) himself.
- Version 0.16.0 / 1600 (tools/ci/set_version.py). Release notes docs/releases/v0.16.0.md (the workflow uses them); next.md reset.
- Splash: tests/splash_scene.gd re-rendered with today's look (`--splash-scene --quality=2`, 1920x1080, player moved out from behind the lamp), composed by tools/branding/make2.py --splash-only (no painted loading bar any more) -> branding/splash.png 1600x900. New "--quality=N" command-line override (settings.gd _quality_arg) for picture tools.
- Loading: scripts/loading_screen.gd shows the same picture (whole, centred on the splash colour, like Godot 4.5's boot splash) with a live bar and status ("Building the city", "Shaping the island", "Parking the cars", "Opening the shops", "Moving people in", "Writing the stories", "Planting the trees", "Waking everyone up"). main._ready awaits _load_step() between the big steps (main disabled meanwhile, menu and UI layer held, restored at the end). Only for players: headless runs and any "--" argument (tests, tools) build in one go, so tests are unchanged. Measured here: terrain.setup ~1.5 s and life.setup ~2.3 s are the big steps.
- Laptop test (sandbox, exported like CI: bake_world then --export-release Linux / Windows Desktop / macOS: all three export, the Linux build was run and played with mouse and keys): splash -> live bar -> menu -> new game -> character -> intro -> walking with WASD. Fixed for computers on the way: the mouse wheel didn't scroll dialog lists (dialog_ui.gd), wording "phone" -> "computer" (menu players/invite, Mission Maker), "Click a row", "scroll or drag for more", "click to skip" (cutscene, movie), tutorial gives the keyboard and mouse controls (tutorial.gd STEPS_PC).
- Suite 331/331.

## 2026-12-24 00:xx: "why face is so horrifing" (creator screenshot) - faces rebuilt (not built yet)
- Causes found on the real (MakeHuman) heads:
  1. The head's skin-coloured box wrap was treated as cloth (paint id >= 6), so the face got the raised cloth copy: a skin "mask" floating a few mm in front of the face (torn slivers, hid everything drawn on the face). Fix: _body maps any wrap whose colour equals the skin to id 0 (skin); the skey includes that flag. Also stops bare arms/shoulders getting a lifted copy.
  2. Lips were placed ey - 0.093 (on the chin). Measured on each body: mouth line is 0.076 (m), 0.069 (f), 0.083 (k) below the eyes (humanoid MOUTH_BELOW). Lips now an oval round that line (LIP_HI 0.009, LIP_LO 0.010, half-width 0.025); natural lip colour is the skin a little rosier/darker (no fixed maroon).
  3. Flat shading on the dense face gave dark spikes: head skin faces now use smooth vertex normals (welded by position; split pieces interpolate by barycentric _bary).
  4. The decimated body's eyelids close over the eyeballs: eyes are now drawn on the face surface (white almond, iris in eye colour clipped by the lids, a shine, lash line in hair colour) as flat layers just in front of the skin's front-most point (found by ray against the eye-area skin triangles, both windings). Mesh eyeball faces (region 1) are skin. Eyebrows in hair colour (fuller for men, finer and arched for women), two-sided.
  - GDScript gotcha (again): a lambda gets its own copy of a PackedArray: collect in a plain Array (eye_tris) and append after.
- Build time per new person about the same. Suite 331/331.
- Release notes: v0.16.0.md has the face line; v0.16.1.md is the same notes under 0.16.1 in case Vikas already ran 0.16.0 (then run the workflow with version name 0.16.1).

## 2026-12-25: after Vikas played 0.16.0 for a minute (robotic voice, own voice missing, lines cut, can't see try-on / tattoo, "acid" faces) - all fixed, 0.16.1 set up
- **Faces (the real cause):** tools/mh_body.py mapped MakeHuman "levator05/06" (face muscles: cheeks, upper lip) to the chest (it thought "levator" was the shoulder's): every head turn stretched the face sideways (spike nose, cheek creases, "melted"). They map to the head now. Also: the head is simplified on its own with a bigger share (pyfqmr, preserve_border so the neck seam welds): body.json 6800 tris (head 2600), body_lo.json 3500 (head 1400); about +13% per person. `python3 tools/mh_body.py /tmp/mh/makehuman/data 6800 assets/body/body.json 2600` and `... 3500 assets/body/body_lo.json 1400`. MakeHuman data is checked out at /tmp/mh/makehuman (sparse, data/3dobjs, targets/macrodetails, rigs). All 50 Needleworks pieces rebuilt for both bodies (cov indices change with the body).
- Eyes: the real eyeballs (region 1) are white again with an iris + shine on their front; the drawn almond eyes were removed (they floated out of the face from the side). Lips: cut exactly along their oval (_split_fn) so the edge is smooth; faces near the mouth always take the cutting path (near_lips). Natural lip colour: avatar no longer forces LIPS[0]/[1] (lips key left out), so the skin-based colour shows.
- **Fitting stage** (main.preview_avatar): creator, Needleworks try-on and Ink Studio put you on a plain lit stage 600 m above your real spot (STAGE_UP; dome backdrop, floor disc, key/fill/rim lights) and frame you beside the left menu (_frame_preview: fov 34, the menu's 510 px at dialog scale). preview_focus({"bone","off","h"}) for close-ups; preview_turn(dx) from dragging right of the menu (dialog_ui _turn_i). main.world_pos(): people and traffic go by your real spot while on the stage.
- **Ink Studio:** each spot gets a close-up (avatar INK_VIEW: bone, height offset, view size, side/back/front turn) and studio wear that shows it (_ink_wear: tank top for arms/collar, top 9 for back/nape, shorts for calves/ankles; garments off), restored on leaving.
- **Voices:** cutscene lines no longer cut off: the scene holds while voice.speaking() (max 6 s per line) and _len grows so each line's slice fits its estimated speaking time (Voice.estimate: words/2.6 + 0.6 s, slice capped 5.5 s). Your own lines (cast 0) are voiced ("player"). voice.say speaks sentence by sentence with small pitch/rate changes (? ! ...), gentler per-person pitch (0.93 / 1.12), and the device voice is chosen by score (en-IN, on-device, "high/enhanced/neural"; no network/espeak).
- **Memory:** body mesh cache limited to 90 (was 400, skin data unlimited): with the bigger bodies the suite ran out of memory; a long session could too on phones (humanoid _cache_room, SHAPE_CACHE_MAX 48).
- Tests: new tests/creator_shot.gd (creator body + face, try-on, Ink Studio arm and back pictures, rendered, `--quality=1`); couples_test starts in the park (a saved game had put the player elsewhere). Suite 331/331; tryon, ink, ink_mask, couples, choice_scenes, boat_climb, opening, scene_audit, legs, un_swim PASS; sit_probe PASS (both shapes).
- Version 0.16.1 (1601), notes docs/releases/v0.16.1.md. Not built: Vikas runs the workflow.
- Open (for Vikas to decide, a new change): recorded neural voices (Piper, free/offline) for the ~500 story scene lines (~18 min, ~3 MB per voice set); huggingface is blocked here, older voice packs are on GitHub.


## 2026-12-25 (later): acted voices for every scene and mission line (Vikas: "check the other chat which is worked on audio part and made the best voice acting")
- Same way as Barefoot King's Voice test 2: **Qwen3-TTS-12Hz-1.7B-VoiceDesign** (Apache 2.0, from huggingface, which works here now) with a written voice per character (tools/voice/cast.json) plus a film-style acting direction per line (tools/voice/acting.tsv); laughs/gasps/sighs are **real CC0 people** (FSD50K, tools/voice/real_sounds.tsv), never read out by the tool; light shared room; -17 LUFS; Ogg Vorbis q1 mono 22 kHz.
- **579 recordings, 8.3 MB** (assets/voice/<md5("voice|line")[:12]>.ogg): all scenes_data lines + mission talk steps (story_data) + the partner story. Voices that depend on who is in the scene come in two: player_m/_f, partner_m/_f (anyone you date), fr1..fr3_m/_f (weekend friends), man/woman (extras), kid, doc, nurse; named people have their own. The key is the line as written with the player's gender words filled ({Bro}) and {name} kept; spoken text leaves names out (subtitle still shows them).
- Checked: every take heard by Whisper base.en (sherpa-onnx) for missing/extra words, resemblyzer voice print against the character's usual voice, length sanity; 51 lines re-taken (3 takes, best kept). Leftover flags are recogniser quirks only ("200", "Forceps" -> "four steps", "Encore"). "GOOOAL!" is spoken "Goal! What a goal!".
- Game: voice.gd play_line/voice_id/clip_path/clip_length/clip_playing (own AudioStreamPlayer, works while paused, scene music ducks 9 dB); cutscene.gd picks the clip per line (_vo_lines, _voice_key), slice = clip + 0.45 s (max 11 s), phone TTS only when there is no clip; people.gd gives cast members "vo" (player, partner, fr1-3, crowd, kid, doc, nurse) and keeps the line template as the 3rd item; story.gd talk steps play the clip (dateable people -> partner voice) and dialog_ui skips TTS while a clip plays; life.gd keys line has a voice key. Narration stays captions; island chatter stays phone TTS.
- Tools: tools/voice/ (lines.py, make_voices.py jobs/record/check/build, voice_post.py, README.md with setup). Test: tests/voice_clips_test.gd (1284 line voicings, 0 missing; arrival scene plays Sam's clip and waits). Note: recorder + checker together run out of the 7 GB memory; run them one after the other.
- **Freeze + memory blow-up fixed (found while testing, existed before today):** humanoid._split_y/_split_fn kept empty halves after each cut and later cuts split them again, so pieces doubled per cut; a look with many colour areas (seen: a kid at a landmark, a body in the c5_2 / c2_5 test runs, ~1 run in 3) never finished building: main thread stuck, memory to 6 GB, killed. Now only real polygons (>= 3 corners) are kept (_parts). Found by attaching Godot's remote debugger to the stuck game and asking for a break + stack dump (small server in /tmp/dbgsrv: TCPServer on 6007, PacketPeerStream, send ["break", 1, []], then ["get_stack_dump", 1, []]; run the game with --remote-debug tcp://127.0.0.1:6007). Likely behind some of Vikas's "closed for low memory" phone reports. After: c5_2 and c2_5 8/8 clean (peak ~640 MB), full story 212 played / 0 stuck, peak 835 MB, clean close.
- Version 0.16.2 (1602), notes docs/releases/v0.16.2.md. Not built: Vikas runs the workflow.
