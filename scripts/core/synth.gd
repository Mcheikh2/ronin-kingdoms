class_name KSynth
extends RefCounted
## All sound of the game is computed here at start-up: no recorded samples are used.
## Music: a slow tune in D dorian on a plucked string over a drone and a frame drum, 24 seconds, looping
## without a seam (the drone's frequencies complete whole cycles in the loop; the echo is applied
## circularly; every plucked note fades to silence before the loop ends).
## Effects: short clicks, thuds, scrapes, coins and bells, each fading to silence.
## tests/test_audio.gd checks peaks, DC offset, the loop seam and silent ends numerically.

const RATE := 22050
const LOOP_SECONDS := 24.0
const BEAT := 0.8
const PEAK := 0.7

## Melody: [semitones from D4, beats]. Ten bars of three beats.
const TUNE: Array = [
	[7, 1], [5, 1], [3, 1], [2, 1], [0, 2], [3, 1], [5, 1], [7, 1], [10, 2], [7, 1],
	[9, 1], [7, 1], [5, 1], [7, 3], [12, 1], [10, 1], [7, 1], [5, 1], [3, 1], [2, 1],
	[3, 1], [2, 1], [-2, 1], [0, 3],
]
const D4 := 293.66


class NoiseGen:
	var s: int = 0x1234567

	func next() -> float:
		s = (s * 1103515245 + 12345) & 0x7FFFFFFF
		return float(s) / float(0x3FFFFFFF) - 1.0


## One cycle of a plucked string's spectrum, bright or mellow, as a wavetable.
static func _table(bright: bool) -> PackedFloat32Array:
	var n := 512
	var t := PackedFloat32Array()
	t.resize(n)
	var amps := [1.0, 0.55, 0.38, 0.26, 0.18, 0.12, 0.08] if bright else [1.0, 0.3, 0.12, 0.05]
	for i in n:
		var ph := TAU * float(i) / float(n)
		var v := 0.0
		for h in amps.size():
			v += float(amps[h]) * sin(ph * float(h + 1))
		t[i] = v
	var peak := 0.0
	for v in t:
		peak = maxf(peak, absf(v))
	for i in n:
		t[i] /= peak
	return t


## Add a plucked note into buf (in place): starts at `start` samples, lasts `length` samples, and fades to
## exactly zero over its last 40 ms.
static func pluck_into(buf: PackedFloat32Array, start: int, length: int, freq: float, amp: float, decay_s: float) -> void:
	var bright := _table(true)
	var mellow := _table(false)
	var n := bright.size()
	var phase := 0.0
	var inc := freq * float(n) / float(RATE)
	var env := 1.0
	var k := exp(-1.0 / (decay_s * float(RATE)))
	var attack := int(0.006 * RATE)
	var release := int(0.04 * RATE)
	for i in length:
		var j := start + i
		if j >= buf.size():
			break
		var ip := int(phase)
		var fr := phase - float(ip)
		var b := lerpf(bright[ip % n], bright[(ip + 1) % n], fr)
		var m := lerpf(mellow[ip % n], mellow[(ip + 1) % n], fr)
		var mix := clampf(env * 1.4 - 0.2, 0.0, 1.0)
		var a := 1.0 if i >= attack else float(i) / float(attack)
		var r := 1.0 if i < length - release else float(length - i) / float(release)
		buf[j] += (m + (b - m) * mix) * env * a * r * amp
		env *= k
		phase = fmod(phase + inc, float(n))


