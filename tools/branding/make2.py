import subprocess
from PIL import Image, ImageDraw, ImageFont, ImageFilter

NAVY = "#1b2340"

def letters_svg(word, colors, size=200, tilt=True, font="Archivo Black"):
    # Each letter: deep extrusion, thick navy outline, light-to-base gradient, top shine.
    x = 30
    adv = {"W": 1.05, "I": 0.42, "L": 0.66, "D": 0.80, "M": 0.98, "A": 0.84, "P": 0.76}
    defs, body = [], []
    for i, ch in enumerate(word):
        c0, c1 = colors[i % len(colors)]
        gid = f"g{i}"
        defs.append(f'<linearGradient id="{gid}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c0}"/><stop offset="1" stop-color="{c1}"/></linearGradient>')
        rot = (-5 if i % 2 == 0 else 4) if tilt else 0
        dy = (-6 if i % 2 == 0 else 6) if tilt else 0
        y = 230 + dy
        g = f'<g transform="rotate({rot} {x + size*0.4} {y - size*0.35})">'
        # extrusion
        for k in range(12, 0, -1):
            g += f'<text x="{x + k*1.2}" y="{y + k*1.6}" fill="{NAVY}" stroke="{NAVY}" stroke-width="22" stroke-linejoin="round">{ch}</text>'
        g += f'<text x="{x}" y="{y}" fill="url(#{gid})" stroke="{NAVY}" stroke-width="16" stroke-linejoin="round" paint-order="stroke">{ch}</text>'
        g += f'<text x="{x}" y="{y}" fill="#ffffff" opacity="0.28" clip-path="url(#shine)">{ch}</text>'
        g += '</g>'
        body.append(g)
        x += size * adv.get(ch, 0.8)
    width = x + 50
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="330" viewBox="0 0 {width} 330">
<defs>{''.join(defs)}<clipPath id="shine"><rect x="0" y="0" width="{width}" height="150"/></clipPath></defs>
<g font-family="{font}" font-size="{size}">{''.join(body)}</g>
</svg>'''
    return svg, width

def ribbon_svg(text, w=760):
    h = 96
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{w+80}" height="{h+40}" viewBox="0 0 {w+80} {h+40}">
<polygon points="8,40 70,40 70,{h+30} 8,{h+30} 34,{h/2+35}" fill="#c9a66b" stroke="{NAVY}" stroke-width="7" stroke-linejoin="round"/>
<polygon points="{w+72},40 {w+10},40 {w+10},{h+30} {w+72},{h+30} {w+46},{h/2+35}" fill="#c9a66b" stroke="{NAVY}" stroke-width="7" stroke-linejoin="round"/>
<rect x="40" y="14" width="{w}" height="{h}" rx="6" fill="#fbecc6" stroke="{NAVY}" stroke-width="8"/>
<rect x="50" y="22" width="{w-20}" height="10" fill="#ffffff" opacity="0.6"/>
<text x="{40+w/2}" y="{14+h/2+18}" font-family="Montserrat" font-weight="800" font-size="46" fill="{NAVY}" text-anchor="middle" letter-spacing="3">{text}</text>
</svg>'''

def render(svg, name, scale=1.0):
    open(name + ".svg", "w").write(svg)
    subprocess.run(["rsvg-convert", "-z", str(scale), name + ".svg", "-o", name + ".png"], check=True)
    return Image.open(name + ".png").convert("RGBA")

