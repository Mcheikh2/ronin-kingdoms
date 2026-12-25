class_name KBuildingArt
extends RefCounted
## Every building as an appliqué patch with stitched detail, drawn into a footprint rectangle in pixels.
## Houses change with their level; sites show their scaffold and how far the work has come.


## Draw building `type` filling rect r (pixels). `level` for houses; `seed` varies small details.
static func draw(ci: CanvasItem, type: int, r: Rect2, level: int, seed: int, winter: bool) -> void:
	# Each piece casts its own soft shadow (see _walls and _roof), so there is no square patch under it.
	match type:
		KDefs.B_GREEN:
			_green(ci, r)
		KDefs.B_HOUSE:
			_house(ci, r, level, seed, winter)
		KDefs.B_GRANARY:
			_granary(ci, r)
		KDefs.B_STOREHOUSE:
			_storehouse(ci, r)
		KDefs.B_WOODCUTTER:
			_woodcutter(ci, r)
		KDefs.B_FISHER:
			_fisher(ci, r)
		KDefs.B_MILL:
			_mill(ci, r)
		KDefs.B_BAKERY:
			_bakery(ci, r)
		KDefs.B_MARKET:
			_market(ci, r)
		KDefs.B_QUARRY:
			_quarry(ci, r)
		KDefs.B_SAWMILL:
			_sawmill(ci, r)
		KDefs.B_CLAYPIT:
			_claypit(ci, r)
		KDefs.B_KILN:
			_kiln(ci, r)
		KDefs.B_BREWERY:
			_brewery(ci, r)
		KDefs.B_TRADING_POST:
			_trading_post(ci, r)
		KDefs.B_WATCH:
			_watch(ci, r)
		KDefs.B_CHAPEL:
			_chapel(ci, r)
	if winter and type != KDefs.B_GREEN:
		_snow_on_roof(ci, r)


## A construction site: pegged outline, scaffold poles and the work done so far as a stitched bar.
static func draw_site(ci: CanvasItem, type: int, r: Rect2, done: float) -> void:
	var q := r.grow(-3.0)
	ci.draw_rect(q, KPal.with_alpha(KPal.OAT, 0.35))
	var pts := PackedVector2Array([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)])
	KStitch.outline(ci, pts, KPal.WALNUT, 1.6, 4.0, 3.0)
	for p in pts:
		KStitch.knot(ci, p, 2.0, KPal.WALNUT_DARK)
	# Scaffold poles rising with the work.
	var poles := 3 if type == KDefs.B_FIELD else 4
	for k in poles:
		var x := q.position.x + q.size.x * (float(k) + 0.5) / float(poles)
		var top := q.end.y - q.size.y * clampf(done * 1.1, 0.15, 0.95)
		ci.draw_line(Vector2(x, q.end.y), Vector2(x, top), KPal.WALNUT_LIGHT, 1.6, true)
	if done > 0.25:
		ci.draw_line(Vector2(q.position.x + 2.0, q.end.y - q.size.y * 0.45), Vector2(q.end.x - 2.0, q.end.y - q.size.y * 0.45), KPal.WALNUT_LIGHT, 1.4, true)
	# Progress bar in weld thread.
	var bar := Rect2(q.position.x, q.end.y - 5.0, q.size.x, 3.0)
	ci.draw_rect(bar, KPal.with_alpha(KPal.LINEN_DARK, 0.9))
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(done, 0.0, 1.0), bar.size.y)), KPal.WELD_DEEP)


