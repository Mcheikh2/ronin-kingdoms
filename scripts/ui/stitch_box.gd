class_name KStitchBox
extends StyleBox
## A linen label sewn onto the screen: a flat linen fill, a folded edge, a running stitch inset from the
## border and a soft shadow underneath. Every panel, button and field of the interface is one of these.

var fill := KPal.LINEN
var edge := KPal.WALNUT
var thread := KPal.MADDER
var shadow := KPal.with_alpha(KPal.WALNUT_DARK, 0.35)
var shadow_offset := Vector2(2.0, 3.0)
var inset := 4.0
var stitch := 5.0
var gap := 3.0
var thread_width := 1.4
var edge_width := 1.2
var weave := true
var only_line := false   ## a separator: one running stitch across the middle


func _init(f: Color = KPal.LINEN, t: Color = KPal.MADDER, margin: float = 10.0) -> void:
	fill = f
	thread = t
	content_margin_left = margin
	content_margin_right = margin
	content_margin_top = margin * 0.7
	content_margin_bottom = margin * 0.7


func _draw(ci: RID, rect: Rect2) -> void:
	# Everything here is an axis-aligned rectangle: rectangles batch together on the GPU, where each
	# antialiased line would be a draw call of its own.
	var rs := RenderingServer
	if only_line:
		_running(ci, Vector2(rect.position.x, rect.get_center().y), Vector2(rect.end.x, rect.get_center().y))
		return
	if shadow.a > 0.0:
		rs.canvas_item_add_rect(ci, Rect2(rect.position + shadow_offset, rect.size), shadow)
	rs.canvas_item_add_rect(ci, rect, fill)
	if weave and rect.size.y > 30.0:
		var line := fill.darkened(0.035)
		var y := rect.position.y + 3.0
		while y < rect.end.y - 1.0:
			rs.canvas_item_add_rect(ci, Rect2(rect.position.x + 1.0, y - 0.5, rect.size.x - 2.0, 1.0), line)
			y += 4.0
	if edge_width > 0.0:
		var p := rect.position
		var s := rect.size
		var e := edge_width
		rs.canvas_item_add_rect(ci, Rect2(p.x, p.y, s.x, e), edge)
		rs.canvas_item_add_rect(ci, Rect2(p.x, p.y + s.y - e, s.x, e), edge)
		rs.canvas_item_add_rect(ci, Rect2(p.x, p.y, e, s.y), edge)
		rs.canvas_item_add_rect(ci, Rect2(p.x + s.x - e, p.y, e, s.y), edge)
	if thread.a > 0.0 and rect.size.x > inset * 2.0 + 4.0 and rect.size.y > inset * 2.0 + 4.0:
		var q := rect.grow(-inset)
		_running(ci, q.position, Vector2(q.end.x, q.position.y))
		_running(ci, Vector2(q.end.x, q.position.y), q.end)
		_running(ci, q.end, Vector2(q.position.x, q.end.y))
		_running(ci, Vector2(q.position.x, q.end.y), q.position)


## A running stitch along a horizontal or vertical line, as a row of thin rectangles.
func _running(ci: RID, a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	if length < 1.0:
		return
	var dir := (b - a) / length
	var half := thread_width * 0.5
	var horizontal := absf(dir.y) < 0.001
	var t := 0.0
	while t < length:
		var t1 := minf(t + stitch, length)
		var p0 := a + dir * t
		var p1 := a + dir * t1
		var r: Rect2
		if horizontal:
			r = Rect2(minf(p0.x, p1.x), p0.y - half, absf(p1.x - p0.x), thread_width)
		else:
			r = Rect2(p0.x - half, minf(p0.y, p1.y), thread_width, absf(p1.y - p0.y))
		RenderingServer.canvas_item_add_rect(ci, r, thread)
		t += stitch + gap
