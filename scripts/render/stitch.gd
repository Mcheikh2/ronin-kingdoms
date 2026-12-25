class_name KStitch
extends RefCounted
## Embroidery drawn in code: running stitches, back stitches, cross stitches and satin fills, as calls on a
## CanvasItem inside its _draw(). Every motif of the valley and every border of the interface is made
## from these few stitches, so the whole screen reads as one piece of needlework.


## A running stitch: dashes along a line, with gaps, the thread catching the light in the middle.
static func running(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float = 1.5,
		stitch: float = 5.0, gap: float = 3.0, phase: float = 0.0) -> void:
	var length := a.distance_to(b)
	if length < 0.5:
		return
	var dir := (b - a) / length
	var t := fposmod(phase, stitch + gap) - (stitch + gap)
	while t < length:
		var s0 := maxf(t, 0.0)
		var s1 := minf(t + stitch, length)
		if s1 > s0 + 0.3:
			ci.draw_line(a + dir * s0, a + dir * s1, col, width, true)
		t += stitch + gap


## The dashes of running(), appended to `out` as segment pairs instead of drawn, so that every stitch of one
## colour can go to the screen as a single draw_multiline command.
static func running_segments(out: PackedVector2Array, a: Vector2, b: Vector2, stitch: float = 5.0, gap: float = 3.0,
		phase: float = 0.0) -> void:
	var length := a.distance_to(b)
	if length < 0.5:
		return
	var dir := (b - a) / length
	var t := fposmod(phase, stitch + gap) - (stitch + gap)
	while t < length:
		var s0 := maxf(t, 0.0)
		var s1 := minf(t + stitch, length)
		if s1 > s0 + 0.3:
			out.append(a + dir * s0)
			out.append(a + dir * s1)
		t += stitch + gap


## The running-stitch frame of frame(), as segment pairs.
static func frame_segments(out: PackedVector2Array, r: Rect2, inset: float = 3.0, stitch: float = 5.0, gap: float = 3.0) -> void:
	var q := r.grow(-inset)
	running_segments(out, q.position, Vector2(q.end.x, q.position.y), stitch, gap)
	running_segments(out, Vector2(q.end.x, q.position.y), q.end, stitch, gap)
	running_segments(out, q.end, Vector2(q.position.x, q.end.y), stitch, gap)
	running_segments(out, Vector2(q.position.x, q.end.y), q.position, stitch, gap)


## The threads of satin_rect() as segment pairs: `threads` gets the long threads, `lights` the catches of light.
static func satin_segments(threads: PackedVector2Array, lights: PackedVector2Array, r: Rect2, angle: float = 0.0,
		spacing: float = 2.2) -> void:
	var c := r.get_center()
	var dir := Vector2(cos(angle), sin(angle))
	var nrm := Vector2(-dir.y, dir.x)
	var half := r.size.length() * 0.5
	var k := -half
	while k <= half:
		var p := c + nrm * k
		var seg := _clip_line(p - dir * half, p + dir * half, r)
		if seg.size() == 2:
			threads.append(seg[0])
			threads.append(seg[1])
			var mid := (seg[0] + seg[1]) * 0.5
			var q := (seg[1] - seg[0]) * 0.18
			lights.append(mid - q)
			lights.append(mid + q)
		k += spacing


## A running-stitch frame of axis-aligned dashes drawn as rectangles (rectangles batch; lines do not).
static func frame_rects(ci: CanvasItem, r: Rect2, col: Color, inset: float = 3.0, width: float = 1.4,
		stitch: float = 5.0, gap: float = 3.0) -> void:
	var q := r.grow(-inset)
	var h := width * 0.5
	var t := 0.0
	while t < q.size.x:
		var s := minf(stitch, q.size.x - t)
		ci.draw_rect(Rect2(q.position.x + t, q.position.y - h, s, width), col)
		ci.draw_rect(Rect2(q.end.x - t - s, q.end.y - h, s, width), col)
		t += stitch + gap
	t = 0.0
	while t < q.size.y:
		var s := minf(stitch, q.size.y - t)
		ci.draw_rect(Rect2(q.end.x - h, q.position.y + t, width, s), col)
		ci.draw_rect(Rect2(q.position.x - h, q.end.y - t - s, width, s), col)
		t += stitch + gap


