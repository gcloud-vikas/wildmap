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
The bodies are built from boxes (torso, upper arm, forearm, thigh, shin, hips). A design is
turned into: a garment type (shirt, jacket, dress, jumpsuit, kurta, …), fabric colours, sleeve
and hem length, and details (collar, buttons, zip, pockets, belt, print, the Needleworks
leather patch). Very fine detail (lace, small text) is simplified to what reads on a phone.
Current collection: `UN_ITEMS` in `scripts/avatar.gd`. Store: Untitled Needleworks, next to the
park, sells and lets you wear them; the home wardrobe has a "Needleworks pieces" row.

## Remaking these sheets
`xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 -- --tscript=mannequin`
then `python3 tools/mannequin_sheet.py`.