static func music() -> PackedFloat32Array:
	var total := int(LOOP_SECONDS * RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	# Drone on D2 and A2, tuned so both complete whole cycles in the loop (D2 = 1761 / 24 Hz).
	var d2 := 1761.0 / LOOP_SECONDS
	var a2 := 110.0
	for i in total:
		var t := float(i) / float(RATE)
		var trem := 0.85 + 0.15 * sin(TAU * t * 4.0 / LOOP_SECONDS)
		var v := sin(TAU * d2 * t) + 0.35 * sin(TAU * d2 * 2.0 * t) + 0.6 * sin(TAU * a2 * t) + 0.15 * sin(TAU * a2 * 3.0 * t)
		buf[i] = v * 0.055 * trem
	# The tune.
	var beat := 0.0
	for note: Array in TUNE:
		var semis := int(note[0])
		var beats := float(note[1])
		var start := int(beat * BEAT * RATE)
		var length := int(beats * BEAT * RATE) - 40
		pluck_into(buf, start, length, D4 * pow(2.0, float(semis) / 12.0), 0.32, 0.55 + 0.25 * beats)
		# A lower voice on the first beat of each bar.
		if int(beat) % 3 == 0:
			pluck_into(buf, start, int(3.0 * BEAT * RATE) - 40, D4 * 0.5 * pow(2.0, float([0, 7, 3, 5][int(beat / 3.0) % 4]) / 12.0), 0.16, 1.1)
		beat += beats
	# Frame drum on each bar.
	for bar in 10:
		_thump_into(buf, int(float(bar) * 3.0 * BEAT * RATE), 0.16)
		_thump_into(buf, int((float(bar) * 3.0 + 2.0) * BEAT * RATE), 0.07)
	_circular_echo(buf, int(0.36 * RATE), 0.22, 2)
	_remove_dc(buf)
	_normalize(buf, PEAK)
	return buf


static func _thump_into(buf: PackedFloat32Array, start: int, amp: float) -> void:
	var length := int(0.22 * RATE)
	var phase := 0.0
	for i in length:
		var j := start + i
		if j >= buf.size():
			break
		var t := float(i) / float(RATE)
		var f := 55.0 + 70.0 * exp(-t * 30.0)
		phase += TAU * f / float(RATE)
		var env := exp(-t * 16.0) * (1.0 - float(i) / float(length))
		buf[j] += sin(phase) * env * amp


static func _circular_echo(buf: PackedFloat32Array, delay: int, gain: float, passes: int) -> void:
	var n := buf.size()
	var dry := buf.duplicate()
	var wet := PackedFloat32Array()
	wet.resize(n)
	for p in passes:
		for i in n:
			wet[i] = dry[i] + gain * wet[(i - delay + n) % n]
	for i in n:
		buf[i] = wet[i]


static func _remove_dc(buf: PackedFloat32Array) -> void:
	var s := 0.0
	for v in buf:
		s += v
	var mean := s / maxf(1.0, float(buf.size()))
	for i in buf.size():
		buf[i] -= mean


static func _normalize(buf: PackedFloat32Array, peak: float) -> void:
	var m := 0.0
	for v in buf:
		m = maxf(m, absf(v))
	if m <= 0.0:
		return
	var g := peak / m
	for i in buf.size():
		buf[i] *= g


## Fade the last `ms` milliseconds to zero (and the first 2 ms in) so an effect never clicks.
static func _edges(buf: PackedFloat32Array, ms: float) -> void:
	var n := buf.size()
	var r := mini(n, int(ms * 0.001 * RATE))
	for i in r:
		buf[n - 1 - i] *= float(i) / float(r)
	var a := mini(n, int(0.002 * RATE))
	for i in a:
		buf[i] *= float(i) / float(a)


static func _blank(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


static func effect(name: String) -> PackedFloat32Array:
	var nz := NoiseGen.new()
	var buf := PackedFloat32Array()
	match name:
		"click":
			buf = _blank(0.07)
			for i in buf.size():
				var t := float(i) / float(RATE)
				buf[i] = (nz.next() * 0.5 + sin(TAU * 1400.0 * t)) * exp(-t * 90.0)
		"place":
			buf = _blank(0.42)
			var ph := 0.0
			for i in buf.size():
				var t := float(i) / float(RATE)
				ph += TAU * (60.0 + 90.0 * exp(-t * 18.0)) / float(RATE)
				buf[i] = sin(ph) * exp(-t * 9.0) + 0.45 * sin(TAU * 420.0 * t) * exp(-t * 40.0) + nz.next() * 0.25 * exp(-t * 50.0)
		"road":
			buf = _blank(0.3)
			var lp := 0.0
			for i in buf.size():
				var t := float(i) / float(RATE)
				lp += (nz.next() - lp) * 0.18
				buf[i] = lp * minf(1.0, t * 40.0) * exp(-t * 9.0) * 2.5
		"coin":
			buf = _blank(0.7)
			for i in buf.size():
				var t := float(i) / float(RATE)
				var v := 0.6 * sin(TAU * 1318.5 * t) + 0.4 * sin(TAU * 1975.5 * t)
				var t2 := t - 0.09
				if t2 > 0.0:
					v += (0.5 * sin(TAU * 1568.0 * t2) + 0.3 * sin(TAU * 2349.3 * t2)) * exp(-t2 * 9.0)
				buf[i] = v * exp(-t * 7.0)
		"bell":
			buf = _blank(1.8)
			var parts := [[0.5, 0.5, 1.6], [1.0, 1.0, 2.2], [1.19, 0.6, 3.0], [1.5, 0.45, 3.4], [2.0, 0.35, 4.0], [2.74, 0.2, 5.5]]
			for i in buf.size():
				var t := float(i) / float(RATE)
				var v := 0.0
				for p: Array in parts:
					v += float(p[1]) * sin(TAU * 392.0 * float(p[0]) * t) * exp(-t * float(p[2]))
				buf[i] = v
		"demolish":
			buf = _blank(0.55)
			var lp := 0.0
			for i in buf.size():
				var t := float(i) / float(RATE)
				lp += (nz.next() - lp) * 0.35
				buf[i] = lp * exp(-t * 7.0) * 1.8 + sin(TAU * 70.0 * t) * exp(-t * 10.0) * 0.6
		"charter":
			buf = _blank(1.6)
			pluck_into(buf, 0, int(0.5 * RATE), D4, 0.5, 0.5)
			pluck_into(buf, int(0.22 * RATE), int(0.6 * RATE), D4 * 1.4983, 0.5, 0.5)
			pluck_into(buf, int(0.44 * RATE), int(1.1 * RATE), D4 * 2.0, 0.55, 0.7)
		"error":
			buf = _blank(0.24)
			for i in buf.size():
				var t := float(i) / float(RATE)
				var t2 := t - 0.11
				var v := sin(TAU * 180.0 * t) * exp(-t * 45.0)
				if t2 > 0.0:
					v += sin(TAU * 150.0 * t2) * exp(-t2 * 45.0)
				buf[i] = v
		"page":
			buf = _blank(0.2)
			var lp := 0.0
			for i in buf.size():
				var t := float(i) / float(RATE)
				lp += (nz.next() - lp) * 0.5
				buf[i] = lp * sin(PI * t / 0.2) * 0.8
		_:
			buf = _blank(0.05)
	_remove_dc(buf)
	_edges(buf, 12.0)
	_normalize(buf, 0.6)
	return buf


const EFFECTS: PackedStringArray = ["click", "place", "road", "coin", "bell", "demolish", "charter", "error", "page"]


## 16-bit PCM stream, looping when asked.
static func to_stream(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(round(clampf(samples[i], -1.0, 1.0) * 32767.0))
		bytes.encode_s16(i * 2, v)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = samples.size()
	return s


## Loudness and health figures of a buffer: peak, RMS in dBFS, DC offset, largest step between samples.
static func measure(buf: PackedFloat32Array) -> Dictionary:
	var peak := 0.0
	var sum := 0.0
	var sq := 0.0
	var step := 0.0
	for i in buf.size():
		var v := buf[i]
		peak = maxf(peak, absf(v))
		sum += v
		sq += v * v
		if i > 0:
			step = maxf(step, absf(v - buf[i - 1]))
	var n := maxf(1.0, float(buf.size()))
	var rms := sqrt(sq / n)
	return {"peak": peak, "rms_dbfs": 20.0 * log(maxf(rms, 1e-9)) / log(10.0), "dc": sum / n, "max_step": step}
