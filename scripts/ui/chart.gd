class_name KChart
extends Control
## A line chart stitched on linen: back-stitched axes, one thread per series, year marks along the bottom.
## Reads the simulation's history (sampled every five days).

var sim: KSim
var series: Array[Dictionary] = []   ## {key, label, color, scale_max (0 = auto)}
var title := ""


func _init() -> void:
	custom_minimum_size = Vector2(420.0, 190.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var f := KTheme.font("ui")
	var fb := KTheme.font("ui_bold")
	var r := Rect2(Vector2(46.0, 26.0), size - Vector2(58.0, 52.0))
	draw_rect(Rect2(Vector2.ZERO, size), KPal.with_alpha(KPal.SNOW, 0.55))
	if title != "":
		draw_string(fb, Vector2(8.0, 18.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, KPal.INK)
	KStitch.back(self, Vector2(r.position.x, r.end.y), r.end, KPal.WALNUT, 1.4, 6.0)
	KStitch.back(self, Vector2(r.position.x, r.end.y), r.position, KPal.WALNUT, 1.4, 6.0)
	if sim == null or series.is_empty():
		return
	var n := 0
	var top := 1.0
	for s in series:
		var arr: PackedFloat32Array = sim.history.get(String(s["key"]), PackedFloat32Array())
		n = maxi(n, arr.size())
		if float(s.get("scale_max", 0.0)) > 0.0:
			top = maxf(top, float(s["scale_max"]))
		else:
			for v in arr:
				top = maxf(top, v)
	if n < 2:
		draw_string(f, r.position + Vector2(10.0, r.size.y * 0.5), "The chronicle begins.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, KPal.INK_SOFT)
		return
	top = _nice(top)
	# Grid: three running stitches across, value labels at the left.
	for k in 4:
		var y := r.end.y - r.size.y * float(k) / 3.0
		if k > 0:
			KStitch.running(self, Vector2(r.position.x, y), Vector2(r.end.x, y), KPal.with_alpha(KPal.LINEN_DEEP, 0.7), 1.0, 4.0, 4.0)
		var v := top * float(k) / 3.0
		draw_string(f, Vector2(2.0, y + 5.0), _fmt(v), HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 13, KPal.INK_SOFT)
	# Year marks: a sample every five days, 24 samples a year.
	var per_year := KDefs.DAYS_PER_YEAR / KSim.HISTORY_EVERY
	var years := (n - 1) / per_year
	var every := maxi(1, int(ceil(float(years) / 8.0)))
	for yv in range(0, years + 1, every):
		var x := r.position.x + r.size.x * float(yv * per_year) / float(n - 1)
		draw_line(Vector2(x, r.end.y), Vector2(x, r.end.y + 5.0), KPal.WALNUT, 1.2)
		draw_string(f, Vector2(x - 20.0, r.end.y + 19.0), "Y%d" % (yv + 1), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 13, KPal.INK_SOFT)
	for s in series:
		var arr: PackedFloat32Array = sim.history.get(String(s["key"]), PackedFloat32Array())
		if arr.size() < 2:
			continue
		var col: Color = s["color"]
		var pts := PackedVector2Array()
		var step := maxi(1, arr.size() / int(maxf(r.size.x / 3.0, 2.0)))
		for i in range(0, arr.size(), step):
			pts.append(Vector2(r.position.x + r.size.x * float(i) / float(n - 1), r.end.y - r.size.y * clampf(arr[i] / top, 0.0, 1.0)))
		pts.append(Vector2(r.position.x + r.size.x * float(arr.size() - 1) / float(n - 1), r.end.y - r.size.y * clampf(arr[arr.size() - 1] / top, 0.0, 1.0)))
		draw_polyline(pts, col.darkened(0.25), 3.4, true)
		draw_polyline(pts, col, 2.0, true)
	# Legend.
	var lx := r.position.x + 8.0
	if title != "":
		lx = 8.0 + fb.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 22.0
	for s in series:
		var col: Color = s["color"]
		var label := String(s["label"])
		draw_line(Vector2(lx, 14.0), Vector2(lx + 16.0, 14.0), col, 3.0)
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(f, Vector2(lx + 20.0, 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, KPal.INK)
		lx += w + 34.0


static func _nice(v: float) -> float:
	var p := pow(10.0, floor(log(v) / log(10.0)))
	for m in [1.0, 1.5, 2.0, 3.0, 5.0, 7.5, 10.0]:
		if v <= m * p:
			return m * p
	return v


static func _fmt(v: float) -> String:
	if v >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	return "%d" % int(round(v))
