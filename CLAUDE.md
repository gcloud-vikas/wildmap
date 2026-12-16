# Instructions for Claude (and any AI or person working on Wildmap)

## ALWAYS, at the start of every session
1. Read `START_HERE.md` before doing anything. Then read the files it lists in order (working rules, open items,
   memory.md, the request log, HOW_TO_BUILD.md, setup/build/test, and the code map as needed).
2. Follow `docs/handover/working_rules.md`. In particular, **no APK build until Vikas says so**, and the content lines.

## ALWAYS, while working: keep the docs updated
The repo is the project's memory. Chats can be lost, so nothing may live only in a chat.
After **every** piece of work (before you reply that it's done), update and push:
- `START_HERE.md` section 2 ("Where things stand"): date, last APK, what is in code but not built, last test results.
- `memory.md`: a dated section for what was built or decided, and any changed locked decision.
- `docs/handover/requests_log.md`: each new request from Vikas and what was decided or built.
- `docs/handover/open_items.md`: what's waiting, blocked, next, and just finished.
- `docs/handover/code_map.md`: run `python3 tools/code_map.py` after code changes.
- `HOW_TO_BUILD.md` and `docs/handover/setup_build_test.md`: whenever the build, signing, CI or versions change.
- `docs/story.md` / `docs/scenes.md`: whenever story or scene plans change.
Commit the doc updates together with the code, or straight after it, and push. A task is not finished until the docs are pushed.

## Never
- Hard-code the GitHub owner or repo URL anywhere. The repo may move to a VI6 Games organisation.
- Commit the keystore, its password, or any APK/AAB/IPA.