## A field through the year: bare soil, sown rows, growing stems, ripe gold, stubble.
static func draw_field(ci: CanvasItem, r: Rect2, sown: float, growth: float, harvested: float, season: int,
		seed: int, snow: float) -> void:
	var q := r.grow(-2.0)
	var soil := KPal.WALNUT_LIGHT.lerp(KPal.LINEN_DEEP, 0.35)
	if sown <= 0.0 and season != KDefs.WINTER:
		soil = KPal.LINEN_DEEP
	ci.draw_rect(q, soil)
	var vertical := seed % 2 == 0
	var rows := 7
	for k in rows:
		var t := (float(k) + 0.5) / float(rows)
		var a := Vector2(q.position.x + q.size.x * t, q.position.y + 2.0) if vertical else Vector2(q.position.x + 2.0, q.position.y + q.size.y * t)
		var b := Vector2(a.x, q.end.y - 2.0) if vertical else Vector2(q.end.x - 2.0, a.y)
		KStitch.running(ci, a, b, KPal.WALNUT, 1.3, 4.0, 2.0, float(k) * 1.7)
		if sown > 0.0 and harvested < 0.95:
			var crop := KPal.SAGE.lerp(KPal.MOSS, clampf(growth * 1.6, 0.0, 1.0))
			if growth > 0.62:
				crop = KPal.MOSS.lerp(KPal.WELD, clampf((growth - 0.62) / 0.38, 0.0, 1.0))
			var stems := int(10.0 * clampf(sown, 0.0, 1.0))
			var tall := 1.5 + 4.5 * clampf(growth, 0.0, 1.0)
			for s in stems:
				var u := (float(s) + 0.5) / 10.0
				if harvested > 0.0 and u < harvested:
					continue
				var p := a.lerp(b, u)
				var off := Vector2(2.4, 0.0) if vertical else Vector2(0.0, -2.4)
				var stem_dir := Vector2(0.0, -tall) if vertical else Vector2(0.0, -tall)
				ci.draw_line(p + off, p + off + stem_dir, crop, 1.4, true)
				if growth > 0.75:
					ci.draw_circle(p + off + stem_dir, 1.2, KPal.WELD_PALE)
		elif harvested >= 0.95 or (season == KDefs.AUTUMN and sown > 0.0):
			for s in 8:
				var p := a.lerp(b, (float(s) + 0.5) / 8.0)
				ci.draw_line(p, p + Vector2(0.8, -2.0), KPal.OAT, 1.2, true)
	KStitch.frame(ci, r, KPal.WALNUT_DARK, 1.5, 1.2, 4.0, 2.5)
	if snow > 0.2:
		ci.draw_rect(q, KPal.with_alpha(KPal.SNOW, clampf(snow, 0.0, 1.0) * 0.75))


## The look of a field in six stages: 0 fallow, 1 sown, 2 young, 3 growing, 4 ripe, 5 stubble.
## The map draws each field from the art atlas by its stage, so a field costs one textured rectangle.
static func field_stage(sown: float, growth: float, harvested: float) -> int:
	if harvested >= 0.5:
		return 5
	if sown <= 0.0:
		return 0
	if growth < 0.15:
		return 1
	if growth < 0.45:
		return 2
	if growth < 0.75:
		return 3
	return 4


## A representative (sown, growth, harvested, season) of each stage, for baking the atlas.
const FIELD_STAGE_STATE: Array = [[0.0, 0.0, 0.0, 0], [1.0, 0.05, 0.0, 0], [1.0, 0.32, 0.0, 1], [1.0, 0.6, 0.0, 1],
	[1.0, 0.95, 0.0, 1], [1.0, 1.0, 1.0, 2]]


static func _outline_poly(ci: CanvasItem, pts: PackedVector2Array) -> void:
	KStitch.outline(ci, pts, KPal.WALNUT_DARK, 1.3, 4.0, 2.0)


const SHADOW := Color(0.23, 0.16, 0.12, 0.32)
const SHADOW_OFFSET := Vector2(2.5, 3.0)


static func _roof(ci: CanvasItem, base_l: Vector2, base_r: Vector2, peak: Vector2, col: Color) -> void:
	var pts := PackedVector2Array([base_l, peak, base_r])
	var sh := PackedVector2Array([base_l + SHADOW_OFFSET, peak + SHADOW_OFFSET, base_r + SHADOW_OFFSET])
	ci.draw_colored_polygon(sh, SHADOW)
	KStitch.satin_poly(ci, pts, col, 2.2, 1.5)
	_outline_poly(ci, pts)


static func _walls(ci: CanvasItem, w: Rect2, col: Color) -> void:
	ci.draw_rect(Rect2(w.position + SHADOW_OFFSET, w.size), SHADOW)
	KStitch.satin_rect(ci, w, col, 1.5708, 2.4, 1.5)
	var pts := PackedVector2Array([w.position, Vector2(w.end.x, w.position.y), w.end, Vector2(w.position.x, w.end.y)])
	_outline_poly(ci, pts)


static func _door(ci: CanvasItem, x: float, bottom: float, wd: float, ht: float) -> void:
	ci.draw_rect(Rect2(x - wd * 0.5, bottom - ht, wd, ht), KPal.WALNUT_DARK)
	ci.draw_line(Vector2(x, bottom - ht), Vector2(x, bottom), KPal.WALNUT, 1.0)


static func _window(ci: CanvasItem, c: Vector2, s: float) -> void:
	ci.draw_rect(Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), KPal.WELD)
	ci.draw_line(c - Vector2(s * 0.5, 0.0), c + Vector2(s * 0.5, 0.0), KPal.WALNUT_DARK, 1.0)
	ci.draw_line(c - Vector2(0.0, s * 0.5), c + Vector2(0.0, s * 0.5), KPal.WALNUT_DARK, 1.0)


