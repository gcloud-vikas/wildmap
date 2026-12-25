# Setup, test, screenshots, build, sign, release

## Tools (Linux)
- **Godot 4.5.1 stable:** the editor binary goes on the PATH as `godot`, with the export templates in
  `~/.local/share/godot/export_templates/4.5.1.stable/` (from godotengine.org or the GitHub release
  `Godot_v4.5.1-stable_export_templates.tpz`).
- **Java 17+** (for signing).
- **uber-apk-signer** jar (github.com/patrickfav/uber-apk-signer releases). The last session kept it at `/tmp/uber.jar`.
- **Android export:** non-Gradle export, `export_presets.cfg` is in the repo (preset "Android", arm64-v8a only).
  It needs an Android SDK path in the editor settings. The last session used a minimal fake SDK at
  `/opt/fake-android-sdk`, which works for non-Gradle export.
- **Screenshots** need `xvfb-run` and the opengl3 driver (Mesa/lavapipe works).

## Tests (headless)
- Main suite: `godot --headless --path . -- --test`. Prints `RESULT: N/N passed`; last run 291/291.
  The code is in `tests/auto_test.gd`, written as numbered steps. Step 47 covers the newer features.
- Any test script: `godot --headless --path . -- --tscript=<name>` runs `tests/<name>.gd`.
  - `mission_check`: checks every mission spot is reachable (1087 spots, 0 bad). `--raw` shows the spots before snapping.
  - `mission_play`: plays every mission (206). `--only=<prefix>` plays just that one, e.g. `--only=c4_6`.
  - Others include `nan_scan` (finds NaN errors), `flip_test`, `soak`, `perf` and `place_probe`.
  - Harnesses delete their saves at the end. A leftover save breaks the main suite.
