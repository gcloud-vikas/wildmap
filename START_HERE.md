# START HERE — Wildmap handover

> **ALWAYS:** read this file first in every session. **ALWAYS** keep the docs updated: after every piece of work,
> update START_HERE section 2, memory.md, docs/handover/requests_log.md, open_items.md and the code map, then push.
> The full checklist is in `CLAUDE.md`. A task is not done until the docs are pushed.

This file is for **any new Claude session** (or anyone) picking up Wildmap. Everything needed to carry
on from exactly where the last session stopped is in this repo. The chat is not needed.

Owner: **Vikas** (studio **VI6 Games**, timezone Asia/Calcutta, works 8am–8pm).
Repo: this repository (public). Its owner may change (e.g. a VI6 Games organisation), so nothing in the
repo hard-codes the owner. Find the current address with `git remote get-url origin`.

---

## 1. Read these, in this order

1. **This file**: state, rules, next steps.
2. `docs/handover/working_rules.md`: how Vikas wants the work done, plus the content lines that are never crossed.
3. `docs/handover/open_items.md`: what is unfinished, what is blocked, and what to do next.
4. `memory.md`: every locked decision and the full change log, by version.
5. `docs/handover/requests_log.md`: everything Vikas asked for, in order, with what was decided.
6. `HOW_TO_BUILD.md`: very simple, click-by-click build guide for Vikas (GitHub Actions or his own computer).
7. `docs/handover/setup_build_test.md`: how to set up the tools, test, take screenshots, build, sign and release.
8. `docs/handover/code_map.md`: what every script does and its functions. Regenerate it with `python3 tools/code_map.py`.
9. `docs/story.md`: the story bible. `docs/scenes.md`: the scene plan and scene content rules.
10. `docs/handover/claude_memory_snapshot.md`: what Claude's own memory holds about Wildmap.

## 2. Where things stand (update this block at the end of every session)

