"""Builds the clothes-design sheets in docs/fashion from the raw renders made by
tests/mannequin.gd (godot ... -- --tscript=mannequin writes /tmp/fshots/mq_*.png).
Scale: the camera shows 2.2 m over 1200 px, so 1 m = 545.45 px, ground at y=1200-0.1*545."""
from PIL import Image, ImageDraw, ImageFont
import sys
src = sys.argv[1] if len(sys.argv) > 1 else "/tmp/fshots"
out = sys.argv[2] if len(sys.argv) > 2 else "docs/fashion"
PPM = 1200 / 2.2
GROUND = 1200 - 0.1 * PPM
try:
    F = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 22)
    FB = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 30)
except OSError:
    F = FB = ImageFont.load_default()
for g in ["male", "female"]:
    for grid in [False, True]:
        views = [Image.open(f"{src}/mq_{g}_{v}.png").convert("RGB").crop((250, 0, 750, 1200)) for v in ["front", "back", "side"]]
        W, H = 500 * 3 + 80, 1200 + 110
        c = Image.new("RGB", (W, H), "white")
        d = ImageDraw.Draw(c)
        for i, im in enumerate(views):
            x0 = 60 + i * 500
            if grid:
                # 10 cm grid, heavier every 50 cm, heights in cm on the left.
                for k in range(0, 23):
                    y = GROUND - k * 0.1 * PPM + 70
                    d.line((x0, y, x0 + 500, y), fill=(200, 215, 235) if k % 5 else (150, 175, 210), width=1)
                for k in range(-25, 26):
                    x = x0 + 250 + k * 0.1 * PPM
                    if x0 <= x <= x0 + 500:
                        d.line((x, 70, x, 1270), fill=(200, 215, 235) if k % 5 else (150, 175, 210), width=1)
            # Paste the figure (anything not pure white) and draw its outline dark,
            # so the body edge is clear to draw clothes against.
            from PIL import ImageFilter, ImageChops
            mask = im.convert("L").point(lambda v: 255 if v < 253 else 0)
            edge = ImageChops.subtract(mask.filter(ImageFilter.MaxFilter(5)), mask)
            c.paste(im, (x0, 70), mask)
            c.paste((60, 64, 68), (x0, 70, x0 + 500, 1270), edge)
            d.text((x0 + 250, 40), ["FRONT", "BACK", "SIDE (facing left)"][i], fill="black", font=FB, anchor="mm")
        if grid:
            for k in range(0, 21, 5):
                y = GROUND - k * 0.1 * PPM + 70
                d.text((8, y), f"{k*10}cm", fill=(90, 110, 140), font=F, anchor="lm")
        d.text((W / 2, H - 20), f"Wildmap body template v2 (MakeHuman, {g}) - Untitled Needleworks design sheet" + (" - grid 10 cm" if grid else ""), fill=(80, 80, 80), font=F, anchor="mm")
        c.save(f"{out}/{g}_template{'_grid' if grid else ''}.png")
        print("wrote", g, grid)
