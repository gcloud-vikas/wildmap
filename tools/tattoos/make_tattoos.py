#!/usr/bin/env python3
"""Draws the tattoo designs for the Ink Studio as white line art on a
transparent background (the game tints them with the ink colour).

    python3 tools/tattoos/make_tattoos.py      # writes tattoos/<id>.png

Needs: pip install cairocffi
"""
import math
import os
import cairocffi as cairo

S = 256
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "tattoos")


def canvas():
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
    c = cairo.Context(surf)
    c.set_source_rgba(1, 1, 1, 1)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_width(9)
    return surf, c


def star_path(c, cx, cy, r1, r2, n=5, rot=-math.pi / 2):
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = rot + i * math.pi / n
        x, y = cx + r * math.cos(a), cy + r * math.sin(a)
        c.line_to(x, y) if i else c.move_to(x, y)
    c.close_path()


def heart_path(c, cx, cy, s):
    c.move_to(cx, cy + s * 0.9)
    c.curve_to(cx - s * 1.6, cy - s * 0.1, cx - s * 0.7, cy - s * 1.3, cx, cy - s * 0.45)
    c.curve_to(cx + s * 0.7, cy - s * 1.3, cx + s * 1.6, cy - s * 0.1, cx, cy + s * 0.9)
    c.close_path()


def d_rose(c):
    for k in range(5):
        a = k * 2 * math.pi / 5
        c.arc(128 + 34 * math.cos(a), 104 + 34 * math.sin(a), 30, 0, 2 * math.pi)
        c.new_sub_path()
    c.stroke()
    c.arc(128, 104, 16, 0.3, 5.5)
    c.stroke()
    c.move_to(128, 140); c.curve_to(120, 180, 136, 205, 128, 245); c.stroke()
    c.move_to(127, 190); c.curve_to(100, 175, 85, 190, 80, 200); c.curve_to(100, 205, 115, 200, 127, 190); c.fill()


def d_heart(c):
    heart_path(c, 128, 130, 70); c.stroke()
    heart_path(c, 128, 130, 40); c.fill()


def d_star(c):
    star_path(c, 128, 132, 105, 42); c.stroke()
    star_path(c, 128, 132, 50, 20); c.fill()


def d_anchor(c):
    c.arc(128, 45, 18, 0, 2 * math.pi); c.stroke()
    c.move_to(128, 63); c.line_to(128, 225); c.stroke()
    c.move_to(88, 95); c.line_to(168, 95); c.stroke()
    c.arc(128, 160, 70, 0.15 * math.pi, 0.85 * math.pi); c.stroke()
    for sx in (-1, 1):
        x = 128 + sx * 67 * math.cos(0.15 * math.pi)
        y = 160 + 70 * math.sin(0.15 * math.pi)
        c.move_to(x, y); c.line_to(x + sx * 14, y - 22); c.line_to(x - sx * 10, y - 18); c.close_path(); c.fill()


def d_butterfly(c):
    for sx in (-1, 1):
        c.save(); c.translate(128, 128); c.scale(sx, 1)
        c.move_to(4, -10); c.curve_to(40, -110, 125, -80, 100, -20); c.curve_to(90, 5, 40, 5, 4, -5); c.stroke()
        c.move_to(4, 6); c.curve_to(70, 10, 95, 75, 50, 85); c.curve_to(20, 90, 8, 40, 4, 12); c.stroke()
        c.arc(55, -45, 12, 0, 2 * math.pi); c.fill()
        c.restore()
    c.move_to(128, 85); c.line_to(128, 200); c.stroke()
    c.move_to(128, 88); c.curve_to(118, 60, 105, 50, 98, 45); c.stroke()
    c.move_to(128, 88); c.curve_to(138, 60, 151, 50, 158, 45); c.stroke()


def d_moon(c):
    c.arc(112, 128, 90, 0, 2 * math.pi); c.fill()
    c.set_operator(cairo.OPERATOR_CLEAR)
    c.arc(152, 104, 80, 0, 2 * math.pi); c.fill()
    c.set_operator(cairo.OPERATOR_OVER)
    for (x, y, r) in [(200, 60, 18), (215, 150, 11), (170, 200, 13)]:
        star_path(c, x, y, r, r * 0.4); c.fill()


def d_tribal(c):
    c.set_line_width(14)
    for k in range(3):
        y = 60 + k * 68
        c.move_to(20, y + 30); c.curve_to(70, y - 20, 110, y + 40, 128, y)
        c.curve_to(146, y + 40, 186, y - 20, 236, y + 30); c.stroke()
    c.set_line_width(9)
    for x in (40, 128, 216):
        c.move_to(x, 30); c.line_to(x + 12, 10); c.stroke()


def d_infinity(c):
    c.set_line_width(14)
    c.move_to(128, 128)
    c.curve_to(170, 60, 245, 80, 240, 128); c.curve_to(245, 176, 170, 196, 128, 128)
    c.curve_to(86, 60, 11, 80, 16, 128); c.curve_to(11, 176, 86, 196, 128, 128)
    c.stroke()


def d_lotus(c):
    for a in (-60, -30, 0, 30, 60):
        c.save(); c.translate(128, 190); c.rotate(math.radians(a))
        c.move_to(0, 0); c.curve_to(-30, -50, -18, -110, 0, -140); c.curve_to(18, -110, 30, -50, 0, 0); c.stroke()
        c.restore()
    c.move_to(30, 205); c.curve_to(80, 195, 176, 195, 226, 205); c.stroke()