- **Last updated:** 2026-12-25 (later): **0.16.2 (1602) set up for Vikas's GitHub run: acted voices** (579 recordings in assets/voice for every scene line and mission talk line, made with tools/voice; real laughs/gasps; phone voice only where nothing is recorded). Also fixed a random freeze + memory blow-up when building some bodies (humanoid cuts kept empty pieces). Suite 331/331, voice_clips_test PASS (1284 voicings, 0 missing), whole story 212 played / 0 stuck. Not built.
- Earlier 2026-12-25: 0.16.1 (1601) set up for Vikas's GitHub run: melting faces fixed at the cause (face muscles were on the chest bone) + more detailed heads, fitting stage for try-on / tattoos / creator, tattoo close-ups with studio wear, voices finish their lines and you speak yours, body cache limited. Suite 331/331. Not built.
- Earlier 2026-12-24 00:30: faces rebuilt after Vikas's creator screenshot (no skin mask, lips on the mouth, real eyes and eyebrows, smooth face). Pushed. If 0.16.0 was already built, the next run is 0.16.1 (notes ready). Suite 331/331.
- Earlier 2026-12-23 23:45: **0.16.0 (1600) set up for Vikas's GitHub run** (Actions -> Build Wildmap, platforms android_desktop; release notes docs/releases/v0.16.0.md). New splash picture (today's look) and a real loading bar; computer builds exported and played here (Linux), wheel scrolling + computer wording + keyboard tutorial. Suite 331/331. Waiting for his phone and laptop test.
- Earlier 2026-12-23 late night: every check script run and passing (mission spots on the road surface, Ink Studio bare-skin fix, auto drive keeps right and brakes, 2 scene framings, test fixes). Suite 331/331, whole story 212 played / 0 stuck, mission_check 0 bad, scene_audit 0 issues. Not built; last APK 0.15.0.
- Earlier 2026-12-23 night (later): kids' and everyday tops have a straight hem at the sides (no spikes), swimwear waistband smoother. Suite 331/331. Not built; last APK 0.15.0.
- Earlier 2026-12-23 night: every known issue fixed (light line on the back of men's tops, home sofa and nap blanket, Low hats in steps, kids' hats checked, flaky auto-drive test, full story playthrough 212/0 stuck). Suite 331/331. Not built; last APK 0.15.0.
- Earlier 2026-12-23 evening: the island's money is Vix (coin: six pips in a V, on screen and phone; every price in vix; Sam explains it on arrival). Suite 331/331. Not built; last APK 0.15.0.
- Earlier 2026-12-23 evening: sitting/kneeling poses fixed on the real bodies (legs no longer in the ground; tests/sit_probe.gd PASS), seats 0.45 m, riverbank bridge on piers and cables. Suite 331/331. Not built; last APK 0.15.0.
- Earlier 2026-12-23 late afternoon: Vikas's review fixes: CLIMB IN to boats from the water, real hats (from the head shape), soft delivery sheet, everyone seated on a real seat, campfire/tent/balls/rocks/car shaped, hats off indoors, clean back necklines on men's tops. Suite 331/331, boat_climb + un_swim PASS. Not built; last APK 0.15.0.
- Earlier 2026-12-23 evening: "perfection" pass. All 149 scenes recorded in motion and reviewed (10 frames each); ~45 scenes fixed (cameras inside crowds/walls, people walking through tables, seated people jumping on "cheer", floating table tops/benches/treadmills now on legs, speedboat for cove_raid, stars and the summit light at the observatory, shot_down kneel, birthing scene). Whole story ch2 to the end played by the test (212 missions, 2 known harness-only stops). Auto drive no longer gets stuck when the car starts facing away (three-point turn, longer back-ups). Suite 331/331 twice, opening PASS, un_swim PASS. Not built; last APK 0.15.0.
- Earlier 2026-12-23: desktop (Windows/Linux/macOS) added to the CI release; cuddle scene redone. Not built; last APK 0.15.0.
- Earlier 2026-12-22 late afternoon: deep check of people (float audit over 570 looks) and all scenes; hats/hoods/backpacks/stripes/earrings/saree fixed on the new bodies; 11 scenes fixed. Not built; last APK 0.15.0.
- Earlier 2026-12-22 afternoon: New Charcoal Stick-On Set (inners for backless/deep-neck tops). Not built; last APK 0.15.0. Suite 330/331 (auto-drive flaky).
- Earlier 2026-12-22 noon. Needleworks inners (satin set, rib bralette) count as inners; string bikini painted on the body. Not built; last APK 0.15.0. Suite 331/331.
- Earlier 2026-12-22 late morning. Inners/swimwear on the new bodies cut by the body shape (bikini, high-waist, one-piece, trunks). Not built; last APK 0.15.0. Suite 331/331.
- Earlier 2026-12-22 morning. Wide trousers keep their cut (leg tubes), all 8 Needleworks accessories in (new slots face/ears/back), so all 49 v2 sheets are in the game. Not built; last APK 0.15.0. Suite 330/331.
- Earlier 2026-12-22 early. **Needleworks v2 in code, not built:** Vikas's 49 new sheets imported for the MakeHuman bodies (13 new pieces + 28 redraws in the shop; accessories next), skirts/dresses as one smooth piece from the hips, shoes visible again, true drawing colours. Tools: tools/fashion/v2_normalize.py, masks_v2, tests/wear_sheet.gd. Suite 330/331 (auto-drive flaky). Last APK: 0.15.0.
- Earlier 2026-12-21 late night. **New people in code, not built:** MakeHuman bodies (tools/mh_body.py -> assets/body/body.json 6000 tris for High/Ultra, body_lo.json 3000 for Medium; keys m, f, k = child) with per-body skeletons ("rest"), real belly for pregnancy, raised cloth layer, real haircuts, kids use the child body (look.kid). Needleworks rebuilt for them (b2 + cov + cov_lo). New design templates in docs/fashion/v2 sent to Vikas. Release notes: docs/releases/next.md. Suite 331/331.
- Earlier 2026-12-21 night. **Also in code, not built:** the 0.15.0 crash ~40 s after start (SIGSEGV on the game thread, symbolised with Godot's Android debug symbols: GDScript Array.size on corrupted memory) is fixed: background look builds made meshes on worker threads, which corrupts renderer data on phones; workers now only build the shape, the mesh is made on the main thread. Her bust is moved to its anatomical place (bust point at 1.29 instead of 1.35, tools/people_mesh.py) with box-to-real torso heights mapped (Humanoid.F_TORSO_Y, same table in the garment tool). Needleworks pieces are read the way they are worn (torso sides follow the hem/neckline/straps, hands stay bare, cloth pictures mipmapped). Suite 331/331.
- Earlier 2026-12-21 evening. **In code, not built (fixes after Vikas's 0.15.0 phone report):** phone memory climbed to 3.5 GB on long fast drives in the countryside (Android closed the game): animal models are now reused, and no new animals appear while driving fast. Clothes: Needleworks cloth faces are cut at the drawn edge (clean sleeves/hems, no spikes), body faces fully under cloth are left out (no skin through sleeves), the patch sits on the cloth, earrings hang from the real ears. Suite 330/331 (known flaky pedestrians test).
- Earlier 2026-12-21 10:15: **0.15.0 (versionCode 1500) BUILT** (Vikas: "ok let's build then"): signed APK built in the sandbox (plain template, Wi-Fi rooms only) and sent to Vikas; the GitHub build (APK + AAB, nearby rooms) needs Vikas to run Actions -> Build Wildmap with version 0.15.0. Fixed before the build: a crash on quit (background look builds now finish before shutdown). Suite 331/331.
- Before the build (2026-12-21): **main = the 0.15.0 candidate with everything** (Vikas: "as 15 not yet built, so push all to 15"): the low-poly look + Mission Maker + 0.14.3 feedback + the former next-0.16 work (real people, animals, Kenney/Quaternius CC0 models, Needleworks .b2, hairstyles), with Medium trimmed for phones, and real low-poly motorbikes on Medium+ (street, dirt, super with fairing; Low keeps the box bikes). Branch next-0.16 is merged (no separate 0.16 now). Not built: when Vikas says "build", bump to 0.15.0 / 1500. Release notes: docs/releases/v0.15.0.md. Suite 331/331.
- Previously (2026-12-20 night): 0.14.3 (1403) is the last build. **Next build is 0.15.0 / 1500** (Vikas: "make it ready for 15"): low-poly look with Graphics Low/Medium/High/Ultra, Mission Maker, 0.14.3 feedback. Release notes ready in docs/releases/v0.15.0.md; version numbers NOT bumped yet (bump only when he says build).
- **Last APK Vikas has:** 0.14.2 (versionCode 1402), GitHub build 2026-12-17. No crash in his report: the sound-buffer fix held.
- **In 0.14.3 (bumped, waiting for the workflow run) — Vikas's 0.14.2 feedback:** real answerable calls after missions; Needleworks try-on visible (you beside the menu), shopkeepers face the room, garment edge gaps closed; new opening (pier -> Sam's drive -> park lunch -> first job in hand); < > arrows on every option row + Back from look to profile; pedestrians unstick from walls; Playhouse kids on clear ground and solid; lamp moved off the Playhouse/School gates; a scene per Playhouse game; fewer TTS retries. Also (evening): missions charge for what they buy (City Loft now $1,200, bought in c1_4; c1_4 after c1_7; Marco c1_5 after c1_2), offered only when affordable, results show Earned/Spent; "wait for evening/night" missions wait on the side so you can play others. Night: gender words ({Bro}...), street couples (off roads, solid, react), every road drive-checked end to end (grades, bridge banks, solid road surfaces, jets/lamps off roads). Later: indoor people have life (walkers, diners, greeting keepers, solid + reactions), 48 public WCs on the map + restroom scene, animals' legs walk. 2026-12-18: tattoos (Ink Studio, 12 body spots, 19 designs, 6 inks, laser removal); phone chat scrolls (drag, bubbles, opens at newest); volleyball teams face the net; Wildmap Life centre (Ink Studio, Juice Bar, Iron Gym, Yoga Studio on two floors; gym out of the mall); two-floor mall with escalators, stairs, light railings (food court, gift shop, cinema upstairs; restrooms with no keeper); every shopkeeper faces the customer; indoors never shows the sea or sky and the try-on camera stays inside the room; movies play in a cinema hall at the cinema and on your sofa at home (Movie Marathon now in the cinema); one big red suspension bridge on the western main road (towers, cables, hangers). Morning: "Swimwear underneath" at the home wardrobe: pick any saved swimwear outfit and you swim in it; tattoos are drawn only on bare skin: straps, bands and sleeves cover the part under them. Missions: every choice has its own end scene (17), 27 more mission moment scenes, every scene audited and fixed (camera, facing, positions, furniture), duplicate mission lines removed; cheat "Mark as completed". Afternoon: Needleworks Teal String Bikini + Navy Swim Briefs; new mission fg_7 Riverside Rumble (friends fight with you, shot, surgery, recovery); hospital monitor moved out of the way; the minimap shows rivers, sea, hills, trees, rocks and houses. Evening: Serene Spa massages; bed scenes close together; whole-island entrance audit (88 doors): homes for sale picked where you can walk from the road (new Frostpeak chalet and Pinewood/Suburb/Ranch homes), public WC huts only on level ground with a base under them, house front paths follow the ground as steps (never floating). Night: getting out of rivers/sea fixed (no more swim/walk/climb flip-flop: hysteresis, no unclimbable band, climbs hold slanted banks); highway bends wider (up to 130 m trim) and rounded corners at every T / + junction outside the city (drawn and shaped, main road level always wins on its own asphalt); 14 beach changing rooms (Paradise, seaside villages, campsites) and swimwear now changes only there by default (Settings 'Swimwear in the water' Off); beach-goers in swimwear: sunbathing on the back or on the chest with the top undone (bare back), strolling, swimming, at Paradise and seaside village beaches; developer console switch moved to hidden studio tools (phone Developer options: tap its title 10 times, then the studio password; only a salted hash is in the code). Now 0.14.3 (1403), bumped for the build. Tests: 331/331 + call_test, tryon_test, opening_test, arrows_test, playhouse_check, bounce_test, audio_pad_test, money_test, waiting_test, couples_test, road_check, road_drive, toilet_test, legs_test, indoor_test, ink_test, chat_scroll_test, floors_test, keepers_test, indoor_view_test, swim_choice_test, choice_scenes_test, scene_audit, cheat_complete_test, ink_mask_test, un_swim_test, river_mission_test, reach_audit, shore_exit_test, road_drive all PASS.
- **0.14.0 (versionCode 1400): built in the sandbox 2026-12-17 and sent to Vikas (no nearby rooms: plain template).** The GitHub build (with nearby rooms) needs Vikas to run Actions -> Build Wildmap -> Run workflow: tag pushes are refused from the sandbox. Contents:
  - crash work for Vikas's 0.13.0 reports: terrain bake bytes read on the main thread, voice retries capped, breadcrumbs (traffic, dialogs, scenes, saves, voice) in bug reports
  - in-house ads: billboards, murals, mall posters (scripts/ads.gd); brands VI6 Games, GameBox, Playhouse, Untitled Needleworks, movie posters
  - logos always drawn from the real artwork via scripts/logo.gd (VI6 Games logo, (c) mark, Untitled Needleworks patch + wordmark); never redrawn with boxes/text
  - Untitled Needleworks fashion store by the park (boutique), 8 pieces with the leather patch, buy/wear, home wardrobe row
  - bare mannequin design sheets in docs/fashion/ for Vikas to draw clothes on
  - the Needleworks collection: 26 pieces from Vikas's drawings (fashion/), 14 colours, any combination
  - swimming: RUN = FAST (2x); a car sinking in deep water drops you out swimming
  - crash work: land kept loaded in buildings/cutscenes, traffic waits for the ground, places ahead (marker, driving) prepared in idle time; native crash location (Android tombstone) + developer console in reports
  - real-player partners: gifts, hug/kiss/dances with a yes from the other phone, selfies, home visits, cook/TV together, block; own sky per player
  - nearby rooms (Bluetooth / Wi-Fi Direct multiplayer): plugin built on GitHub, in GitHub (Gradle) builds only; terms/privacy v2
- **Earlier work, all already in 0.13.0:**
  - the phone apps, toilet need, gym, weekend plans, Paradise Beach, marina boats, airport flight, wildlife and intro film
  - outfits and sleepwear, 6 new dateables, up to 3 players per phone, climbing
  - Rohan & Meena's baby arc, the mission picker cheat and the mission verification
  - the crash fix, partner routines and varied home activities, the sofa float fix
  - the school and the VI6 Games Playhouse in town, behind compound walls
  - the whole improvement list (driving, combat, living city, mission checkpoints/replay, tutorial, sound, graphics, save backup codes, in-game terms/privacy, text size), new hairstyles/hair types, outfit details, intro without spoilers, NPCs stop at water
  - baby story re-paced (news well after the wedding, growing bump, newlyweds and baby shower missions), couples kissing and dancing around the island
  - performance step 2: cached person and car meshes, pooled street looks, traffic spawns spread out (fewer hitches)
  - performance step 1: the pre-built terrain (`world/terrain.bin`, made by `bake_world` before every build)
- **Standing order: do NOT export, sign or deliver an APK until Vikas says "build".** Keep coding, testing, committing and pushing.
- **The next build should be 0.14.0** (versionCode 1400). See `setup_build_test.md`.
- **Last verification:**
  - Main suite: 331/331 passed (2026-12-17). Minis: 22 played, 0 stuck. Nearby transport test 12/12.
  - Mission spots: 1087, with 0 bad.
  - Mission play: all 206 missions played. The only 2 "stuck" are slow swim steps that pass with a longer wait.
- **Crash status:** the likely cause of the crashes while driving (a mission deleted the car while the player was in it) is fixed. The next build's crash report needs to confirm it.

## 3. How a session works

- Vikas sends requests, screenshots and in-game bug reports (from the diag/report feature) in chat.
- Claude implements them in this repo, then:
  - runs the headless tests;
  - takes screenshots to check the visuals and sends the useful ones to Vikas;
  - commits and pushes to `main`. Commits are authored as Vikas (use the identity of the recent commits: `git log -1 --format='%an <%ae>'`).
- At the end of each piece of work, Claude:
  - adds a dated section to `memory.md`;
  - updates section 2 of this file and `docs/handover/open_items.md`;
  - appends the new requests to `docs/handover/requests_log.md`;
  - re-runs `python3 tools/code_map.py`.
  This record must stay complete, so a lost chat never loses work.

## 4. Never commit

- The signing keystore and its password. The repo is public. The key is held by Vikas (see `setup_build_test.md`).
- APK/AAB files and `build/` (already in `.gitignore`).
