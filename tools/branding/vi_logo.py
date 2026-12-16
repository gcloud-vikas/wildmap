"""The VI Games logo without the (c), big and sharp, for billboards and posters.
Same drawing as mark.py (the approved mark): typewriter VI, a six-pip die, serif Games.
Run from the repo root: python3 tools/branding/vi_logo.py -> branding/vi_games_logo.png"""
import subprocess, tempfile, os
from PIL import Image
svg = '''<svg xmlns="http://www.w3.org/2000/svg" width="3200" height="480" viewBox="0 0 800 120">
<g fill="#ffffff">
 <text x="10" y="90" font-family="FreeMono" font-weight="bold" font-size="118">VI</text>
 <g transform="translate(188,18)">
  <rect x="3" y="3" width="70" height="70" rx="6" fill="none" stroke="#ffffff" stroke-width="7"/>
  <circle cx="22" cy="20" r="7"/><circle cx="54" cy="20" r="7"/>
  <circle cx="22" cy="38" r="7"/><circle cx="54" cy="38" r="7"/>
  <circle cx="22" cy="56" r="7"/><circle cx="54" cy="56" r="7"/>
 </g>
 <text x="296" y="92" font-family="Crimson Text" font-size="100">Games</text>
</g>
</svg>'''
d = tempfile.mkdtemp()
open(os.path.join(d, "l.svg"), "w").write(svg)
subprocess.run(["rsvg-convert", os.path.join(d, "l.svg"), "-o", os.path.join(d, "l.png")], check=True)
im = Image.open(os.path.join(d, "l.png")).convert("RGBA")
im = im.crop(im.getbbox())
pad = 24
out = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2), (0, 0, 0, 0))
out.alpha_composite(im, (pad, pad))
out.save("branding/vi_games_logo.png")
print(out.size)
