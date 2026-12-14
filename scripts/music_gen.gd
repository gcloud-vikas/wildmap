# The Wildmap theme and its versions, composed for this game and synthesised
# in code: a whistled synth lead over A minor (Am - F - C - G), a sliding bass,
# pads and a laid-back beat. Versions: the main theme (home screen, Wildmap FM),
# a dance remix (pub, club, beach party, Island Beats) and a slow chill version
# (Sunset Chill), plus a short sting for mission complete.
extends RefCounted

const RATE := 16000

# Notes are [start beat, length in beats, midi note].
const HOOK := [
	[0, 0.5, 76], [0.5, 0.5, 79], [1, 1, 81], [2, 0.5, 79], [2.5, 0.5, 76], [3, 1, 74],
	[4, 0.5, 72], [4.5, 0.5, 74], [5, 1.5, 76], [6.5, 1.5, 69],
	[8, 0.5, 76], [8.5, 0.5, 79], [9, 1, 81], [10, 1, 84], [11, 0.5, 83], [11.5, 0.5, 81],
	[12, 1, 79], [13, 1, 76], [14, 1, 74], [15, 1, 76],
]
const BRIDGE := [
	[0, 1.5, 77], [1.5, 0.5, 76], [2, 1, 74], [3, 1, 72],
	[4, 1.5, 79], [4.5, 0.5, 77], [6, 2, 76],
	[8, 0.5, 81], [8.5, 0.5, 79], [9, 1, 77], [10, 1, 76], [11, 1, 74],
	[12, 1, 76], [13, 0.5, 79], [13.5, 0.5, 80], [14, 2, 81],
]
# One chord per bar (4 beats): root midi, minor?
const VERSE_CHORDS := [[57, true], [53, false], [48, false], [55, false]]
const BRIDGE_CHORDS := [[53, false], [55, false], [57, true], [52, false]]


static func midi_hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


static func _buf(sec: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(sec * RATE))
	return s


# A whistly synth lead with a little vibrato.
static func _lead(s: PackedFloat32Array, t0: float, dur: float, hz: float, amp: float, bright := 0.35) -> void:
	var a := int(t0 * RATE)
	var n := int(dur * RATE)
	var ph := 0.0
	for k in n:
		var i := a + k
		if i >= s.size():
			return
		var t := float(k) / RATE
		var vib := 1.0 + 0.006 * sin(TAU * 5.5 * t) * minf(1.0, t * 3.0)
		ph += hz * vib / RATE
		var x := sin(TAU * ph)
		var v := x + bright * sin(TAU * ph * 2.0) * 0.5 + bright * signf(x) * 0.15
		var env := minf(1.0, t / 0.02) * minf(1.0, (dur - t) / 0.06) * (0.85 + 0.15 * exp(-t * 6.0))
		s[i] += v * env * amp


static func _bass(s: PackedFloat32Array, t0: float, dur: float, hz: float, amp: float) -> void:
	var a := int(t0 * RATE)
	var n := int(dur * RATE)
	var ph := 0.0
	for k in n:
		var i := a + k
		if i >= s.size():
			return
		var t := float(k) / RATE
		ph += hz / RATE
		var saw := 2.0 * fmod(ph, 1.0) - 1.0
		var v := sin(TAU * ph) * 0.8 + saw * 0.25
		var env := minf(1.0, t / 0.01) * minf(1.0, (dur - t) / 0.03) * (0.6 + 0.4 * exp(-t * 4.0))
		s[i] += v * env * amp


static func _pad(s: PackedFloat32Array, t0: float, dur: float, notes: Array, amp: float) -> void:
	var a := int(t0 * RATE)
	var n := int(dur * RATE)
	for m in notes:
		var hz := midi_hz(m)
		for k in n:
			var i := a + k
			if i >= s.size():
				break
			var t := float(k) / RATE
			var env := minf(1.0, t / 0.25) * minf(1.0, (dur - t) / 0.3)
			s[i] += (sin(TAU * hz * t) + 0.3 * sin(TAU * hz * 2.003 * t)) * env * amp


static func _kick(s: PackedFloat32Array, t0: float, amp: float) -> void:
	var a := int(t0 * RATE)
	for k in int(0.3 * RATE):
		if a + k >= s.size():
			return
		var t := float(k) / RATE
		s[a + k] += sin(TAU * (45.0 * t + 120.0 * (1.0 - exp(-t * 30.0)) / 30.0)) * exp(-t * 10.0) * amp


static func _snare(s: PackedFloat32Array, t0: float, amp: float, r: RandomNumberGenerator) -> void:
	var a := int(t0 * RATE)
	var lp := 0.0
	for k in int(0.22 * RATE):
		if a + k >= s.size():
			return
		var t := float(k) / RATE
		var nz := r.randf_range(-1, 1)
		lp += (nz - lp) * 0.6
		s[a + k] += (lp * exp(-t * 18.0) + sin(TAU * 190.0 * t) * exp(-t * 30.0) * 0.5) * amp


