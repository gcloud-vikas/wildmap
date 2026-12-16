# Open items and next steps (keep this current)

Last updated 2026-12-16.

## Waiting on Vikas
- **Say "build".** The next APK is 0.13.0 (versionCode 1300) and contains everything since 0.12.0. See START_HERE section 2.
- When he sends the 0.13.0 bug report, check that the "crash while driving" is gone. The fix: missions no longer delete a car
  the player is sitting in, and `player._vehicle_gone()` exits safely.
- For the GitHub release link, he needs to add the `WILDMAP_KEYSTORE_BASE64` and `WILDMAP_KEYSTORE_PASSWORD` secrets and run the workflow.

## Blocked by the sandbox
- Nearby / Bluetooth multiplayer (Google Nearby plugin) needs dl.google.com, maven.google.com and repo1.maven.org,
  which the chat sandbox blocks. Wi-Fi/hotspot LAN multiplayer works and is in the game.

## Small known things
- `mission_play` reports 2 swim steps (c4_6 and mini_test_boat) as "stuck" because of its time limit. Both pass with a longer wait.
  Not a game bug.

## Ideas discussed, not started
- Gang truce, or joining a gang.
- A separate premium boutique (high-end clothes shop).
- A stripped custom Godot engine template for a smaller APK (needs the Android NDK).
- More school life: parent-teacher day, the sports day in the story.
- Playhouse arcade mini-games as real playable games (right now PLAY just passes the time with a fun result).

## Just finished (2026-12-16, code only)
- Partners are in one place at a time: home, their hangout, or out (`people.whereabouts`).
  At home they do varied things (`people.home_activity`), and their hangout spot and pose change by day.
- Sofa float fixed. Seated, lying and bath poses keep their height.
- The school and the VI6 Games Playhouse are city blocks near the start park, inside compound walls with one gate each.
  Kids play there as scenery.
