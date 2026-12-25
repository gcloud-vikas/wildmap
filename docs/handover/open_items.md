# Open items and next steps (keep this current)

Last updated 2026-12-25.

## Before a public release
- Developer console: settings.gd dev_console now defaults Off and the switch is in hidden studio tools (phone Developer options title, 10 taps). Check dev_console.gd ENABLED_DEFAULT before public release.

## Waiting
- **0.16.2 (1602) set up 2026-12-25: Vikas runs Actions -> Build Wildmap (android_desktop), then listens.** Acted voices for every scene and mission line. Notes docs/releases/v0.16.2.md (includes 0.16.1).
- **Voices approved by Vikas (2026-12-25, from the sample video).** Next: he plays them in the game after the build.
- **His ears decide the voices:** if a line sounds wrong, change its direction in tools/voice/acting.tsv and record that line again (ONLY=key). If they still sound fake, the next step (from the Barefoot King chat) is Vikas acting lines on his phone and a voice-conversion tool turning his voice into each character.
- Just finished: random freeze + memory blow-up when building some bodies fixed (humanoid._parts). Watch his next phone report for "low memory" closes.
- Not voiced yet (phone voice): people chatting around the island (greetings, topics, gift thanks), generated lines with names or places in them. Could be recorded per person next if he wants.
- (Before:) 0.16.1 (1601) set up 2026-12-25 (faces, fitting stage, voices finish lines).
- (Before:) **0.16.0 (1600) set up 2026-12-23: Vikas runs Actions -> Build Wildmap (android_desktop), then tests on his phone and laptop.** Release notes docs/releases/v0.16.0.md.
- (Before:) **Next build (after 0.15.0): waiting for Vikas's "build".** Everything since 0.15.0 is in code and pushed (docs/releases/next.md): new bodies + Needleworks v2, inners, Stick-On Set, scene and people fixes, cuddle scene, desktop CI (Windows/Linux/macOS), the 2026-12-23 perfection pass. Then he tests on the phone and the desktop zips from the CI release.
- **Just finished (2026-12-23 late night):** every check script run and passing; faults fixed (mission spots under road surfaces, Ink Studio bare skin on Medium+, auto drive lane + braking, scene framings). Ready to ask Vikas for "build".
- **Earlier (2026-12-23 evening):** money is Vix (coin, all prices, Sam's line on arrival).
- **Earlier (2026-12-23 evening):** sitting poses (legs in the ground) fixed and measured; seats 0.45 m.
- **Earlier (2026-12-23 late afternoon):** Vikas's picture review (seats, hats, delivery sheet, box props) and boarding a boat from the water. See memory.md.
- **Earlier (2026-12-23):** all 149 scenes checked in motion and ~45 fixed; full story playthrough; auto drive from a wrong-way start; floating furniture in scene sets. See memory.md.
- **0.14.3 (1403) bumped 2026-12-18 on Vikas's "build": he runs the workflow (Actions -> Build Wildmap -> Run workflow). Then wait for his feedback. Contents:** calls, Needleworks store, opening, arrows, walls, Playhouse kids/lamp/scenes, mission money (pay/buy_home, Earned/Spent), waiting missions, gender words, couples, roads, indoor life, public WCs, animal legs. Ask nothing; when he says build, bump + release notes, he runs the workflow.
- **Voices silent on his phone:** Android's text-to-speech engine never starts there ("Text to Speech not initialized"). His side: phone Settings -> General management -> Text-to-speech -> pick an engine (Google/Samsung) and download English voice data.
- **CRASH: fixed in 0.14.2 (no crash in his 0.14.2 report).** Was: 0.14.1's tombstone, symbolised with Godot's 4.5.1 debug symbols, showed AudioStreamPlaybackWAV::decode_samples reading past a looping sound. Fix: audio.gd pads every sound. Bumped to 0.14.2 (1402) + release notes with his ok; he runs the workflow, then confirm with his next report. See memory.md 2026-12-17 (sound crash).
- **0.14.0 sent (sandbox build, Wi-Fi rooms only).** Vikas to test: crashes gone? Needleworks pieces. For nearby rooms: he runs Actions -> Build Wildmap -> Run workflow (sandbox cannot push tags or start workflows).
- **0.13.0 crashes on his Samsung (SM-E346B):** fixes in code, unconfirmed (no GPU here). Meanwhile suggested: Settings -> Background loading Off, Voices Off. Next bug report will show the breadcrumbs.
- **More Needleworks designs:** he draws on docs/fashion/*_template*.png; add to tools/fashion/items.json + avatar.UN_ITEMS, run the importer (docs/fashion/README.md).
- **Ad view counting server:** which server to use (see the advertising section).
- When he sends the 0.13.0 bug report, check that the "crash while driving" is gone. The fix: missions no longer delete a car
  the player is sitting in, and `player._vehicle_gone()` exits safely.
- For the GitHub release link, he needs to add the `WILDMAP_KEYSTORE_BASE64` and `WILDMAP_KEYSTORE_PASSWORD` secrets and run the workflow.

## Blocked by the sandbox
- Nearby plugin can't be built here (Google's Maven blocked) -> built by GitHub (nearby-plugin.yml). Done; see setup_build_test.md.
- Nearby rooms need a real two-phone test (next GitHub build). Sandbox-built APKs have Wi-Fi rooms only.

## Small known things
- 2026-12-23: "auto drive follows the route" failed when the car started facing away (it circled into a kerb and stayed stuck). Autopilot now does a three-point turn and escalating back-ups; suite 331/331 twice since. Watch it.
- 2026-12-23 night: "auto drive brakes and parks at the marker" (flaky, drv false) fixed: the test now gets into its own car. "pedestrians walk the city" (7 of 8 at 3 s) now waits up to 8 s. Watch both.
- 2026-12-23 late night: taxi test ("passenger gets in") now gets into its own car and keeps it parked. Watch it.
- "auto drive brakes and parks at the marker" failed once (2026-12-16 night), passed on re-run. Watch it.

## Performance plan for public release (agreed direction 2026-12-16, start when Vikas says)
Goal: GTA-mobile smoothness on his phone, for a public release. Measured on 2026-12-16 with `tests/chunk_size.gd`:
a built world chunk (128 m) saves to about 5 KB compressed. The whole island is about 4,900 chunks, so roughly
25–60 MB, plus collision data. APK today: about 27 MB.
1. DONE (2026-12-16) as a pre-built terrain shipped in the game (world/terrain.bin, 7.3 MB, 8.6x faster chunks).
   Original idea: cache the built world on the phone (build each chunk once, then load it), capped at about 100 MB, in the app's storage.
   The APK stays about 27 MB.
2. IN PROGRESS: removing hitches. DONE so far: cached person/car meshes, pooled looks, spread-out traffic spawns
   (p95 frame -37%). Still to do: NPC spawn spikes (npc _ready), warming meshes on a worker thread, and phone render
   settings (shadows, draw distance) checked on device.
   Original idea: build chunks on a worker thread, so driving never waits for them.
3. Native C++ (GDExtension) for world building, traffic and crowds: about +2–4 MB of APK, roughly 10x faster loops.
4. Phone performance profiles (traffic, crowd and draw distance per quality level), plus on-device profiling from bug reports.
Public-release checklist to plan alongside: Play Store AAB, privacy policy, content rating, crash reporting kept local/opt-in.

## Improvement list (2026-12-16): ALL DONE in code, shipping in 0.13.0
See memory.md "0.13.0 batch". Next: Vikas tests 0.13.0. Use its bug report to confirm the crash fix and to tune the driving
feel, combat and performance on his phone.

## In-world advertising (asked 2026-12-16): waiting on Vikas's choice
Billboards, shop fronts, wall art and bus stop posters in the city are easy to add, and they fit the art style.
Three ways to fill them:
1. **Own brands only:** VI6 Games, GameBox, the Playhouse and made-up island brands. No change to "no ads".
2. **Direct deals:** real businesses buy a billboard. Their artwork ships inside the game with an update. Still offline,
   no tracking and no SDK, but the Play listing must then say "Contains ads".
3. **In-game ad network** (Anzu, Admix style): automatic and paid per view, but it needs the internet, an SDK and
   device data. That breaks offline, no data and no ads, and needs the privacy policy, store data-safety form and consent rewritten.
Recommendation: build the billboard system now with 1 (and 2 ready), and avoid 3.
**Vikas's direction (2026-12-16):** ads are shipped inside the game. When the phone is online, the game reports to a
server once (no constant internet), so the device counts as having viewed the ads. Proposed design: an anonymous
random install ID plus counts of how often each ad was actually on screen, sent once per ad set/version. No personal
data. It still has to be declared in the privacy policy, terms and Play data-safety form, and it needs a small
counting server. Waiting for Vikas to say start, and which server to use.

## Before publishing (Vikas)
- Add a contact email to docs/release/privacy_policy.md and terms_of_use.md (and legal.gd if wanted).
- Host the privacy policy at a public URL for the Play Console.
- Make the store graphics and run the IARC questionnaire (docs/release/content_rating.md).

## Ideas discussed, not started
- Mission Maker (Vikas, 2026-12-18: "keep this, slowly"): make your own missions from the game's blocks (steps, places, cast, layouts, actions, camera); saved per phone; say clearly that new blocks come with updates; "can't find what you need" notes. Example wished-for blocks: grab/kidnap scene, tied-up pose, cage room, escape step.
- Gang truce, or joining a gang.
- A separate premium boutique (high-end clothes shop).
- A stripped custom Godot engine template for a smaller APK (needs the Android NDK).
- More school life: parent-teacher day, the sports day in the story.
- Playhouse arcade mini-games as real playable games (right now PLAY just passes the time with a fun result).

## Next (Needleworks v2)
- Leftovers seen in the turnarounds: white Knit Vest / Cream Cropped Shirt sides slightly ragged; earrings are true size (small) and hide under long hair; Low quality has no new accessories (Medium and up only) and reads v2 clothes onto the box body.

## Waiting on Vikas
- Say "build" for the next version (notes: docs/releases/next.md).
- MakeHuman sample bodies (sheet sent 2026-12-21): if approved, put them in the game (rig, eyes, hair, painting, clothes).

## Just finished (2026-12-23, not built)
- Desktop release set up (presets, CI desktop job, keys). Waiting: the first CI run (when Vikas says build) is the first real desktop export; check it then.

## Just finished (2026-12-22 afternoon, not built)
- Charcoal Stick-On Set (f_stick_set): stick-on cups (clasp at the lower ends, no straps/back band) + thong-back briefs; counts as inners. Suite 330/331 (auto-drive flaky), un_swim_test PASS.

## Just finished (2026-12-22 afternoon, not built)
- Deep check: every look option audited for floating parts (tests/float_dump.gd + tools/float_audit.py); every scene recorded (tests/all_scene_shots.gd) and reviewed; fixes listed in memory.md.

## Just finished (2026-12-22 noon, not built)
- Needleworks inners: satin set + rib bralette usable as inners; string bikini painted cleanly on the body. Suite 331/331, un_swim_test PASS.

## Just finished (2026-12-22 late morning, not built)
- Inners/swimwear on the new bodies follow the body (bikini, high-waist, one-piece, trunks). Suite 331/331.

## Just finished (2026-12-22 morning, not built)
- Palazzo/wide trousers keep their cut; all 8 accessory sheets in the game (glasses, earrings, pendant, chain, backpacks). Every one of the 49 sheets is now in. Suite 330/331 (auto-drive flaky).

## Just finished (2026-12-22 early, not built)
- Needleworks v2: 13 new pieces + 28 redraws on the new bodies, in the shop; skirts hang from the hips, shoes visible, true colours, no hood boxes. Suite 330/331 (auto-drive flaky).

## Just finished (2026-12-21 night, not built)
- Crash ~40 s after start fixed (worker threads made meshes). Bust anatomical. Clothes worn properly (clean sides, hands bare).

## Just finished (2026-12-21 evening, not built)
- Memory: animal model reuse + no animal spawns at speed (phone low-memory kills). Needs a phone check of a long fast countryside drive after the next build.
- Clothes: clean cut sleeves/hems, no skin through cloth, patch on cloth, earrings on ears.

## Waiting on Vikas (2026-12-21)
- Run Actions -> Build Wildmap -> Run workflow, version 0.15.0, android (gives the AAB and nearby rooms). Then phone check: Medium smoothness (draw calls ~2.4x 0.14.2).

## Just finished (2026-12-21)
- 0.15.0 (1500) built: sandbox APK sent; quit crash fixed (Humanoid.wait_all).
- Real low-poly motorbikes on Medium+ (street, dirt, super with fairing); Low keeps box bikes. In 0.15.0, not built.

## Still simple shapes (later, when Vikas asks)
- City and shop buildings (blocks), bicycles none, camels llama-shaped, rabbits/fish/dolphins blocks. Check Medium draw calls on the phone after the 0.15.0 build.

## In progress (2026-12-18)
- Mission scenes step 2 done (27 scenes). Left without an end scene on purpose: drives, deliveries, pickups, plain errands, and talk-only missions (c1_1-c1_3, c2_1, c2_2, c2_4, c2_5, c2_7, c3_1, c3_3, c3_8a/b, c4_1, c4_5, c5_x except c5_7, c6_1, c6_3, c6_4, c6_7, c7_1-c7_3, c7_5, c7_8, c8_1, c8_3, sam_1 is a choice scene, sam_2 has one). Vikas can name any he wants a scene for.

## Next version (0.15.0), planned by Vikas 2026-12-18 — Mission Maker DONE in code 2026-12-20
- **Mission Maker** (players build their own missions in the game): built only from the blocks the game already has (places, people, steps like goto / talk / fight / drive / collect / wait, existing scenes, sets and actions); the maker says so, and collects "can't find what you need" notes. Missions saved on the phone (small JSON, no real storage cost). Start only after the 0.14.3 workflow has run, so unfinished work never goes into that build.
- **A small holiday island** ("holiday land" kind of place): Vikas will give the plan later. Do not design it before he does.

## Merged into main for 0.15.0 (was branch next-0.16)
- Done: nature models + ground clutter, village houses, cars, city trees, animated animals, joined real people (face + hair from Quaternius, outfits painted from boxes).
- Done too: threaded people builds, tattoos on real skin, Needleworks .b2 on the real body, hairstyles, lips, eye whites, beards.
- Next: city/shop buildings; phone triangle/frame-time check on a real device; rabbits/fish/dolphins still blocks; camels are llama-shaped. Phone check of Medium on the 0.15.0 build (draw calls ~2.4x 0.14.2).

## Just finished (2026-12-20, code only, not built; next build 0.15.0 / 1500, notes ready)
- Low-poly look (Graphics Low/Medium/High/Ultra, Low = classic blocks), Mission Maker. Holiday island still waits for Vikas's plan.

## Earlier (2026-12-19)
- 0.14.3 feedback: bridges for all roads on water (white Port Marlin suspension bridge), towels in washroom scenes, toilet scenes by place with doors, change into swimwear at every WC (no changing huts), people off roads / solid families / turn at walls, phantom food sign, try-on blockers hidden, shoe gaps, tattoo anywhere with a pointer (studio + creator).
- Open: Vikas said hands show through UN outfits; not reproduced in pictures (hoodie, dress look right) — ask nothing, watch his next screenshots.

## Earlier (2026-12-18)
- Night: shore exits (shore_exit_test 70/70), wider highway bends + rounded junction corners (road_drive/road_check PASS), 14 changing rooms + swimwear only there by default, beach-goers (sunbathing, bare-back face down, strollers), hidden studio tools for the developer console. Ready for "build" (0.14.3 / 1403).
- Entrance audit (tests/reach_audit.gd, 88 doors) PASS: homes for sale on walkable houses, WC huts on level ground with a plinth, house paths follow the slope as steps. Ready for Vikas's "build" (0.14.3 / 1403).
- Every mission choice has its own end scene (scenes_data.CHOICE_SCENES).
- Tattoos (Ink Studio), phone chat scrolling, volleyball facing, Wildmap Life centre, two-floor mall, all keepers facing you, no sea indoors + try-on camera inside rooms, cinema/home movie scenes, the big suspension bridge. Swimwear underneath (home wardrobe).
- Next build when Vikas says "build": 0.14.3 (versionCode 1403).
- Offered, waiting on Vikas: a graphics upgrade plan (rounder shapes); lower-back / hip tattoo spots; an animated climb.

## Just finished (2026-12-16 late evening, code only)
- In-house ads (scripts/ads.gd), VI Games logo correction (VI + dice, with a gap), all logos from the real artwork (scripts/logo.gd).
- Real-player partners (gifts, moments with consent, home visits, own sky).
- Nearby rooms: Android plugin (GitHub-built AAR), NearbyPeer transport, room menu, privacy/terms v2.
- Swimming: RUN = FAST, sinking car -> swim (fixes the 2 stuck swim steps).
- Untitled Needleworks: boutique store, 8 pieces, patch picture on clothes, ads, wardrobe row; bare mannequin sheets (docs/fashion).

## Finished earlier (2026-12-16, code only)
- Partners are in one place at a time: home, their hangout, or out (`people.whereabouts`).
  At home they do varied things (`people.home_activity`), and their hangout spot and pose change by day.
- Sofa float fixed. Seated, lying and bath poses keep their height.
- The school and the VI6 Games Playhouse are city blocks near the start park, inside compound walls with one gate each.
  Kids play there as scenery.
