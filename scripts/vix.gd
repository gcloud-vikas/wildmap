# Vix, Wildmap's money (VI6 Games). The coin: gold with six pips set in a V
# (the V and the six of the VI6 Games die). Drawn, not a font glyph, so it shows
# the same on every phone and computer. Amounts in text are written "250 vix".
extends RefCounted

const GOLD := Color("f2b82e")
const EDGE := Color("b7791f")
const RIM := Color("fbe08a")
const PIP := Color("7a4a0c")
# the six pips of the V, centred on the coin (units of the coin's radius)
const PIPS := [Vector2(-0.44, -0.4), Vector2(-0.31, 0.0), Vector2(-0.18, 0.4),
	Vector2(0.44, -0.4), Vector2(0.31, 0.0), Vector2(0.18, 0.4)]


# The coin with its centre at c and radius r on any CanvasItem.
static func draw_coin(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r, EDGE, true, -1.0, true)
	ci.draw_circle(c, r * 0.9, GOLD, true, -1.0, true)
	if r >= 18.0:
		ci.draw_arc(c, r * 0.8, 0.0, TAU, 40, RIM, maxf(1.0, r * 0.04), true)
	var pr := maxf(r * 0.115, 1.4)
	for p in PIPS:
		ci.draw_circle(c + p * r, pr, PIP, true, -1.0, true)


# 12500 -> "12,500"
static func amount(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