def pixelate(im, factor=3):
    small = im.resize((im.width // factor, im.height // factor), Image.LANCZOS)
    return small.resize((small.width * factor, small.height * factor), Image.NEAREST)

def sparkle(d, cx, cy, r, col=(255, 232, 92, 255)):
    pts = [(cx, cy - r), (cx + r * 0.22, cy - r * 0.22), (cx + r, cy), (cx + r * 0.22, cy + r * 0.22),
           (cx, cy + r), (cx - r * 0.22, cy + r * 0.22), (cx - r, cy), (cx - r * 0.22, cy - r * 0.22)]
    d.polygon(pts, fill=col, outline=(27, 35, 64, 255))

PALETTES = {
    "rainbow": [("#ffb15c", "#f26b1d"), ("#7fe3ff", "#1ea7d6"), ("#ffe36b", "#f5a623"), ("#9ff07a", "#3fae3a"),
                ("#6fd3ff", "#2f7de0"), ("#ffc46b", "#f08a24"), ("#ff8c8c", "#e0393e")],
    "sunset": [("#ffe07a", "#ff8a1f")] * 7,
}

def make_logo(pal, tagline, out):
    svg, w = letters_svg("WILDMAP", PALETTES[pal])
    word = render(svg, out + "_word")
    rib = render(ribbon_svg(tagline), out + "_ribbon")
    canvas = Image.new("RGBA", (max(word.width, rib.width) + 60, word.height + rib.height - 20), (0, 0, 0, 0))
    canvas.alpha_composite(word, ((canvas.width - word.width) // 2, 0))
    canvas.alpha_composite(rib, ((canvas.width - rib.width) // 2, word.height - 40))
    canvas = pixelate(canvas, 3)
    d = ImageDraw.Draw(canvas)
    sparkle(d, 40, 60, 26)
    sparkle(d, canvas.width - 50, 40, 20)
    sparkle(d, canvas.width - 30, word.height - 30, 14)
    canvas.save(out + ".png")
    return canvas

def make_icon(pal, out):
    S = 1024
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bg = Image.new("RGBA", (S, S))
    gd = ImageDraw.Draw(bg)
    for y in range(S):
        t = y / S
        top, bot = (80, 190, 255), (180, 235, 255)
        gd.line([(0, y), (S, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (255,))
    # voxel hills + road
    gd.polygon([(0, 760), (220, 640), (420, 720), (640, 600), (860, 700), (1024, 640), (1024, 1024), (0, 1024)], fill=(76, 175, 80, 255))
    gd.polygon([(0, 860), (1024, 820), (1024, 1024), (0, 1024)], fill=(56, 142, 60, 255))
    gd.polygon([(430, 1024), (520, 720), (560, 720), (650, 1024)], fill=(60, 64, 72, 255))
    for k in range(5):
        y0 = 760 + k * 55
        gd.rectangle([536, y0, 546, y0 + 25], fill=(255, 214, 64, 255))
    # clouds
    for cx, cy in [(200, 200), (800, 150)]:
        gd.rectangle([cx - 90, cy - 20, cx + 90, cy + 30], fill=(255, 255, 255, 255))
        gd.rectangle([cx - 40, cy - 55, cx + 50, cy], fill=(255, 255, 255, 255))
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=220, fill=255)
    im.paste(bg, (0, 0), mask)
    pal_cols = PALETTES[pal]
    svg1, _ = letters_svg("WILD", pal_cols[:4], size=200, tilt=True)
    svg2, _ = letters_svg("MAP", pal_cols[4:], size=200, tilt=True)
    a = render(svg1, out + "_wild")
    a = a.crop(a.getbbox())
    b = render(svg2, out + "_map")
    b = b.crop(b.getbbox())
    tw = int(S * 0.84)
    a = a.resize((tw, int(tw * a.height / a.width)))
    bw = int(tw * 0.78)
    b = b.resize((bw, int(bw * b.height / b.width)))
    im.alpha_composite(a, ((S - a.width) // 2, 110))
    im.alpha_composite(b, ((S - b.width) // 2, 110 + a.height - 10))
    im = pixelate(im, 4)
    d = ImageDraw.Draw(im)
    sparkle(d, 900, 120, 50)
    sparkle(d, 110, 560, 34)
    im.save(out + ".png")
    return im

def make_splash(logo, out):
    bg = Image.open("/tmp/splash_bg.png").convert("RGBA").resize((1920, 1080))
    # soften the top-left so the logo pops
    glow = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    gdr = ImageDraw.Draw(glow)
    gdr.ellipse([-300, -300, 1200, 620], fill=(255, 255, 255, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(80))
    bg.alpha_composite(glow)
    lw = 1080
    lg = logo.resize((lw, int(lw * logo.height / logo.width)), Image.NEAREST)
    bg.alpha_composite(lg, (50, 40))
    # Darken the bottom a little so the loading bar and copyright stay readable.
    shade = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shade)
    for y in range(760, 1080):
        sd.line([(0, y), (1920, y)], fill=(5, 10, 20, int(150 * (y - 760) / 320)))
    bg.alpha_composite(shade)
    d = ImageDraw.Draw(bg)
    font = ImageFont.truetype("/usr/share/fonts/truetype/google-fonts/Poppins-Bold.ttf", 40)
    tw = d.textlength("LOADING...", font=font)
    d.text(((1920 - tw) / 2 + 3, 843), "LOADING...", font=font, fill=(27, 35, 64))
    d.text(((1920 - tw) / 2, 840), "LOADING...", font=font, fill=(255, 255, 255))
    x0, y0, x1, y1 = 610, 900, 1310, 944
    d.rectangle([x0 - 6, y0 - 6, x1 + 6, y1 + 6], fill=(27, 35, 64))
    d.rectangle([x0, y0, x1, y1], fill=(60, 70, 90))
    seg = 22
    for k in range(int((x1 - x0) / seg * 0.65)):
        d.rectangle([x0 + 4 + k * seg, y0 + 5, x0 + k * seg + seg - 2, y1 - 5], fill=(110, 220, 90))
        d.rectangle([x0 + 4 + k * seg, y0 + 5, x0 + k * seg + seg - 2, y0 + 12], fill=(170, 245, 140))
    mark = Image.open("copyright.png").convert("RGBA")
    mw = 380
    mark = mark.resize((mw, int(mw * mark.height / mark.width)), Image.LANCZOS)
    bg.alpha_composite(mark, ((1920 - mw) // 2, 1000))
    bg.convert("RGB").save(out + ".png")

for pal in ["rainbow"]:
    logo = make_logo(pal, "OPEN WORLD  ·  CITY LIFE", f"logo_{pal}")
    make_icon(pal, f"icon_{pal}")
    make_splash(logo, f"splash_{pal}")
print("ok")
