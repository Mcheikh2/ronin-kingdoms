class_name KArtAtlas
extends Node
## Every building and road piece is embroidered once, at twice the map's scale, into one texture held by a
## SubViewport. The map then draws each building or road tile as a single textured rectangle, so a town of
## hundreds of houses costs hundreds of draw commands instead of tens of thousands of stitches.

const SCALE := 2.0
const CELL := 96.0
const PAD := 12.0
const COLS := 12
const FIELD_BASE := 48            ## cells 48-59: six field stages, rows across and rows down
const SPRITE_Y := 5.0 * CELL      ## a row of small sprites, SPRITE map pixels square
const SPRITE := 32.0
## The map's embroidered border, baked as one period of the band (repeated along each side) and one corner.
const BAND_Y := 6.0 * CELL + 4.0
const BAND_LEN := 56.0           ## the band's pattern repeats every 56 pixels (stitches 8, chevrons 28)
const BAND_W := 64.0
const BAND_H_X := 8.0
const BAND_V_X := 88.0
const CORNER_X := 176.0
const ROAD_Y := 7.0 * CELL
const PUFF_RADII: PackedFloat32Array = [3.0, 5.5, 8.5]
const SPRITE_PUFF := 0            ## + size 0-2
const SPRITE_ALERT := 3
const SPRITE_LIMIT := 4
const SPRITE_WALKER := 5          ## + faction * 3 + step 0-2
const SPRITE_EMPTY := 17
const ROAD_STRIDE := 28.0
const TILE := 24.0

## Non-house buildings in atlas order.
const KINDS: PackedInt32Array = [KDefs.B_GREEN, KDefs.B_GRANARY, KDefs.B_STOREHOUSE, KDefs.B_WOODCUTTER, KDefs.B_FISHER,
	KDefs.B_MILL, KDefs.B_BAKERY, KDefs.B_MARKET, KDefs.B_QUARRY, KDefs.B_SAWMILL, KDefs.B_CLAYPIT, KDefs.B_KILN,
	KDefs.B_BREWERY, KDefs.B_TRADING_POST, KDefs.B_WATCH, KDefs.B_CHAPEL]

const ROAD_FILL := Color("c9b183")
const ROAD_OLD := Color("b89f72")

var texture: Texture2D
var is_ready := false
var _viewport: SubViewport
var _layer: KDrawLayer
var _kind_index := {}

signal baked


func _ready() -> void:
	for k in KINDS.size():
		_kind_index[KINDS[k]] = k
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(int(float(COLS) * CELL * SCALE), int((ROAD_Y + ROAD_STRIDE) * SCALE))
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	_layer = KDrawLayer.new()
	_layer.painter = _paint
	_viewport.add_child(_layer)
	texture = _viewport.get_texture()
	await RenderingServer.frame_post_draw
	is_ready = true
	baked.emit()


## Source rectangle (atlas pixels) and destination rectangle (map pixels) of a building drawn at rect_px.
func building_src(type: int, level: int, seed: int, winter: bool) -> Rect2:
	var idx := _cell_of(type, level, seed, winter)
	var d := KDefs.building(type)
	var size := Vector2(float(d["w"]) * TILE + PAD * 2.0, float(d["h"]) * TILE + PAD * 2.0)
	return Rect2(_cell_origin(idx) * SCALE, size * SCALE)


static func building_dest(rect_px: Rect2) -> Rect2:
	return Rect2(rect_px.position - Vector2(PAD, PAD), rect_px.size + Vector2(PAD, PAD) * 2.0)


## Source rectangle of a field in stage `stage` (see KBuildingArt.field_stage); vertical = rows running down.
func field_src(stage: int, vertical: bool) -> Rect2:
	var idx := FIELD_BASE + clampi(stage, 0, 5) * 2 + (1 if vertical else 0)
	return Rect2(_cell_origin(idx) * SCALE, Vector2(CELL, CELL) * SCALE)


## Source rectangle of small sprite i, and where to draw it centred on `center` at `scale`.
func sprite_src(i: int) -> Rect2:
	return Rect2(Vector2(float(i) * SPRITE, SPRITE_Y) * SCALE, Vector2(SPRITE, SPRITE) * SCALE)


static func sprite_dest(center: Vector2, scale: float = 1.0) -> Rect2:
	var s := SPRITE * scale
	return Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s))


## One period of the border band along a horizontal side (outer edge at the top of the tile), and along a
## vertical side (outer edge at the left). The other sides draw these flipped.
func band_h_src(length: float) -> Rect2:
	return Rect2(Vector2(BAND_H_X, BAND_Y) * SCALE, Vector2(length, BAND_W) * SCALE)


func band_v_src(length: float) -> Rect2:
	return Rect2(Vector2(BAND_V_X, BAND_Y + 4.0) * SCALE, Vector2(BAND_W, length) * SCALE)