static func _green(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-2.0)
	KStitch.satin_rect(ci, q, KPal.SAGE_LIGHT.lerp(KPal.SAGE, 0.3), 0.6, 2.2, 1.6)
	KStitch.frame(ci, r, KPal.MOSS_DEEP, 2.0, 1.4, 5.0, 3.0)
	var c := q.get_center() + Vector2(-q.size.x * 0.12, -q.size.y * 0.05)
	# The old oak.
	ci.draw_line(c + Vector2(0.0, 14.0), c + Vector2(0.0, 2.0), KPal.WALNUT, 3.0, true)
	ci.draw_circle(c + Vector2(1.5, 2.5), 13.0, KPal.with_alpha(KPal.LINEN_DEEP, 0.5))
	ci.draw_circle(c, 12.0, KPal.MOSS)
	for k in 9:
		var a := float(k) * 0.7
		KStitch.cross(ci, c + Vector2(cos(a), sin(a)) * (4.0 + float(k % 3) * 2.5), 2.0, KPal.MOSS_DEEP)
	# The well.
	var w := q.position + Vector2(q.size.x * 0.8, q.size.y * 0.75)
	ci.draw_circle(w, 6.0, KPal.SLATE_LIGHT)
	ci.draw_circle(w, 3.8, KPal.WOAD)
	ci.draw_arc(w, 6.0, 0.0, TAU, 16, KPal.WALNUT_DARK, 1.2, true)
	# A maypole with madder and weld ribbons.
	var m := q.position + Vector2(q.size.x * 0.78, q.size.y * 0.22)
	ci.draw_line(m + Vector2(0.0, 10.0), m - Vector2(0.0, 10.0), KPal.WALNUT_LIGHT, 2.0, true)
	ci.draw_line(m - Vector2(0.0, 10.0), m + Vector2(-7.0, 6.0), KPal.MADDER, 1.3, true)
	ci.draw_line(m - Vector2(0.0, 10.0), m + Vector2(7.0, 6.0), KPal.WELD, 1.3, true)
	KStitch.knot(ci, m - Vector2(0.0, 10.5), 1.8, KPal.MADDER_DEEP)


static func _house(ci: CanvasItem, r: Rect2, level: int, seed: int, _winter: bool) -> void:
	var q := r.grow(-4.0)
	var mirror := seed % 2 == 1
	match level:
		1:
			var w := Rect2(q.position.x + q.size.x * 0.12, q.position.y + q.size.y * 0.5, q.size.x * 0.76, q.size.y * 0.5)
			_walls(ci, w, KPal.OAT)
			_roof(ci, Vector2(w.position.x - 3.0, w.position.y + 1.0), Vector2(w.end.x + 3.0, w.position.y + 1.0),
				Vector2(w.get_center().x, q.position.y + q.size.y * 0.08), KPal.WELD)
			_door(ci, w.position.x + w.size.x * (0.7 if mirror else 0.3), w.end.y, 6.0, 9.0)
		2:
			var w := Rect2(q.position.x + q.size.x * 0.06, q.position.y + q.size.y * 0.46, q.size.x * 0.88, q.size.y * 0.54)
			_walls(ci, w, KPal.LINEN)
			for k in 3:
				var x := w.position.x + w.size.x * (float(k) + 0.5) / 3.0
				ci.draw_line(Vector2(x, w.position.y), Vector2(x, w.end.y), KPal.WALNUT, 1.3)
			ci.draw_line(Vector2(w.position.x, w.position.y + w.size.y * 0.45), Vector2(w.end.x, w.position.y + w.size.y * 0.45), KPal.WALNUT, 1.3)
			var chim_x := w.position.x + w.size.x * (0.2 if mirror else 0.78)
			ci.draw_rect(Rect2(chim_x - 2.5, q.position.y + q.size.y * 0.12, 5.0, q.size.y * 0.3), KPal.WALNUT)
			_roof(ci, Vector2(w.position.x - 3.0, w.position.y + 1.0), Vector2(w.end.x + 3.0, w.position.y + 1.0),
				Vector2(w.get_center().x, q.position.y + q.size.y * 0.06), KPal.MADDER)
			_door(ci, w.get_center().x, w.end.y, 6.0, 10.0)
			_window(ci, Vector2(w.position.x + w.size.x * (0.8 if mirror else 0.22), w.position.y + w.size.y * 0.25), 5.0)
		3:
			var w := Rect2(q.position.x + q.size.x * 0.1, q.position.y + q.size.y * 0.34, q.size.x * 0.8, q.size.y * 0.66)
			_walls(ci, w, KPal.LINEN)
			ci.draw_line(w.position, w.end, KPal.WOAD, 1.2)
			ci.draw_line(Vector2(w.end.x, w.position.y), Vector2(w.position.x, w.end.y), KPal.WOAD, 1.2)
			ci.draw_line(Vector2(w.position.x, w.get_center().y), Vector2(w.end.x, w.get_center().y), KPal.WALNUT, 1.6)
			_roof(ci, Vector2(w.position.x - 2.0, w.position.y + 1.0), Vector2(w.end.x + 2.0, w.position.y + 1.0),
				Vector2(w.get_center().x, q.position.y - 2.0), KPal.WOAD_DEEP)
			_window(ci, Vector2(w.position.x + w.size.x * 0.27, w.position.y + w.size.y * 0.25), 5.0)
			_window(ci, Vector2(w.position.x + w.size.x * 0.73, w.position.y + w.size.y * 0.25), 5.0)
			_door(ci, w.get_center().x, w.end.y, 6.0, 11.0)
		_:
			var w := Rect2(q.position.x, q.position.y + q.size.y * 0.3, q.size.x, q.size.y * 0.7)
			_walls(ci, w, KPal.WELD_PALE)
			ci.draw_rect(Rect2(w.position.x, w.position.y + w.size.y * 0.42, w.size.x, 3.0), KPal.MADDER)
			var half := w.size.x * 0.5
			_roof(ci, Vector2(w.position.x - 1.0, w.position.y + 1.0), Vector2(w.position.x + half + 1.0, w.position.y + 1.0),
				Vector2(w.position.x + half * 0.5, q.position.y - 3.0), KPal.SLATE)
			_roof(ci, Vector2(w.position.x + half - 1.0, w.position.y + 1.0), Vector2(w.end.x + 1.0, w.position.y + 1.0),
				Vector2(w.position.x + half * 1.5, q.position.y - 3.0), KPal.SLATE)
			for k in 4:
				_window(ci, Vector2(w.position.x + w.size.x * (float(k) + 0.5) / 4.0, w.position.y + w.size.y * 0.22), 4.5)
			_door(ci, w.get_center().x, w.end.y, 7.0, 11.0)


