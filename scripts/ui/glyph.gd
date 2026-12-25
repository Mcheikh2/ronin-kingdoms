class_name KGlyph
extends Control
## Small embroidered icons drawn in code (no image files, no emoji): people, coins, loaves, weather,
## speeds and the panels' marks. `kind` picks the motif; the control's size scales it.

var kind := "people":
	set(v):
		kind = v
		queue_redraw()
var tint := KPal.INK


func _init(k: String = "people", px: float = 22.0) -> void:
	kind = k
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var u := s / 22.0
	match kind:
		"people":
			draw_circle(c + Vector2(-4.0, -5.0) * u, 3.0 * u, KPal.OAT)
			draw_line(c + Vector2(-4.0, -1.0) * u, c + Vector2(-4.0, 8.0) * u, KPal.MADDER, 4.0 * u)
			draw_circle(c + Vector2(4.5, -4.0) * u, 2.6 * u, KPal.OAT)
			draw_line(c + Vector2(4.5, -0.5) * u, c + Vector2(4.5, 8.0) * u, KPal.WOAD, 3.6 * u)
			draw_arc(c + Vector2(-4.0, -5.0) * u, 3.0 * u, 0.0, TAU, 12, KPal.WALNUT, 1.0 * u, true)
			draw_arc(c + Vector2(4.5, -4.0) * u, 2.6 * u, 0.0, TAU, 12, KPal.WALNUT, 1.0 * u, true)
		"home":
			draw_rect(Rect2(c + Vector2(-6.0, -1.0) * u, Vector2(12.0, 9.0) * u), KPal.LINEN_SHADE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8.0, 0.0) * u, c + Vector2(0.0, -8.0) * u, c + Vector2(8.0, 0.0) * u]), KPal.MADDER)
			draw_rect(Rect2(c + Vector2(-1.5, 3.0) * u, Vector2(3.0, 5.0) * u), KPal.WALNUT_DARK)
		"coin":
			draw_circle(c, 8.0 * u, KPal.WELD)
			draw_arc(c, 8.0 * u, 0.0, TAU, 20, KPal.WELD_DEEP, 1.5 * u, true)
			draw_arc(c, 5.0 * u, 0.0, TAU, 16, KPal.WELD_DEEP, 1.0 * u, true)
			KStitch.cross(self, c, 2.2 * u, KPal.WALNUT, 1.2 * u)
		"loaf":
			var pts := PackedVector2Array()
			for k in 13:
				var a := PI + PI * float(k) / 12.0
				pts.append(c + Vector2(cos(a) * 9.0, sin(a) * 6.5 + 3.0) * u)
			draw_colored_polygon(pts, Color("b9894e"))
			draw_line(c + Vector2(-9.0, 3.0) * u, c + Vector2(9.0, 3.0) * u, KPal.WALNUT, 1.4 * u)
			for k in 3:
				var x := (-4.5 + float(k) * 4.5) * u
				draw_line(c + Vector2(x - 1.5 * u, -1.0 * u), c + Vector2(x + 1.5 * u, -3.0 * u), KPal.WELD_PALE, 1.2 * u)
		"content":
			draw_circle(c, 8.0 * u, KPal.SAGE_LIGHT)
			draw_arc(c, 8.0 * u, 0.0, TAU, 20, KPal.SAGE_DARK, 1.4 * u, true)
			draw_circle(c + Vector2(-3.0, -2.0) * u, 1.2 * u, KPal.WALNUT_DARK)
			draw_circle(c + Vector2(3.0, -2.0) * u, 1.2 * u, KPal.WALNUT_DARK)
			draw_arc(c + Vector2(0.0, 0.5) * u, 4.0 * u, 0.4, PI - 0.4, 10, KPal.WALNUT_DARK, 1.3 * u, true)
		"store":
			draw_rect(Rect2(c + Vector2(-7.0, -1.0) * u, Vector2(14.0, 9.0) * u), KPal.WALNUT_LIGHT)
			var pts := PackedVector2Array()
			for k in 9:
				var a := PI + PI * float(k) / 8.0
				pts.append(c + Vector2(cos(a) * 8.0, sin(a) * 7.0 - 1.0) * u)
			draw_colored_polygon(pts, KPal.OAT)
			draw_rect(Rect2(c + Vector2(-2.0, 3.0) * u, Vector2(4.0, 5.0) * u), KPal.WOAD)
		"sun":
			for k in 8:
				var a := TAU * float(k) / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * 6.5 * u, c + Vector2(cos(a), sin(a)) * 9.5 * u, KPal.WELD_DEEP, 1.6 * u)
			draw_circle(c, 5.0 * u, KPal.WELD)
		"cloud", "rain", "storm", "snow":
			var cc := c + Vector2(0.0, -2.0) * u
			draw_circle(cc + Vector2(-4.0, 1.0) * u, 4.0 * u, KPal.WOAD_PALE)
			draw_circle(cc + Vector2(1.0, -1.5) * u, 5.0 * u, KPal.WOAD_PALE)
			draw_circle(cc + Vector2(5.0, 1.5) * u, 3.5 * u, KPal.WOAD_PALE)
			draw_rect(Rect2(cc + Vector2(-8.0, 1.0) * u, Vector2(16.0, 4.0) * u), KPal.WOAD_PALE)
			if kind == "rain" or kind == "storm":
				for k in 3:
					var x := (-4.0 + float(k) * 4.0) * u
					draw_line(cc + Vector2(x, 7.0 * u), cc + Vector2(x - 1.5 * u, 11.0 * u), KPal.WOAD, 1.4 * u)
			if kind == "storm":
				draw_polyline(PackedVector2Array([cc + Vector2(2.0, 5.0) * u, cc + Vector2(-1.0, 9.0) * u, cc + Vector2(2.0, 9.0) * u, cc + Vector2(-1.0, 13.0) * u]), KPal.WELD_DEEP, 1.6 * u)
			if kind == "snow":
				for k in 3:
					KStitch.cross(self, cc + Vector2(-5.0 + float(k) * 5.0, 10.0) * u, 1.8 * u, KPal.WOAD, 1.2 * u)
		"pause":
			draw_rect(Rect2(c + Vector2(-5.0, -6.0) * u, Vector2(3.5, 12.0) * u), tint)
			draw_rect(Rect2(c + Vector2(1.5, -6.0) * u, Vector2(3.5, 12.0) * u), tint)
		"play", "fast", "faster":
			var n := 1 if kind == "play" else (2 if kind == "fast" else 3)
			var w := 7.0
			var x0 := -float(n) * w * 0.5
			for k in n:
				var x := (x0 + float(k) * w) * u
				draw_colored_polygon(PackedVector2Array([c + Vector2(x, -6.0 * u), c + Vector2(x + w * u, 0.0), c + Vector2(x, 6.0 * u)]), tint)
		"road":
			draw_rect(Rect2(c + Vector2(-3.5, -9.0) * u, Vector2(7.0, 18.0) * u), Color("c9b183"))
			KStitch.running(self, c + Vector2(-3.5, -9.0) * u, c + Vector2(-3.5, 9.0) * u, KPal.WALNUT, 1.2 * u, 3.0 * u, 2.0 * u)
			KStitch.running(self, c + Vector2(3.5, -9.0) * u, c + Vector2(3.5, 9.0) * u, KPal.WALNUT, 1.2 * u, 3.0 * u, 2.0 * u)
		"demolish":
			KStitch.cross(self, c, 6.5 * u, KPal.MADDER, 2.6 * u)
		"chains":
			KStitch.running(self, c + Vector2(-9.0, 5.0) * u, c + Vector2(7.0, -5.0) * u, KPal.WELD_DEEP, 2.0 * u, 4.0 * u, 2.0 * u)
			draw_line(c + Vector2(7.0, -5.0) * u, c + Vector2(1.5, -5.0) * u, KPal.WELD_DEEP, 2.0 * u)
			draw_line(c + Vector2(7.0, -5.0) * u, c + Vector2(4.5, 0.5) * u, KPal.WELD_DEEP, 2.0 * u)
			KStitch.knot(self, c + Vector2(-9.0, 5.0) * u, 2.6 * u, KPal.MADDER)
		"soil":
			for k in 4:
				var y := (-6.0 + float(k) * 4.0) * u
				KStitch.running(self, c + Vector2(-8.0 * u, y), c + Vector2(8.0 * u, y), KPal.WALNUT_LIGHT if k % 2 == 0 else KPal.SAGE_DARK, 1.6 * u, 3.0 * u, 1.5 * u)
		"market":
			for k in 4:
				draw_rect(Rect2(c + Vector2(-8.0 + float(k) * 4.0, -7.0) * u, Vector2(4.0, 5.0) * u), KPal.MADDER if k % 2 == 0 else KPal.WELD_PALE)
			draw_rect(Rect2(c + Vector2(-7.0, -1.0) * u, Vector2(14.0, 7.0) * u), KPal.WALNUT_LIGHT)
		"council":
			draw_circle(c, 8.5 * u, KPal.WOAD)
			draw_arc(c, 8.5 * u, 0.0, TAU, 20, KPal.WOAD_DEEP, 1.4 * u, true)
			for k in 12:
				var a := TAU * float(k) / 12.0
				draw_circle(c + Vector2(cos(a), sin(a)) * 5.5 * u, 1.1 * u, KPal.WELD_PALE)
		"charter":
			draw_rect(Rect2(c + Vector2(-7.0, -8.0) * u, Vector2(14.0, 15.0) * u), KPal.SNOW)
			draw_rect(Rect2(c + Vector2(-7.0, -8.0) * u, Vector2(14.0, 15.0) * u), KPal.WALNUT, false, 1.2 * u)
			for k in 3:
				draw_line(c + Vector2(-4.5, -4.5 + float(k) * 3.0) * u, c + Vector2(4.5, -4.5 + float(k) * 3.0) * u, KPal.INK_SOFT, 1.0 * u)
			draw_circle(c + Vector2(3.0, 6.0) * u, 3.2 * u, KPal.MADDER)
		"chronicle":
			draw_line(c + Vector2(-8.0, 8.0) * u, c + Vector2(8.0, 8.0) * u, KPal.WALNUT, 1.4 * u)
			draw_line(c + Vector2(-8.0, 8.0) * u, c + Vector2(-8.0, -8.0) * u, KPal.WALNUT, 1.4 * u)
			draw_polyline(PackedVector2Array([c + Vector2(-7.0, 5.0) * u, c + Vector2(-2.0, 1.0) * u, c + Vector2(2.0, 3.0) * u, c + Vector2(7.0, -6.0) * u]), KPal.MADDER, 1.8 * u, true)
		"menu":
			for k in 3:
				KStitch.running(self, c + Vector2(-7.0, -5.0 + float(k) * 5.0) * u, c + Vector2(7.0, -5.0 + float(k) * 5.0) * u, tint, 2.0 * u, 4.0 * u, 1.5 * u)
		"unrest":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -9.0) * u, c + Vector2(9.0, 8.0) * u, c + Vector2(-9.0, 8.0) * u]), KPal.MADDER)
			draw_line(c + Vector2(0.0, -3.0) * u, c + Vector2(0.0, 3.0) * u, KPal.LINEN, 2.0 * u)
			draw_circle(c + Vector2(0.0, 5.5) * u, 1.1 * u, KPal.LINEN)
		_:
			KStitch.knot(self, c, 5.0 * u, tint)
