# Working rules (how Vikas wants Wildmap work done)

## Process
- **Always read START_HERE.md first, and always keep the docs updated after every piece of work** (checklist in
  `CLAUDE.md`). Vikas asked for this on 2026-12-16 so a lost chat never loses anything.
- Never hard-code the GitHub owner or repo URL anywhere (code, CI, docs). The repo may move to a VI6 Games
  organisation. Use `git remote get-url origin`, or `${{ github.repository }}` in workflows.
- **No APK build, export, signing or delivery until Vikas explicitly says "build".** Approving a list of work ("include all
  these") is NOT a build request. On 2026-12-16 a build was made without being asked; Vikas said: next time do not
  proceed until he says.
- **No APK build, export, signing or delivery until Vikas says so.** He said "do not build app until i say" and
  "no new build yet" (2026-12-15/16). Code, tests, commits and pushes carry on as normal.
- **Errors are fixed, never reported as "known" (Vikas, 2026-12-23):** any bug, glitch or flaky test found is fixed in
  the same pass without asking ("you ask me only when new change to be done, not for error fixing, you have free
  hand"). Ask him only about new features or changes to how the game should be. Building still waits for "build".
- When he does say build:
  - bump the version (`major*10000 + minor*100 + patch` = versionCode);
  - export, sign with **his** key (alias `wildmap`) and send him the APK;
  - write `docs/releases/vX.Y.Z.md`.
- Build from the whole batch. He prefers testing many features together over one by one.
- Verify before saying something works:
  - run `--test`, `mission_check` and `mission_play`;
  - take screenshots of any visual change and send the useful ones.
- When he attaches an in-game bug report (Report / diag log), read it fully. Look for crashes, NaN or error spam,
  hitches and memory. Fix the causes, not just the symptoms.
- Commits go under his GitHub identity (same as recent commits). Use clear commit messages listing what changed.
- Keep `memory.md`, `START_HERE.md`, `docs/handover/*` up to date as you go (see START_HERE section 3). He has lost a
  chat before, and the repo is the memory.
- Don't ask him what to do next on routine choices. Pick the sensible option and tell him what you chose.
  Ask only when the choice is genuinely his (story direction, content he might not want, money or size trade-offs).
- Answer in plain, simple English. He reads on his phone.

## Game rules that are locked (full list in memory.md section 2)
- **Size:** fully offline Android game, as small as possible (target ~30–50 MB). Everything is procedural: the world from
  a seed, low-poly vertex colours, and sounds and music made in code. No texture packs, voice files or big assets.
- **Engine:** Godot 4.5.1, Compatibility renderer, arm64-v8a, package `com.vi6games.wildgame`.
- **No ads**, no IAP, no accounts. Multiplayer is local Wi-Fi/hotspot only.
- **Saves:** main + backup per player, up to 3 players per phone.
- **Branding:** "© VI [six-pip die] Games". VI6 Games logo = "VI" + a dice showing six.
- **Cheats:** hidden until unlocked from the phone (tap the build number, like Android developer options).

## Content lines (always kept, whatever the request)
- No nudity of adults. Bath, shower, bedtime, love and medical scenes are always covered (foam, towels, swimwear,
  blankets, sheets, frosted glass), and "love" is a cuddle plus a fade to black. Nothing sexual, ever.
- **Never any child nudity.** Babies are always wrapped, in a onesie, or under bath bubbles. Kids are scenery only and
  can never be hurt (no physics, they leave when there's a wanted level). School and Playhouse yards are walled in.
- Things that were declined and stay declined: babydolls, "briefs only", "nothing but blankets" for sleepwear, and
  explicit birth. The birth is shown under a sheet, and the scan shows only a bare bump.
- The baby story is **friends Rohan & Meena's baby** (you become the godparent), not the player's own child. Vikas
  agreed a player baby that never grows would look odd.
- Pregnancy, miscarriage and loss storylines for the player's partner were discussed. Vikas chose the friends' baby
  arc instead.