## A back stitch: a continuous line made of overlapping stitches (slight joints every few pixels).
static func back(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float = 1.5, stitch: float = 6.0) -> void:
	var length := a.distance_to(b)
	if length < 0.5:
		return
	var dir := (b - a) / length
	var n := maxi(1, int(ceil(length / stitch)))
	var step := length / float(n)
	var dark := col.darkened(0.25)
	for k in n:
		var p0 := a + dir * (step * float(k))
		var p1 := a + dir * (step * float(k + 1))
		ci.draw_line(p0, p1, col, width, true)
		ci.draw_circle(p1, width * 0.45, dark)


## A running-stitch outline around a polygon.
static func outline(ci: CanvasItem, pts: PackedVector2Array, col: Color, width: float = 1.5,
		stitch: float = 5.0, gap: float = 3.0) -> void:
	var n := pts.size()
	for i in n:
		running(ci, pts[i], pts[(i + 1) % n], col, width, stitch, gap)


## A cross stitch centred on p with arm length r.
static func cross(ci: CanvasItem, p: Vector2, r: float, col: Color, width: float = 1.4) -> void:
	ci.draw_line(p + Vector2(-r, -r), p + Vector2(r, r), col, width, true)
	ci.draw_line(p + Vector2(-r, r), p + Vector2(r, -r), col.lightened(0.12), width, true)


## A French knot: a small raised dot with a light catch.
static func knot(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(p, r, col)
	ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.4, col.lightened(0.25))


## Satin stitch fill of a rectangle: parallel threads at `angle` (radians), each thread shaded so it
## catches the light along its middle. `spacing` is the distance between threads.
static func satin_rect(ci: CanvasItem, r: Rect2, col: Color, angle: float = 0.0, spacing: float = 2.2,
		width: float = 1.6) -> void:
	ci.draw_rect(r, col.darkened(0.12))
	var c := r.get_center()
	var dir := Vector2(cos(angle), sin(angle))
	var nrm := Vector2(-dir.y, dir.x)
	var half := r.size.length() * 0.5
	var k := -half
	var light := col.lightened(0.10)
	while k <= half:
		var p := c + nrm * k
		var seg := _clip_line(p - dir * half, p + dir * half, r)
		if seg.size() == 2:
			ci.draw_line(seg[0], seg[1], col, width, true)
			var mid := (seg[0] + seg[1]) * 0.5
			var q := (seg[1] - seg[0]) * 0.18
			ci.draw_line(mid - q, mid + q, light, width * 0.6, true)
		k += spacing


## Satin fill of a convex polygon (scanlines clipped by the polygon).
static func satin_poly(ci: CanvasItem, pts: PackedVector2Array, col: Color, spacing: float = 2.2, width: float = 1.6) -> void:
	ci.draw_colored_polygon(pts, col.darkened(0.12))
	var top := INF
	var bottom := -INF
	for p in pts:
		top = minf(top, p.y)
		bottom = maxf(bottom, p.y)
	var light := col.lightened(0.10)
	var y := top + spacing * 0.5
	while y < bottom:
		var xs: Array[float] = []
		var n := pts.size()
		for i in n:
			var a := pts[i]
			var b := pts[(i + 1) % n]
			if (a.y <= y and b.y > y) or (b.y <= y and a.y > y):
				xs.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		if xs.size() >= 2:
			xs.sort()
			var x0: float = xs[0]
			var x1: float = xs[xs.size() - 1]
			ci.draw_line(Vector2(x0, y), Vector2(x1, y), col, width, true)
			var m := (x0 + x1) * 0.5
			var q := (x1 - x0) * 0.18
			ci.draw_line(Vector2(m - q, y), Vector2(m + q, y), light, width * 0.6, true)
		y += spacing


## A stitched frame inside a rectangle: a running stitch inset from the edge.
static func frame(ci: CanvasItem, r: Rect2, col: Color, inset: float = 3.0, width: float = 1.4,
		stitch: float = 5.0, gap: float = 3.0) -> void:
	var q := r.grow(-inset)
	var pts := PackedVector2Array([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)])
	outline(ci, pts, col, width, stitch, gap)


static func _clip_line(a: Vector2, b: Vector2, r: Rect2) -> PackedVector2Array:
	# Liang-Barsky clipping of segment a-b to rectangle r.
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [a.x - r.position.x, r.end.x - a.x, a.y - r.position.y, r.end.y - a.y]
	for i in 4:
		var pi: float = p[i]
		var qi: float = q[i]
		if absf(pi) < 1e-6:
			if qi < 0.0:
				return PackedVector2Array()
		else:
			var t := qi / pi
			if pi < 0.0:
				t0 = maxf(t0, t)
			else:
				t1 = minf(t1, t)
	if t0 > t1:
		return PackedVector2Array()
	return PackedVector2Array([a + d * t0, a + d * t1])