## The top-left corner of the border (outer corner at the tile's top left).
func corner_src() -> Rect2:
	return Rect2(Vector2(CORNER_X, BAND_Y) * SCALE, Vector2(BAND_W, BAND_W) * SCALE)


## Road piece: mask bits 1 north, 2 east, 4 south, 8 west. Bridges: kind 2.
func road_src(mask: int, old: bool, bridge: bool, horizontal: bool) -> Rect2:
	var r := mask + (16 if old else 0)
	if bridge:
		r = 32 if horizontal else 33
	return Rect2(Vector2(float(r) * ROAD_STRIDE + 2.0, ROAD_Y + 2.0) * SCALE, Vector2(TILE, TILE) * SCALE)


func _cell_of(type: int, level: int, seed: int, winter: bool) -> int:
	if type == KDefs.B_HOUSE:
		return 32 + (clampi(level, 1, 4) - 1) * 4 + (seed % 2) * 2 + (1 if winter else 0)
	return int(_kind_index.get(type, 0)) + (16 if winter else 0)


func _cell_origin(idx: int) -> Vector2:
	return Vector2(float(idx % COLS) * CELL, float(idx / COLS) * CELL)


func _paint(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(SCALE, SCALE))
	for k in KINDS.size():
		for wi in 2:
			var type := KINDS[k]
			var idx := k + wi * 16
			var d := KDefs.building(type)
			var r := Rect2(_cell_origin(idx) + Vector2(PAD, PAD), Vector2(float(d["w"]), float(d["h"])) * TILE)
			KBuildingArt.draw(ci, type, r, 1, 0, wi == 1)
	for level in range(1, 5):
		for mirror in 2:
			for wi in 2:
				var idx := 32 + (level - 1) * 4 + mirror * 2 + wi
				var r := Rect2(_cell_origin(idx) + Vector2(PAD, PAD), Vector2(2.0, 2.0) * TILE)
				KBuildingArt.draw(ci, KDefs.B_HOUSE, r, level, mirror, wi == 1)
	for stage in 6:
		for vi in 2:
			var fr := Rect2(_cell_origin(FIELD_BASE + stage * 2 + vi) + Vector2(PAD, PAD), Vector2(3.0, 3.0) * TILE)
			var st: Array = KBuildingArt.FIELD_STAGE_STATE[stage]
			# draw_field lays rows down the field for an even seed.
			KBuildingArt.draw_field(ci, fr, float(st[0]), float(st[1]), float(st[2]), int(st[3]), 0 if vi == 1 else 1, 0.0)
	_paint_sprites(ci)
	_band(ci, Vector2(BAND_H_X, BAND_Y), false)
	_band(ci, Vector2(BAND_V_X, BAND_Y + 4.0), true)
	_corner(ci, Vector2(CORNER_X, BAND_Y))
	for old in 2:
		for mask in 16:
			var r := mask + old * 16
			_road_piece(ci, Vector2(float(r) * ROAD_STRIDE + 2.0, ROAD_Y + 2.0), mask, old == 1)
	_bridge_piece(ci, Vector2(32.0 * ROAD_STRIDE + 2.0, ROAD_Y + 2.0), true)
	_bridge_piece(ci, Vector2(33.0 * ROAD_STRIDE + 2.0, ROAD_Y + 2.0), false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One period of the band: woad wool between two madder rules sewn over with weld running stitches, and a
## weld chevron along the middle. `o` is the tile's corner on the outer edge; the pattern runs along x, or
## along y when `down`. It is painted 4 pixels past both ends so neighbouring tiles meet without a seam.
func _band(ci: CanvasItem, o: Vector2, down: bool) -> void:
	var b := 4.0
	var at := func(u: float, v: float) -> Vector2: return o + (Vector2(v, u) if down else Vector2(u, v))
	var r0: Vector2 = at.call(-b, 0.0)
	var r1: Vector2 = at.call(BAND_LEN + b, BAND_W)
	ci.draw_rect(Rect2(r0, r1 - r0).abs(), KPal.WOAD_DEEP)
	for rule: float in [8.0, 52.0]:
		ci.draw_line(at.call(-b, rule), at.call(BAND_LEN + b, rule), KPal.MADDER, 4.0)
		var u := -8.0
		while u < BAND_LEN + b:
			var s0 := maxf(u, -b)
			var s1 := minf(u + 5.0, BAND_LEN + b)
			if s1 > s0:
				ci.draw_line(at.call(s0, rule), at.call(s1, rule), KPal.WELD_PALE, 1.2, true)
			u += 8.0
	for k in range(-1, 5):
		var u0 := float(k) * 14.0
		var up := posmod(k, 2) == 0
		var p0: Vector2 = at.call(u0, 32.0 + (8.0 if up else -8.0))
		var p1: Vector2 = at.call(u0 + 14.0, 32.0 + (-8.0 if up else 8.0))
		KStitch.running(ci, p0, p1, KPal.WELD, 1.6, 4.0, 2.0)


## The corner square: both rules turning the corner and a madder and weld medallion.
func _corner(ci: CanvasItem, o: Vector2) -> void:
	var b := 4.0
	var end := BAND_W + b
	ci.draw_rect(Rect2(o, Vector2(end, end)), KPal.WOAD_DEEP)
	for rule: float in [8.0, 52.0]:
		ci.draw_line(o + Vector2(rule - 2.0, rule), o + Vector2(end, rule), KPal.MADDER, 4.0)
		ci.draw_line(o + Vector2(rule, rule - 2.0), o + Vector2(rule, end), KPal.MADDER, 4.0)
		KStitch.running(ci, o + Vector2(rule, rule), o + Vector2(end, rule), KPal.WELD_PALE, 1.2, 5.0, 3.0)
		KStitch.running(ci, o + Vector2(rule, rule), o + Vector2(rule, end), KPal.WELD_PALE, 1.2, 5.0, 3.0)
	var c := o + Vector2(32.0, 32.0)
	ci.draw_circle(c, 14.0, KPal.MADDER)
	ci.draw_circle(c, 9.0, KPal.WELD)
	KStitch.knot(ci, c, 4.0, KPal.MADDER_DEEP)


func _sprite_center(i: int) -> Vector2:
	return Vector2((float(i) + 0.5) * SPRITE, SPRITE_Y + SPRITE * 0.5)


## Smoke puffs (white wool, tinted when drawn), the two workplace markers, walkers of each faction in
## three steps, and the tag of an empty house.
func _paint_sprites(ci: CanvasItem) -> void:
	for k in PUFF_RADII.size():
		var c := _sprite_center(SPRITE_PUFF + k)
		ci.draw_circle(c, PUFF_RADII[k], Color.WHITE)
		ci.draw_arc(c, PUFF_RADII[k], 0.0, TAU, 24, Color(0.44, 0.39, 0.35), 1.0, true)
	var m := _sprite_center(SPRITE_ALERT)
	ci.draw_circle(m, 6.5, KPal.MADDER)
	ci.draw_arc(m, 6.5, 0.0, TAU, 20, KPal.LINEN, 1.2, true)
	ci.draw_line(m + Vector2(0.0, -3.5), m + Vector2(0.0, 1.0), KPal.LINEN, 1.8)
	ci.draw_circle(m + Vector2(0.0, 3.2), 1.0, KPal.LINEN)
	m = _sprite_center(SPRITE_LIMIT)
	ci.draw_circle(m, 6.0, KPal.WELD)
	ci.draw_arc(m, 6.0, 0.0, TAU, 20, KPal.WALNUT_DARK, 1.0, true)
	ci.draw_line(m + Vector2(-3.0, -1.5), m + Vector2(3.0, -1.5), KPal.WALNUT_DARK, 1.4)
	ci.draw_line(m + Vector2(-3.0, 1.5), m + Vector2(3.0, 1.5), KPal.WALNUT_DARK, 1.4)
	for f in 4:
		for s in 3:
			# The walker stands on `pos`, two pixels below the sprite's centre.
			var pos := _sprite_center(SPRITE_WALKER + f * 3 + s) + Vector2(0.0, 2.0)
			var step := (float(s) - 1.0) * 1.6
			ci.draw_line(pos + Vector2(-1.0, 1.0), pos + Vector2(-1.0 - step * 0.5, 5.0), KPal.WALNUT_DARK, 1.2, true)
			ci.draw_line(pos + Vector2(1.0, 1.0), pos + Vector2(1.0 + step * 0.5, 5.0), KPal.WALNUT_DARK, 1.2, true)
			ci.draw_line(pos + Vector2(0.0, -4.0), pos + Vector2(0.0, 2.0), KPal.FACTION_COLOR[f], 3.4, true)
			ci.draw_circle(pos + Vector2(0.0, -6.2), 2.0, KPal.OAT)
			ci.draw_arc(pos + Vector2(0.0, -6.2), 2.0, 0.0, TAU, 10, KPal.WALNUT, 0.8, true)
	KStitch.knot(ci, _sprite_center(SPRITE_EMPTY), 2.4, KPal.SAGE)


func _road_piece(ci: CanvasItem, p: Vector2, mask: int, old: bool) -> void:
	var c0 := 5.0
	var c1 := TILE - 5.0
	var bleed := 1.5   # arms run past the cell into the padding so filtering never shows a seam
	var north := mask & 1 != 0
	var east := mask & 2 != 0
	var south := mask & 4 != 0
	var west := mask & 8 != 0
	var col := ROAD_OLD if old else ROAD_FILL
	ci.draw_rect(Rect2(p + Vector2(c0, c0), Vector2(c1 - c0, c1 - c0)), col)
	if east:
		ci.draw_rect(Rect2(p + Vector2(c1, c0), Vector2(TILE - c1 + bleed, c1 - c0)), col)
	if west:
		ci.draw_rect(Rect2(p + Vector2(-bleed, c0), Vector2(c0 + bleed, c1 - c0)), col)
	if south:
		ci.draw_rect(Rect2(p + Vector2(c0, c1), Vector2(c1 - c0, TILE - c1 + bleed)), col)
	if north:
		ci.draw_rect(Rect2(p + Vector2(c0, -bleed), Vector2(c1 - c0, c0 + bleed)), col)
	var edge := KPal.WALNUT_LIGHT
	var sw := 1.2
	if not north:
		KStitch.running(ci, p + Vector2(c0, c0), p + Vector2(c1, c0), edge, sw, 4.0, 2.5)
	else:
		KStitch.running(ci, p + Vector2(c0, 0.0), p + Vector2(c0, c0), edge, sw, 4.0, 2.5)
		KStitch.running(ci, p + Vector2(c1, 0.0), p + Vector2(c1, c0), edge, sw, 4.0, 2.5)
	if not south:
		KStitch.running(ci, p + Vector2(c0, c1), p + Vector2(c1, c1), edge, sw, 4.0, 2.5)
	else:
		KStitch.running(ci, p + Vector2(c0, c1), p + Vector2(c0, TILE), edge, sw, 4.0, 2.5)
		KStitch.running(ci, p + Vector2(c1, c1), p + Vector2(c1, TILE), edge, sw, 4.0, 2.5)
	if not west:
		KStitch.running(ci, p + Vector2(c0, c0), p + Vector2(c0, c1), edge, sw, 4.0, 2.5)
	else:
		KStitch.running(ci, p + Vector2(0.0, c0), p + Vector2(c0, c0), edge, sw, 4.0, 2.5)
		KStitch.running(ci, p + Vector2(0.0, c1), p + Vector2(c0, c1), edge, sw, 4.0, 2.5)
	if not east:
		KStitch.running(ci, p + Vector2(c1, c0), p + Vector2(c1, c1), edge, sw, 4.0, 2.5)
	else:
		KStitch.running(ci, p + Vector2(c1, c0), p + Vector2(TILE, c0), edge, sw, 4.0, 2.5)
		KStitch.running(ci, p + Vector2(c1, c1), p + Vector2(TILE, c1), edge, sw, 4.0, 2.5)
	if old:
		for o in [Vector2(3.0, 4.0), Vector2(9.0, 2.0), Vector2(6.0, 9.0), Vector2(11.0, 10.0)]:
			KStitch.knot(ci, p + Vector2(c0, c0) + o, 1.1, KPal.LINEN_DEEP)
	else:
		KStitch.knot(ci, p + Vector2(TILE * 0.5, TILE * 0.5), 0.9, KPal.LINEN_DEEP)


func _bridge_piece(ci: CanvasItem, p: Vector2, horizontal: bool) -> void:
	var deck := Rect2(p + Vector2(-1.5, 4.0), Vector2(TILE + 3.0, TILE - 8.0)) if horizontal else Rect2(p + Vector2(4.0, -1.5), Vector2(TILE - 8.0, TILE + 3.0))
	ci.draw_rect(Rect2(deck.position + Vector2(1.5, 2.0), deck.size), KPal.with_alpha(KPal.WOAD_DEEP, 0.45))
	ci.draw_rect(deck, KPal.WALNUT_LIGHT)
	for k in 5:
		var f := (float(k) + 0.5) / 5.0
		if horizontal:
			ci.draw_line(Vector2(deck.position.x + deck.size.x * f, deck.position.y), Vector2(deck.position.x + deck.size.x * f, deck.end.y), KPal.WALNUT, 1.0)
		else:
			ci.draw_line(Vector2(deck.position.x, deck.position.y + deck.size.y * f), Vector2(deck.end.x, deck.position.y + deck.size.y * f), KPal.WALNUT, 1.0)
	if horizontal:
		KStitch.running(ci, deck.position, Vector2(deck.end.x, deck.position.y), KPal.WALNUT_DARK, 1.6, 4.0, 2.0)
		KStitch.running(ci, Vector2(deck.position.x, deck.end.y), deck.end, KPal.WALNUT_DARK, 1.6, 4.0, 2.0)
	else:
		KStitch.running(ci, deck.position, Vector2(deck.position.x, deck.end.y), KPal.WALNUT_DARK, 1.6, 4.0, 2.0)
		KStitch.running(ci, Vector2(deck.end.x, deck.position.y), deck.end, KPal.WALNUT_DARK, 1.6, 4.0, 2.0)