- Screenshots: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 -- --tscript=<shot_script>`
  - Shot scripts: `kids_shot` (school/playhouse), `act_shot` (partner home activities), `lm_shot` (landmarks),
    `home_shot`, `shop_shot`, `party_shot`, `scene_shots2`, `lineup_outfits` / `lineup_glam`, and more.
  - Most write to `/tmp/fshots/`.

## Build (ONLY when Vikas says)
0. **Pre-build the terrain first:** `godot --headless --path . -- --no-bake --tscript=bake_world` (about 2 min). This writes
   `world/terrain.bin` (not in git). Without it the game still works, but is slower. Re-run it after any terrain change.
   After exporting, `unzip -l <apk> | grep terrain` should list it (inside the .pck).
1. Set the version in `export_presets.cfg` (Android `version/code` and `version/name`, plus the iOS `short_version` and `version`).
   Rule: versionCode = major*10000 + minor*100 + patch (0.12.0 → 1200, 0.13.0 → 1300).
2. Export: `godot --headless --path . --export-release "Android" build/Wildmap-unsigned.apk`
   The Android preset uses Gradle (for nearby rooms on GitHub). For a sandbox APK, switch `gradle_build/use_gradle_build`
   to false in the first preset for the export only (do not commit), then restore it. The "Could not find release
   keystore" error at the end is expected: the unsigned APK is still written; sign it in step 3.
3. Sign:
   `java -jar /tmp/uber.jar -a build/Wildmap-unsigned.apk --ks <keystore> --ksAlias wildmap --ksPass <pw> --ksKeyPass <pw> -o /tmp/sign/out`
4. Send the signed APK to Vikas and write `docs/releases/vX.Y.Z.md`.
5. Add the build to the memory.md change log and START_HERE section 2.

## Signing key (critical)
- Keystore file `wildmap.keystore`, alias `wildmap`. **It is not in the repo** (the repo is public).
- **Vikas keeps the keystore file and its password.** A copy was sent to him in chat on 2026-12-16.
  The last session also had it at `/opt/wildmap-keys/wildmap.keystore`.
- Every update must be signed with this same key. Otherwise Android refuses the update, and uninstalling would delete
  his saves.
- A new session must ask Vikas for the keystore file and password (or use the GitHub secrets below) before building.

## GitHub Actions release (APK + AAB + IPA, on demand)
- **What builds where:** the chat sandbox can only make the **APK**. The AAB needs a Gradle build, which needs Google's
  Maven (blocked here), and the IPA needs a Mac. **AAB and IPA come from GitHub Actions.** Run the workflow with
  platforms = `all` to get all three in one release.
- Pushing a tag builds Android only (APK + AAB). For the IPA, use Run workflow with `all` or `ios`.
- The IPA is unsigned unless the Apple secrets (APPLE_TEAM_ID, IOS_CERT_P12_BASE64, IOS_CERT_PASSWORD,
  IOS_PROFILE_BASE64) are set. An unsigned IPA must be re-signed before it installs on an iPhone, which needs an Apple
  developer account.
- As of 2026-12-16 the workflow has never completed a signed run, because the keystore secrets aren't set yet.
- Workflow: `.github/workflows/build.yml`. Version helper: `tools/ci/set_version.py`.
- Push a tag `vX.Y.Z` (or Actions → "Build Wildmap" → Run workflow). The workflow builds the signed APK/AAB and
  publishes a release with notes from `docs/releases/vX.Y.Z.md`.
- The newest build is always at `<repo URL>/releases/latest/download/Wildmap.apk` (repo URL from `git remote get-url origin`).
- It needs these repo secrets, which Vikas sets: `WILDMAP_KEYSTORE_BASE64`, `WILDMAP_KEYSTORE_PASSWORD`. They were not
  set as of 2026-12-16.
- The chat sandbox could not trigger Actions or reach some Google/Maven hosts, so builds were done locally in the sandbox.

## Nearby rooms (Bluetooth / Wi-Fi Direct multiplayer)
- Plugin source: `android/nearby` (Java, Google Nearby Connections 19.3.0, compileOnly godot 4.5.1.stable, AGP 8.7.3, Gradle 8.11.1).
- **Built only on GitHub** (`.github/workflows/nearby-plugin.yml`, runs on pushes that touch `android/nearby/**`): the sandbox can't
  reach Google's Maven. CI commits `addons/wildmap_nearby/bin/WildmapNearby-release.aar` back to main. The full Gradle log is always
  pushed to the `ci-logs` branch (`git fetch origin ci-logs && git show origin/ci-logs:nearby-plugin.log`). Check results without
  the website: `gh api repos/<owner>/<repo>/commits/<sha>/check-runs` (works through the proxy; `actions/*` APIs don't).
- `addons/wildmap_nearby/editor_plugin.gd` adds the AAR + `play-services-nearby` to **Gradle** Android exports only. The release
  workflow switches the APK preset to Gradle so nearby rooms are in GitHub builds. Sandbox builds (plain template) have Wi-Fi rooms only.
- Game side: `scripts/nearby_peer.gd` (MultiplayerPeerExtension; host = peer 1, star, SceneMultiplayer relays). net.gd uses it when
  `Engine.has_singleton("WildmapNearby")`. Test without phones: `godot --headless --path . -- --tscript=nearby_test` (fake plugin, 12 checks).
- Real test needs two Android phones close together, Bluetooth on, "Nearby devices" permission allowed.
- The sandbox cannot push tags (HTTP 403 from the proxy) or call the Actions API, so a GitHub release build is started by Vikas:
  repo -> Actions -> Build Wildmap -> Run workflow (version empty = export_presets.cfg, android, publish ticked).
- Developer console: phone Settings -> About -> Build number x7, then tap the "Developer options" title 10 times and enter the studio password (Vikas has it; never write it in the repo) (studio tools) -> Developer console / the E/W badge at the top. Copy puts the log on the
  clipboard. Problem reports include it and the native crash location. Turn it off before a public release (open_items).
- Maven Central can answer GitHub runners with HTTP 429 (Too Many Requests) and fail the Gradle export (seen 2026-12-17).
  The workflow now caches ~/.gradle between runs, puts Google's Maven Central mirror first (~/.gradle/init.d/mirror.gradle)
  and tries each export up to 3 times, 90 s apart. If it still fails with 429, just run the workflow again later.

### People and scene checks (2026-12-22)
- Floating parts: `godot --headless --path . -s tests/float_dump.gd` (ONLY=a,b to limit), then `python3 tools/float_audit.py 0.01`.
- Every scene, two frames each: `xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 -- --tscript=all_scene_shots [--only=a,b]` -> /tmp/allscenes.
  - In motion: add `MOTION=1` (10 frames per scene as /tmp/allscenes/<scene>_NN.jpg; use 640x360 to keep it quick; ~1 h for all 149).
- Money on screen and phone (Vix coin): `xvfb-run -a godot --path . --rendering-driver opengl3 -- --tscript=vix_shot` -> /tmp/vix_hud.png, /tmp/vix_phone.png.
- Sitting poses against ground and seat (skinned bodies): `xvfb-run -a godot --path . --rendering-driver opengl3 -s tests/sit_probe.gd` (SHAPE=0 for Low; prints SITP: PASS).
- Boarding a boat from the water: `godot --headless --path . -- --tscript=boat_climb_test` (prints BOAT: PASS).
- Needleworks back neckline: items.json "back_neck" (metres above the chest bone) drops back-facing cloth above that height within the neck's width (fashion_body.py); rebuild the item for body.json and BODY=body_lo.json. The body faces touching that bare band are kept in the game (not in cov), so nothing shows through past the cloth's edge.
- Needleworks small holes: fashion_body.py fill_small_holes() closes boundary rings under 0.25 m round inside one picture's uv area ("closed N small holes" in the build output).
- Open-world sitting pictures: `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -- --tscript=sit_world_shot` -> /tmp/sitw/bench.png, bench_side.png, cafe.png. Home seats: `--tscript=act_shot` -> /tmp/fshots/act_*.png.
- Hats on the sheet: tests/wear_sheet.gd LOOKS "k:" (boy) / "kf:" (girl); HAT=cols puts hats 1-4 across the row (HAT0=1 for 2-5); Q=0 for Low.
- Auto drive on its own: `godot --headless --path . -- --tscript=autodrive_probe` (YAW=radians to start the car facing another way; FINE=1 prints every frame between 5.5 and 8 s). Run several times: it is timing-sensitive under CPU load.
- Whole story: `PLAYSHOTS=/dir xvfb-run ... -- --tscript=mission_play` (frame every 2 s; prints MISSION STUCK lines and a MISSION PLAY summary). c1_4 always stops (needs $1,200; the harness does no jobs).
- Pictures while playing: PLAYSHOTS=/dir on `opening_test` / `mission_play` saves a frame every 2 s.

### Desktop (2026-12-23)
- Presets "Windows Desktop", "Linux", "macOS" in export_presets.cfg (PCK embedded; macOS universal, ad-hoc signed, not notarised).
- project.godot: S3TC/BPTC texture import on (desktop needs it; the APK still uses ETC2/ASTC only).
- CI (build.yml): new `desktop` job on ubuntu (Godot desktop templates), zips per platform; tag pushes now build Android + desktop; the Run-workflow default is `android_desktop`; the release takes all files. Desktop log: branch `ci-logs-desktop`.
- tools/ci/set_version.py also sets the Windows four-number version.
- Desktop keys in touch_ui.gd; first-run quality on an exported desktop game is High (settings.default_quality).
- Not yet run in CI: the first run will be the first desktop export.
- Run the check scripts headless (`godot --headless --path . -- --tscript=NAME`): rendered in the sandbox they crawl at 1-2 fps. indoor_view_test needs pictures: run it rendered at 480x270.
- Splash picture: `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -- --splash-scene --quality=2` (writes /tmp/splash_bg.png), then in a scratch folder with branding/copyright.png: `python3 tools/branding/make2.py --splash-only`; resize splash_rainbow.png to 1600x900 as branding/splash.png. The loading bar is drawn live (scripts/loading_screen.gd), never painted into the picture.
- Computer builds locally (like CI): export templates from the Godot 4.5.1 .tpz into ~/.local/share/godot/export_templates/4.5.1.stable; in a copy of the project: `--tscript=bake_world` with `--no-bake`, then `--export-release "Linux" / "Windows Desktop" / "macOS"`. Play the Linux build under Xvfb; python-xlib (pip) can send clicks, keys, drags and wheel.
- Bodies: `python3 tools/mh_body.py /tmp/mh/makehuman/data 6800 assets/body/body.json 2600` and `python3 tools/mh_body.py /tmp/mh/makehuman/data 3500 assets/body/body_lo.json 1400` (needs pyfqmr: pip install --break-system-packages pyfqmr). After any body change rebuild every Needleworks piece for both bodies (fashion_body.py, BODY=body_lo.json for the low one).
- Looking-at-yourself screens: `xvfb-run -a -s "-screen 0 1280x576x24" godot --path . --rendering-driver opengl3 --resolution 1280x576 -- --tscript=creator_shot --quality=1` -> /tmp/fshots/creator_*.png.


### Acted voices (2026-12-25)
- `assets/voice/*.ogg` (579 lines, 8.3 MB) are made by `tools/voice/` (Qwen3-TTS VoiceDesign + real CC0 laughs/gasps), not by the build. Setup, recording, checks and the file-name rule are in `tools/voice/README.md`.
- After changing any spoken line's text in `scripts/scenes_data.gd` or a `talk` step in `scripts/story_data.gd`, run `--tscript=voice_clips_test`: it lists lines without a recording (they fall back to the phone's voice). Record them with `make_voices.py record WORK` (only missing lines are recorded), `check`, `build`, then `godot --headless --path . --import`.
- Memory: the recorder needs about 5 GB; don't run the checker or the game tests at the same time on the 7 GB sandbox.