static func _hat(s: PackedFloat32Array, t0: float, amp: float, r: RandomNumberGenerator) -> void:
	var a := int(t0 * RATE)
	var prev := 0.0
	for k in int(0.05 * RATE):
		if a + k >= s.size():
			return
		var t := float(k) / RATE
		var nz := r.randf_range(-1, 1)
		s[a + k] += (nz - prev) * 0.5 * exp(-t * 80.0) * amp
		prev = nz


static func _chord_notes(root: int, minor: bool, octave := 0) -> Array:
	return [root + 12 * octave, root + (3 if minor else 4) + 12 * octave, root + 7 + 12 * octave]


# style: "theme", "dance", "chill"
static func song(style: String) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = 66
	var bpm: float = {"theme": 100.0, "dance": 124.0, "chill": 80.0}[style]
	var beat: float = 60.0 / bpm
	# Form: intro (verse chords, no lead) + A + A' + B + A, each 4 bars x2 = 8 bars.
	var sections := ["intro", "A", "A", "B", "A"]
	if style == "chill":
		sections = ["intro", "A", "B", "A"]
	var bars := sections.size() * 4
	var s := _buf(bars * 4 * beat + 1.0)
	var lead_amp: float = {"theme": 0.22, "dance": 0.18, "chill": 0.16}[style]
	var shift: int = {"theme": 0, "dance": 0, "chill": -12}[style]
	for si in sections.size():
		var sec: String = sections[si]
		var t_sec := si * 16 * beat
		var chords: Array = BRIDGE_CHORDS if sec == "B" else VERSE_CHORDS
		for bar in 4:
			var ch: Array = chords[bar]
			var tb := t_sec + bar * 4 * beat
			# Pads.
			_pad(s, tb, 4 * beat, _chord_notes(ch[0], ch[1], 1), 0.035 if style != "chill" else 0.05)
			# Bass.
			var root := midi_hz(ch[0] - 12)
			if style == "dance":
				for e in 8:
					_bass(s, tb + e * beat * 0.5 + beat * 0.25, beat * 0.22, root * (2.0 if e % 2 == 1 else 1.0), 0.28)
			elif style == "chill":
				_bass(s, tb, beat * 1.8, root, 0.25)
				_bass(s, tb + beat * 2.5, beat * 1.2, root * 1.5, 0.2)
			else:
				_bass(s, tb, beat * 0.9, root, 0.3)
				_bass(s, tb + beat * 1.5, beat * 0.4, root, 0.24)
				_bass(s, tb + beat * 2, beat * 0.9, root * 1.5, 0.26)
				_bass(s, tb + beat * 3.5, beat * 0.4, root * 2.0, 0.2)
			# Drums.
			for b in 4:
				var tt := tb + b * beat
				if style == "dance":
					_kick(s, tt, 0.6)
					if b % 2 == 1:
						_snare(s, tt, 0.2, r)
					_hat(s, tt + beat * 0.5, 0.35, r)
				elif style == "chill":
					if b == 0:
						_kick(s, tt, 0.4)
					if b == 2:
						_snare(s, tt, 0.15, r)
					_hat(s, tt + beat * 0.5, 0.15, r)
				else:
					if b == 0 or (b == 2 and bar % 2 == 1):
						_kick(s, tt, 0.55)
					if b == 2 and bar % 2 == 0:
						_kick(s, tt + beat * 0.5, 0.4)
					if b % 2 == 1:
						_snare(s, tt, 0.18, r)
					_hat(s, tt, 0.2, r)
					_hat(s, tt + beat * 0.5, 0.28, r)
		# Lead.
		if sec == "intro":
			continue
		var mel: Array = BRIDGE if sec == "B" else HOOK
		for nt in mel:
			var m: float = nt[2] + shift
			if sec == "A" and si >= 2 and style == "theme" and nt[0] >= 8:
				m += 0
			_lead(s, t_sec + float(nt[0]) * beat, float(nt[1]) * beat * 0.95, midi_hz(m), lead_amp, 0.5 if style == "dance" else 0.3)
			# Echo for the chill version.
			if style == "chill":
				_lead(s, t_sec + (float(nt[0]) + 0.75) * beat, float(nt[1]) * beat * 0.8, midi_hz(m), lead_amp * 0.3, 0.2)
	# Gentle limiter.
	for i in s.size():
		s[i] = tanh(s[i] * 1.2) * 0.85
	return s


# Four seconds of the hook for mission complete.
static func sting() -> PackedFloat32Array:
	var beat := 60.0 / 120.0
	var s := _buf(4.0)
	var r := RandomNumberGenerator.new()
	for nt in HOOK.slice(0, 6):
		_lead(s, float(nt[0]) * beat, float(nt[1]) * beat * 0.95, midi_hz(nt[2]), 0.25, 0.4)
	_pad(s, 0.0, 3.6, _chord_notes(57, true, 1), 0.05)
	_bass(s, 0.0, 1.5, midi_hz(45), 0.3)
	_kick(s, 0.0, 0.5)
	_snare(s, beat * 2.0, 0.2, r)
	for i in s.size():
		s[i] = tanh(s[i] * 1.2) * 0.85
	return s
