import subprocess
# "(c) VI [die] Games": typewriter-style VI, a six-pip die for the 6, serif "Games".
H = 120
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="940" height="{H}" viewBox="0 0 900 {H}">
<g fill="#ffffff">
 <text x="10" y="92" font-family="Crimson Text" font-size="104">©</text>
 <text x="118" y="90" font-family="FreeMono" font-weight="bold" font-size="118">VI</text>
 <g transform="translate(296,18)">
  <rect x="3" y="3" width="70" height="70" rx="6" fill="none" stroke="#ffffff" stroke-width="7"/>
  <circle cx="22" cy="20" r="7"/><circle cx="54" cy="20" r="7"/>
  <circle cx="22" cy="38" r="7"/><circle cx="54" cy="38" r="7"/>
  <circle cx="22" cy="56" r="7"/><circle cx="54" cy="56" r="7"/>
 </g>
 <text x="404" y="92" font-family="Crimson Text" font-size="100">Games</text>
</g>
</svg>'''
open("copyright.svg", "w").write(svg)
subprocess.run(["rsvg-convert", "copyright.svg", "-o", "copyright_raw.png"], check=True)
from PIL import Image
im = Image.open("copyright_raw.png").convert("RGBA")
im = im.crop(im.getbbox())
im.save("copyright.png")
bg = Image.new("RGBA", (im.width + 80, im.height + 60), (6, 13, 22, 255))
bg.alpha_composite(im, (40, 30))
bg.save("copyright_preview.png")
print(im.size)