def d_feather(c):
    c.save(); c.translate(128, 128); c.rotate(math.radians(35))
    # vane outline and shaft
    c.move_to(0, 120); c.line_to(0, -118); c.stroke()
    c.move_to(0, 70)
    c.curve_to(-55, 30, -50, -80, 0, -118); c.curve_to(50, -80, 55, 30, 0, 70)
    c.stroke()
    c.set_line_width(4)
    for k in range(8):
        y = 50 - k * 20
        w = 40 * math.sin(math.pi * (k + 1) / 9)
        c.move_to(0, y); c.line_to(-w, y - 12); c.move_to(0, y); c.line_to(w, y - 12)
    c.stroke()
    c.restore()


def d_wave(c):
    c.set_line_width(11)
    c.move_to(20, 180); c.curve_to(60, 60, 170, 40, 200, 110); c.curve_to(215, 150, 175, 165, 160, 140)
    c.curve_to(150, 120, 175, 105, 185, 120); c.stroke()
    for k in range(3):
        y = 200 + k * 16
        c.move_to(20, y); c.curve_to(70, y - 14, 120, y + 14, 236, y - 6); c.stroke()


def d_paw(c):
    c.save(); c.translate(128, 160); c.scale(1.2, 1.0); c.arc(0, 0, 45, 0, 2 * math.pi); c.restore(); c.fill()
    for (x, y) in [(62, 95), (104, 62), (152, 62), (194, 95)]:
        c.arc(x, y, 22, 0, 2 * math.pi); c.fill()


def d_compass(c):
    c.arc(128, 128, 100, 0, 2 * math.pi); c.stroke()
    c.arc(128, 128, 86, 0, 2 * math.pi); c.set_line_width(4); c.stroke(); c.set_line_width(9)
    star_path(c, 128, 128, 80, 16, 4, -math.pi / 2); c.stroke()
    star_path(c, 128, 128, 50, 12, 4, -math.pi / 4); c.fill()


def d_lightning(c):
    c.move_to(150, 15); c.line_to(70, 140); c.line_to(122, 140); c.line_to(95, 245)
    c.line_to(190, 105); c.line_to(135, 105); c.line_to(170, 15); c.close_path(); c.stroke()


def d_sun(c):
    c.arc(128, 128, 48, 0, 2 * math.pi); c.stroke()
    c.arc(128, 128, 22, 0, 2 * math.pi); c.fill()
    for k in range(12):
        a = k * math.pi / 6
        r1, r2 = 66, (112 if k % 2 == 0 else 92)
        c.move_to(128 + r1 * math.cos(a), 128 + r1 * math.sin(a)); c.line_to(128 + r2 * math.cos(a), 128 + r2 * math.sin(a)); c.stroke()


def d_music(c):
    c.set_line_width(11)
    c.move_to(95, 190); c.line_to(95, 50); c.line_to(200, 30); c.line_to(200, 170); c.stroke()
    c.move_to(95, 80); c.line_to(200, 60); c.stroke()
    for (x, y) in [(72, 192), (177, 172)]:
        c.save(); c.translate(x, y); c.rotate(-0.4); c.scale(1.4, 1); c.arc(0, 0, 20, 0, 2 * math.pi); c.restore(); c.fill()


def d_crown(c):
    c.move_to(30, 190); c.line_to(40, 70); c.line_to(85, 130); c.line_to(128, 45); c.line_to(171, 130)
    c.line_to(216, 70); c.line_to(226, 190); c.close_path(); c.stroke()
    c.move_to(30, 220); c.line_to(226, 220); c.stroke()
    for x in (40, 128, 216):
        c.arc(x, 60 if x != 128 else 35, 11, 0, 2 * math.pi); c.fill()


def d_dice(c):
    # a die showing six (a nod to VI Games)
    r = 26
    c.move_to(40 + r, 40); c.line_to(216 - r, 40); c.arc(216 - r, 40 + r, r, -math.pi / 2, 0)
    c.line_to(216, 216 - r); c.arc(216 - r, 216 - r, r, 0, math.pi / 2)
    c.line_to(40 + r, 216); c.arc(40 + r, 216 - r, r, math.pi / 2, math.pi)
    c.line_to(40, 40 + r); c.arc(40 + r, 40 + r, r, math.pi, 1.5 * math.pi); c.close_path(); c.stroke()
    for x in (88, 168):
        for y in (85, 128, 171):
            c.arc(x, y, 15, 0, 2 * math.pi); c.fill()


def d_script(c):
    # "Love" in flowing letters
    c.select_font_face("serif", cairo.FONT_SLANT_ITALIC, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(110)
    ext = c.text_extents("Love")
    c.move_to(128 - ext[2] / 2 - ext[0], 150)
    c.show_text("Love")
    c.move_to(30, 185); c.curve_to(90, 215, 170, 165, 230, 190); c.set_line_width(6); c.stroke()


DESIGNS = [
    ("rose", d_rose), ("heart", d_heart), ("star", d_star), ("anchor", d_anchor),
    ("butterfly", d_butterfly), ("moon", d_moon), ("tribal", d_tribal), ("infinity", d_infinity),
    ("lotus", d_lotus), ("feather", d_feather), ("wave", d_wave), ("paw", d_paw),
    ("compass", d_compass), ("lightning", d_lightning), ("sun", d_sun), ("music", d_music),
    ("crown", d_crown), ("dice", d_dice), ("script", d_script),
]


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in DESIGNS:
        surf, c = canvas()
        fn(c)
        surf.write_to_png(os.path.join(OUT, name + ".png"))
    print("wrote %d designs to %s" % (len(DESIGNS), os.path.normpath(OUT)))
