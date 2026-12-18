# Untitled Needleworks — clothes design sheets

These are the in-game bodies, drawn flat (no perspective) on white, so clothes can be drawn
straight on top of them.

| File | What |
|---|---|
| `male_template.png` / `female_template.png` | Front, back, side. Plain grey base clothes. |
| `male_template_grid.png` / `female_template_grid.png` | Same, with a 10 cm grid (heavier line every 50 cm) and heights on the left. |

## How to send a design
1. Draw on top of a sheet (any app: phone sketch app, Procreate, Photoshop, paper and a photo).
2. Draw at least the **front** and **back**. Side is optional.
3. Write the piece's name, men/women, and the price you want (in-game $), and say which colours
   are fabric and which are trims (collar, buttons, stitching, patch).
4. Put the image in the chat or the repo (`docs/fashion/designs/`).

## How a design becomes game clothes
Your drawing itself becomes the cloth, so the piece looks exactly as drawn:
1. Save the sheet as `docs/fashion/designs/<id>.jpg` (ids start with `f_` for women, `m_` for men).
2. Add it to `tools/fashion/items.json` (sheet, body, slot: top / bottom / dress / outfit / shoes / hat / neck / wrist,
   and where the small leather patch goes) and to `UN_ITEMS` in `scripts/avatar.gd` (name, price).
3. Run `python3 tools/fashion/fashion_import.py <id>` then `godot --headless --path . --import`.
4. Check it: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 -- --tscript=fashion_shot "--set=f:<id>+f_jeans" [--walk] [--colour=7]` (pictures in /tmp/fshots).
Tips for drawing: keep the body grey visible wherever there's no cloth (open backs, necklines), draw front, back and side,
and keep pieces within the grid. Every piece can be recoloured in the game; patterns keep their look.
The current collection (28 pieces, including the Teal String Bikini and Navy Swim Briefs) is in `UN_ITEMS`; the store has 12 mannequins with mixed looks.

## Remaking these sheets
`xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 -- --tscript=mannequin`
then `python3 tools/mannequin_sheet.py`.

For pieces with very little cloth (string bikinis) set `"drop_grey": true` in items.json: grey body shading on the sheet is never cloth and thin strings are thickened.