static func _granary(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var w := Rect2(q.position.x, q.position.y + q.size.y * 0.42, q.size.x, q.size.y * 0.58)
	_walls(ci, w, KPal.WALNUT_LIGHT)
	var pts := PackedVector2Array()
	for k in 13:
		var a := PI + PI * float(k) / 12.0
		pts.append(Vector2(w.get_center().x + cos(a) * w.size.x * 0.56, w.position.y + 1.0 + sin(a) * q.size.y * 0.42))
	KStitch.satin_poly(ci, pts, KPal.OAT, 2.2, 1.5)
	_outline_poly(ci, pts)
	_door(ci, w.get_center().x, w.end.y, 9.0, 12.0)
	ci.draw_rect(Rect2(w.get_center().x - 4.5, w.end.y - 12.0, 9.0, 12.0), KPal.WOAD)
	for k in 2:
		KStitch.knot(ci, Vector2(w.position.x + 5.0 + 6.0 * float(k), w.end.y - 3.0), 3.0, KPal.WELD_PALE)


static func _storehouse(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var w := Rect2(q.position.x, q.position.y + q.size.y * 0.35, q.size.x, q.size.y * 0.65)
	_walls(ci, w, KPal.WALNUT)
	for k in 5:
		var y := w.position.y + w.size.y * (float(k) + 0.5) / 5.0
		ci.draw_line(Vector2(w.position.x + 1.0, y), Vector2(w.end.x - 1.0, y), KPal.WALNUT_LIGHT, 1.0)
	_roof(ci, Vector2(q.position.x - 2.0, w.position.y + 1.0), Vector2(q.end.x + 2.0, w.position.y + 1.0),
		Vector2(q.get_center().x, q.position.y + 2.0), KPal.WALNUT_DARK)
	ci.draw_rect(Rect2(w.get_center().x - 6.0, w.end.y - 13.0, 12.0, 13.0), KPal.WELD_DEEP)
	ci.draw_line(Vector2(w.get_center().x - 6.0, w.end.y - 13.0), Vector2(w.get_center().x + 6.0, w.end.y), KPal.WALNUT_DARK, 1.0)


static func _hut(ci: CanvasItem, q: Rect2, wall: Color, roof: Color) -> Rect2:
	var w := Rect2(q.position.x, q.position.y + q.size.y * 0.45, q.size.x * 0.6, q.size.y * 0.55)
	_walls(ci, w, wall)
	_roof(ci, Vector2(w.position.x - 2.0, w.position.y + 1.0), Vector2(w.end.x + 2.0, w.position.y + 1.0),
		Vector2(w.get_center().x, q.position.y + q.size.y * 0.1), roof)
	_door(ci, w.get_center().x, w.end.y, 5.0, 8.0)
	return w


static func _woodcutter(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	_hut(ci, q, KPal.OAT, KPal.WALNUT)
	# Log pile, end grain out.
	var base := Vector2(q.end.x - 8.0, q.end.y - 5.0)
	for k in 3:
		var c := base + Vector2(float(k % 2) * -6.0 - (6.0 if k == 2 else 0.0), -float(k / 2) * 5.5)
		ci.draw_circle(c, 3.2, KPal.WALNUT_LIGHT)
		ci.draw_arc(c, 1.8, 0.0, TAU, 10, KPal.WALNUT_DARK, 0.8, true)
	# The axe in the block.
	var a := Vector2(q.end.x - 4.0, q.position.y + q.size.y * 0.3)
	ci.draw_line(a, a + Vector2(-6.0, 9.0), KPal.WALNUT, 1.6, true)
	ci.draw_colored_polygon(PackedVector2Array([a + Vector2(-1.0, -1.5), a + Vector2(4.0, -3.0), a + Vector2(3.0, 3.0)]), KPal.SLATE)


static func _fisher(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	_hut(ci, q, KPal.LINEN, KPal.WOAD)
	# Net hung to dry.
	var n := Rect2(q.position.x + q.size.x * 0.66, q.position.y + q.size.y * 0.2, q.size.x * 0.32, q.size.y * 0.42)
	for k in 4:
		var t := float(k) / 3.0
		ci.draw_line(Vector2(n.position.x + n.size.x * t, n.position.y), Vector2(n.position.x + n.size.x * t, n.end.y), KPal.WALNUT_LIGHT, 0.9)
		ci.draw_line(Vector2(n.position.x, n.position.y + n.size.y * t), Vector2(n.end.x, n.position.y + n.size.y * t), KPal.WALNUT_LIGHT, 0.9)
	# A little boat.
	var b := Vector2(q.position.x + q.size.x * 0.75, q.end.y - 3.0)
	ci.draw_colored_polygon(PackedVector2Array([b + Vector2(-8.0, -3.0), b + Vector2(8.0, -3.0), b + Vector2(5.0, 2.0), b + Vector2(-5.0, 2.0)]), KPal.WOAD_DEEP)
	KStitch.running(ci, b + Vector2(-7.0, -3.0), b + Vector2(7.0, -3.0), KPal.WELD, 1.0, 2.0, 1.5)


static func _mill(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var pts := PackedVector2Array([Vector2(q.position.x + q.size.x * 0.22, q.end.y), Vector2(q.position.x + q.size.x * 0.34, q.position.y + q.size.y * 0.3),
		Vector2(q.position.x + q.size.x * 0.66, q.position.y + q.size.y * 0.3), Vector2(q.position.x + q.size.x * 0.78, q.end.y)])
	KStitch.satin_poly(ci, pts, KPal.LINEN, 2.2, 1.5)
	_outline_poly(ci, pts)
	_roof(ci, Vector2(q.position.x + q.size.x * 0.3, q.position.y + q.size.y * 0.31), Vector2(q.position.x + q.size.x * 0.7, q.position.y + q.size.y * 0.31),
		Vector2(q.get_center().x, q.position.y + q.size.y * 0.1), KPal.MADDER)
	_door(ci, q.get_center().x, q.end.y, 6.0, 9.0)
	# Sails are drawn turning by the life view; the hub is stitched here.
	KStitch.knot(ci, hub_of(r), 2.5, KPal.WALNUT_DARK)


## Where a mill's sails turn (for the life view).
static func hub_of(r: Rect2) -> Vector2:
	var q := r.grow(-4.0)
	return Vector2(q.get_center().x, q.position.y + q.size.y * 0.3)


static func _bakery(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var w := Rect2(q.position.x, q.position.y + q.size.y * 0.4, q.size.x * 0.62, q.size.y * 0.6)
	_walls(ci, w, KPal.LINEN)
	_roof(ci, Vector2(w.position.x - 2.0, w.position.y + 1.0), Vector2(w.end.x + 2.0, w.position.y + 1.0),
		Vector2(w.get_center().x, q.position.y + q.size.y * 0.08), KPal.MADDER)
	_door(ci, w.get_center().x, w.end.y, 6.0, 9.0)
	# The oven dome with its glow.
	var o := Vector2(q.end.x - q.size.x * 0.18, q.end.y - 2.0)
	ci.draw_circle(o, 9.0, KPal.WALNUT_LIGHT)
	ci.draw_rect(Rect2(o.x - 9.0, o.y, 18.0, 2.0), KPal.WALNUT_LIGHT)
	ci.draw_arc(o, 9.0, PI, TAU, 12, KPal.WALNUT_DARK, 1.2, true)
	ci.draw_circle(o + Vector2(0.0, -1.0), 3.5, KPal.MADDER_LIGHT)
	ci.draw_circle(o + Vector2(0.0, -1.0), 1.8, KPal.WELD)
	ci.draw_rect(Rect2(w.end.x - 7.0, q.position.y + q.size.y * 0.12, 4.0, q.size.y * 0.3), KPal.WALNUT)


## Chimney top of a building in pixels, or (-1,-1) when it has none (for the smoke).
static func chimney_of(type: int, r: Rect2, level: int, seed: int) -> Vector2:
	var q := r.grow(-4.0)
	match type:
		KDefs.B_HOUSE:
			if level == 1:
				return Vector2(q.get_center().x, q.position.y + q.size.y * 0.1)
			if level == 2:
				var w := Rect2(q.position.x + q.size.x * 0.06, q.position.y + q.size.y * 0.46, q.size.x * 0.88, q.size.y * 0.54)
				return Vector2(w.position.x + w.size.x * (0.2 if seed % 2 == 1 else 0.78), q.position.y + q.size.y * 0.12)
			return Vector2(q.get_center().x + q.size.x * 0.2, q.position.y)
		KDefs.B_BAKERY:
			var w := Rect2(q.position.x, q.position.y + q.size.y * 0.4, q.size.x * 0.62, q.size.y * 0.6)
			return Vector2(w.end.x - 5.0, q.position.y + q.size.y * 0.12)
		KDefs.B_KILN:
			return Vector2(q.get_center().x, q.position.y + q.size.y * 0.15)
		KDefs.B_BREWERY:
			return Vector2(q.position.x + q.size.x * 0.25, q.position.y + q.size.y * 0.15)
	return Vector2(-1.0, -1.0)


static func _market(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-3.0)
	ci.draw_rect(q, KPal.with_alpha(KPal.OAT, 0.55))
	KStitch.frame(ci, r, KPal.WALNUT, 2.0, 1.2, 4.0, 3.0)
	var awnings := [[KPal.MADDER, KPal.WELD_PALE], [KPal.WOAD, KPal.LINEN], [KPal.SAGE_DARK, KPal.WELD]]
	for k in 3:
		var sx := q.position.x + 4.0 + float(k % 2) * q.size.x * 0.48
		var sy := q.position.y + 4.0 + float(k / 2) * q.size.y * 0.5
		var stall := Rect2(sx, sy, q.size.x * 0.42, q.size.y * 0.36)
		var cols: Array = awnings[k]
		var stripes := 5
		for s in stripes:
			var sr := Rect2(stall.position.x + stall.size.x * float(s) / float(stripes), stall.position.y, stall.size.x / float(stripes), stall.size.y * 0.42)
			ci.draw_rect(sr, cols[s % 2])
		var pts := PackedVector2Array([stall.position, Vector2(stall.end.x, stall.position.y), Vector2(stall.end.x, stall.position.y + stall.size.y * 0.42), Vector2(stall.position.x, stall.position.y + stall.size.y * 0.42)])
		_outline_poly(ci, pts)
		ci.draw_rect(Rect2(stall.position.x + 2.0, stall.position.y + stall.size.y * 0.55, stall.size.x - 4.0, stall.size.y * 0.35), KPal.WALNUT_LIGHT)
		for g in 3:
			KStitch.knot(ci, Vector2(stall.position.x + 5.0 + float(g) * (stall.size.x - 10.0) * 0.5, stall.position.y + stall.size.y * 0.58), 2.2, KPal.GOOD_COLOR[(k * 3 + g) % 10])
	# The market cross.
	var c := Vector2(q.position.x + q.size.x * 0.72, q.position.y + q.size.y * 0.74)
	ci.draw_circle(c + Vector2(0.0, 6.0), 6.0, KPal.SLATE_LIGHT)
	ci.draw_line(c + Vector2(0.0, 6.0), c - Vector2(0.0, 9.0), KPal.SLATE, 2.2, true)
	ci.draw_line(c - Vector2(4.0, 5.0), c + Vector2(4.0, -5.0), KPal.SLATE, 2.0, true)


static func _quarry(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-3.0)
	for k in 3:
		var step_r := q.grow(-float(k) * 5.0)
		ci.draw_rect(step_r, KPal.SLATE.lerp(KPal.SLATE_LIGHT, float(k) * 0.35))
		KStitch.frame(ci, step_r, KPal.WALNUT_DARK, 0.5, 1.0, 3.0, 2.0)
	for k in 3:
		var b := Rect2(q.position.x + 4.0 + float(k) * 7.0, q.end.y - 8.0, 6.0, 5.0)
		ci.draw_rect(b, KPal.SLATE_LIGHT)
		ci.draw_rect(b, KPal.WALNUT_DARK, false, 0.8)
	var m := Vector2(q.end.x - 6.0, q.position.y + 4.0)
	ci.draw_line(Vector2(m.x, q.end.y - 2.0), m, KPal.WALNUT, 2.0, true)
	ci.draw_line(m, m + Vector2(-12.0, 4.0), KPal.WALNUT, 1.6, true)
	ci.draw_line(m + Vector2(-12.0, 4.0), m + Vector2(-12.0, 12.0), KPal.WALNUT_LIGHT, 0.8)


static func _sawmill(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var w := Rect2(q.position.x, q.position.y + q.size.y * 0.38, q.size.x * 0.7, q.size.y * 0.62)
	_walls(ci, w, KPal.WALNUT_LIGHT)
	_roof(ci, Vector2(w.position.x - 2.0, w.position.y + 1.0), Vector2(w.end.x + 2.0, w.position.y + 1.0),
		Vector2(w.get_center().x, q.position.y + q.size.y * 0.1), KPal.WALNUT_DARK)
	var s := Vector2(w.get_center().x, w.get_center().y + 2.0)
	ci.draw_circle(s, 6.0, KPal.SLATE_LIGHT)
	for k in 8:
		var a := float(k) * TAU / 8.0
		ci.draw_line(s + Vector2(cos(a), sin(a)) * 5.0, s + Vector2(cos(a + 0.3), sin(a + 0.3)) * 7.5, KPal.SLATE, 1.0)
	ci.draw_circle(s, 1.5, KPal.WALNUT_DARK)
	for k in 3:
		ci.draw_rect(Rect2(q.end.x - q.size.x * 0.27, q.end.y - 4.0 - float(k) * 3.5, q.size.x * 0.25, 3.0), KPal.WELD)


static func _claypit(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-3.0)
	var c := q.get_center()
	ci.draw_circle(c, q.size.x * 0.42, Color("b0703a"))
	ci.draw_circle(c + Vector2(2.0, 2.0), q.size.x * 0.25, Color("8c5426"))
	ci.draw_circle(c + Vector2(4.0, 4.0), q.size.x * 0.12, KPal.WOAD_LIGHT)
	ci.draw_arc(c, q.size.x * 0.42, 0.0, TAU, 20, KPal.WALNUT_DARK, 1.2, true)
	for k in 3:
		ci.draw_rect(Rect2(q.position.x + 2.0 + float(k) * 6.0, q.position.y + 2.0, 5.0, 4.0), Color("c4864c"))


static func _kiln(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var c := Vector2(q.get_center().x, q.end.y - 2.0)
	ci.draw_circle(c, q.size.x * 0.42, Color("b0703a"))
	ci.draw_rect(Rect2(c.x - q.size.x * 0.42, c.y, q.size.x * 0.84, 2.0), Color("b0703a"))
	ci.draw_arc(c, q.size.x * 0.42, PI, TAU, 16, KPal.WALNUT_DARK, 1.3, true)
	for k in 4:
		var a := PI + float(k + 1) * PI / 5.0
		KStitch.running(ci, c + Vector2(cos(a), sin(a)) * 6.0, c + Vector2(cos(a), sin(a)) * q.size.x * 0.4, KPal.WALNUT, 1.0, 2.5, 2.0)
	ci.draw_circle(c + Vector2(0.0, -3.0), 4.5, KPal.MADDER_LIGHT)
	ci.draw_circle(c + Vector2(0.0, -3.0), 2.2, KPal.WELD)
	for k in 2:
		var p := Vector2(q.position.x + 5.0 + float(k) * 7.0, q.end.y - 4.0)
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-2.5, -6.0), p + Vector2(2.5, -6.0), p + Vector2(3.5, 0.0), p + Vector2(-3.5, 0.0)]), KPal.MADDER)


static func _brewery(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var w := Rect2(q.position.x, q.position.y + q.size.y * 0.4, q.size.x * 0.66, q.size.y * 0.6)
	_walls(ci, w, KPal.OAT)
	_roof(ci, Vector2(w.position.x - 2.0, w.position.y + 1.0), Vector2(w.end.x + 2.0, w.position.y + 1.0),
		Vector2(w.get_center().x, q.position.y + q.size.y * 0.08), KPal.SAGE_DARK)
	_door(ci, w.get_center().x, w.end.y, 6.0, 9.0)
	for k in 2:
		var b := Vector2(q.end.x - 6.0, q.end.y - 5.0 - float(k) * 9.0)
		ci.draw_rect(Rect2(b.x - 5.0, b.y - 4.0, 10.0, 8.0), KPal.WALNUT_LIGHT)
		ci.draw_line(b + Vector2(-5.0, -2.0), b + Vector2(5.0, -2.0), KPal.WALNUT_DARK, 1.0)
		ci.draw_line(b + Vector2(-5.0, 2.0), b + Vector2(5.0, 2.0), KPal.WALNUT_DARK, 1.0)


static func _trading_post(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var w := Rect2(q.position.x, q.position.y + q.size.y * 0.36, q.size.x * 0.6, q.size.y * 0.5)
	_walls(ci, w, KPal.LINEN)
	_roof(ci, Vector2(w.position.x - 2.0, w.position.y + 1.0), Vector2(w.end.x + 2.0, w.position.y + 1.0),
		Vector2(w.get_center().x, q.position.y + q.size.y * 0.06), KPal.WOAD)
	_door(ci, w.get_center().x, w.end.y, 7.0, 10.0)
	# Flag pole with a madder pennant.
	var f := Vector2(q.end.x - 8.0, q.position.y + 2.0)
	ci.draw_line(f, f + Vector2(0.0, q.size.y * 0.6), KPal.WALNUT, 1.8, true)
	ci.draw_colored_polygon(PackedVector2Array([f, f + Vector2(13.0, 4.0), f + Vector2(0.0, 8.0)]), KPal.MADDER)
	# Crates and a cart.
	for k in 3:
		ci.draw_rect(Rect2(q.position.x + 3.0 + float(k) * 9.0, q.end.y - 7.0, 7.0, 6.0), KPal.WELD_DEEP)
		ci.draw_rect(Rect2(q.position.x + 3.0 + float(k) * 9.0, q.end.y - 7.0, 7.0, 6.0), KPal.WALNUT_DARK, false, 0.8)
	var cart := Vector2(q.end.x - 16.0, q.end.y - 6.0)
	ci.draw_rect(Rect2(cart.x - 9.0, cart.y - 6.0, 18.0, 6.0), KPal.WALNUT_LIGHT)
	ci.draw_circle(cart + Vector2(-5.0, 1.5), 3.0, KPal.WALNUT_DARK)
	ci.draw_circle(cart + Vector2(5.0, 1.5), 3.0, KPal.WALNUT_DARK)


static func _watch(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var t := Rect2(q.position.x + q.size.x * 0.22, q.position.y + q.size.y * 0.15, q.size.x * 0.56, q.size.y * 0.85)
	_walls(ci, t, KPal.SLATE_LIGHT)
	for k in 3:
		ci.draw_rect(Rect2(t.position.x + float(k) * t.size.x / 3.0 + 1.0, t.position.y - 5.0, t.size.x / 3.0 - 3.0, 5.0), KPal.SLATE_LIGHT)
		ci.draw_rect(Rect2(t.position.x + float(k) * t.size.x / 3.0 + 1.0, t.position.y - 5.0, t.size.x / 3.0 - 3.0, 5.0), KPal.WALNUT_DARK, false, 0.8)
	ci.draw_rect(Rect2(t.get_center().x - 2.0, t.position.y + t.size.y * 0.3, 4.0, 7.0), KPal.WALNUT_DARK)
	_door(ci, t.get_center().x, t.end.y, 6.0, 9.0)
	var f := Vector2(t.end.x - 2.0, t.position.y - 5.0)
	ci.draw_line(f, f - Vector2(0.0, 10.0), KPal.WALNUT, 1.4)
	ci.draw_colored_polygon(PackedVector2Array([f - Vector2(0.0, 10.0), f + Vector2(9.0, -7.0), f - Vector2(0.0, 4.0)]), KPal.WOAD)


static func _chapel(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	var nave := Rect2(q.position.x, q.position.y + q.size.y * 0.42, q.size.x * 0.68, q.size.y * 0.58)
	_walls(ci, nave, KPal.LINEN)
	_roof(ci, Vector2(nave.position.x - 2.0, nave.position.y + 1.0), Vector2(nave.end.x + 2.0, nave.position.y + 1.0),
		Vector2(nave.get_center().x, q.position.y + q.size.y * 0.18), KPal.SLATE)
	var rose := Vector2(nave.get_center().x, nave.position.y + nave.size.y * 0.3)
	ci.draw_circle(rose, 4.5, KPal.WELD)
	for k in 6:
		var a := float(k) * TAU / 6.0
		ci.draw_line(rose, rose + Vector2(cos(a), sin(a)) * 4.5, KPal.MADDER, 1.0)
	_door(ci, nave.get_center().x, nave.end.y, 7.0, 12.0)
	var tower := Rect2(q.end.x - q.size.x * 0.3, q.position.y + q.size.y * 0.3, q.size.x * 0.28, q.size.y * 0.7)
	_walls(ci, tower, KPal.LINEN_SHADE)
	_roof(ci, Vector2(tower.position.x - 1.0, tower.position.y + 1.0), Vector2(tower.end.x + 1.0, tower.position.y + 1.0),
		Vector2(tower.get_center().x, q.position.y - 6.0), KPal.WOAD_DEEP)
	KStitch.knot(ci, Vector2(tower.get_center().x, tower.position.y + tower.size.y * 0.25), 2.5, KPal.WELD_DEEP)


static func _snow_on_roof(ci: CanvasItem, r: Rect2) -> void:
	var q := r.grow(-4.0)
	ci.draw_line(Vector2(q.position.x + q.size.x * 0.25, q.position.y + q.size.y * 0.28), Vector2(q.end.x - q.size.x * 0.25, q.position.y + q.size.y * 0.28),
		KPal.with_alpha(KPal.SNOW, 0.9), 3.0, true)
