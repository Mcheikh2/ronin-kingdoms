class_name KOverlayView
extends Node2D
## What the player is doing and what the town is doing: the placement ghost with its reach, the road being
## laid, the building under the demolish tool, the selected building, markers on stalled workplaces, and
## the production-chain overlay (threads from each workplace to its store and from the stores to the
## workshops that use their goods, as thick as the flow, with each workplace's output per day).

const TILE := 24.0
const TOOL_SELECT := -1
const TOOL_ROAD := 100
const TOOL_DEMOLISH := 101
const TAG_FONT := 14

var sim: KSim
var atlas: KArtAtlas     ## markers are sprites baked in the art atlas
var tool := TOOL_SELECT
var hover := Vector2i(-1, -1)
var drag_from := Vector2i(-1, -1)
var selected := -1
var show_chains := false
var show_markers := true
var font: Font
var font_bold: Font

var _chain_day := -1
var _chain_rev := -1
var _arrows: Array[Dictionary] = []   ## {a, b, good, width}
var _tags: Array[Dictionary] = []     ## {pos, text, good, box, size}
var _drawn_key: Array = []


func bind(s: KSim) -> void:
	sim = s
	selected = -1
	_chain_day = -1
	_drawn_key = []
	if font == null:
		font = load("res://assets/fonts/AlegreyaSans-Medium.ttf")
		font_bold = load("res://assets/fonts/AlegreyaSans-Bold.ttf")


func _process(_delta: float) -> void:
	if sim == null:
		return
	if show_chains and (sim.day != _chain_day or sim.buildings.revision != _chain_rev):
		_chain_day = sim.day
		_chain_rev = sim.buildings.revision
		_build_chains()
	# Redraw only when something shown here could have changed: the overlay holds still between days.
	var key := [sim, tool, hover, drag_from, selected, show_chains, show_markers, sim.day, sim.buildings.revision,
		sim.roads.revision, atlas != null and atlas.is_ready]
	if key != _drawn_key:
		_drawn_key = key
		queue_redraw()


func _rect_px(id: int) -> Rect2:
	var r := sim.buildings.rect(id)
	return Rect2(Vector2(r.position) * TILE, Vector2(r.size) * TILE)


func _draw() -> void:
	if sim == null:
		return
	if show_chains:
		_draw_chains()
	if show_markers:
		_draw_markers()
	if selected >= 0 and sim.buildings.alive(selected):
		_draw_selected(selected)
	if hover.x < 0:
		return
	if tool == TOOL_ROAD:
		_draw_road_preview()
	elif tool == TOOL_DEMOLISH:
		_draw_demolish()
	elif tool >= 0 and tool < KDefs.BUILDING_COUNT:
		_draw_ghost()


# --- placement ------------------------------------------------------------------------------------------

## The top-left tile a building of `type` takes when the cursor is on `tile` (the cursor sits mid-footprint).
static func anchor_for(type: int, tile: Vector2i) -> Vector2i:
	var d := KDefs.building(type)
	return tile - Vector2i(int(d["w"]) / 2, int(d["h"]) / 2)


func _draw_ghost() -> void:
	var d := KDefs.building(tool)
	var at := anchor_for(tool, hover)
	var reason := sim.can_place(tool, at.x, at.y)
	var r := Rect2(Vector2(at) * TILE, Vector2(int(d["w"]), int(d["h"])) * TILE)
	var ok := reason == ""
	var col := KPal.SAGE_DARK if ok else KPal.MADDER
	draw_rect(r, KPal.with_alpha(col, 0.28))
	KStitch.frame(self, r, col, 1.0, 2.0, 5.0, 3.0)
	var reach := 0
	if tool == KDefs.B_WOODCUTTER or tool == KDefs.B_WATCH or tool == KDefs.B_CHAPEL:
		reach = int(d["reach"])
	if reach > 0:
		_dashed_circle(r.get_center(), float(reach) * TILE, KPal.with_alpha(col, 0.8))
	if tool == KDefs.B_FIELD and font != null:
		var fert := sim.terrain.rect_mean(sim.terrain.fertility, at.x, at.y, 3, 3)
		_label(r.get_center() + Vector2(0.0, r.size.y * 0.5 + 14.0), "soil %d%%" % int(fert * 100.0), KPal.SAGE_DARK)


func _draw_road_preview() -> void:
	var from := drag_from if drag_from.x >= 0 else hover
	for p in KSim.line_tiles(from, hover):
		if not sim.terrain.in_bounds(p.x, p.y):
			continue
		var i := sim.terrain.idx(p.x, p.y)
		if sim.roads.road[i] != 0:
			continue
		var why := sim.can_road(p.x, p.y)
		var col := KPal.SAGE_DARK if why == "" else KPal.MADDER
		if why == "" and sim.terrain.water[i] != 0:
			col = KPal.WALNUT
		var r := Rect2(Vector2(p) * TILE, Vector2(TILE, TILE))
		draw_rect(r.grow(-3.0), KPal.with_alpha(col, 0.45))
		KStitch.frame(self, r, col, 3.0, 1.4, 4.0, 2.5)


func _draw_demolish() -> void:
	if not sim.terrain.in_bounds(hover.x, hover.y):
		return
	var i := sim.terrain.idx(hover.x, hover.y)
	var id := sim.buildings.occ[i]
	var r := Rect2(Vector2(hover) * TILE, Vector2(TILE, TILE))
	if id >= 0:
		if id == sim.green_id:
			return
		r = _rect_px(id)
	elif sim.roads.road[i] == 0:
		return
	draw_rect(r, KPal.with_alpha(KPal.MADDER, 0.3))
	KStitch.cross(self, r.get_center(), minf(r.size.x, r.size.y) * 0.3, KPal.MADDER_DEEP, 3.0)
	KStitch.frame(self, r, KPal.MADDER_DEEP, 1.0, 2.0, 5.0, 3.0)


func _draw_selected(id: int) -> void:
	var r := _rect_px(id)
	KStitch.frame(self, r.grow(4.0), KPal.WELD, 0.0, 2.6, 6.0, 3.0)
	var type := sim.buildings.types[id]
	var d := KDefs.building(type)
	if type == KDefs.B_WATCH or type == KDefs.B_CHAPEL or type == KDefs.B_WOODCUTTER:
		_dashed_circle(r.get_center(), float(d["reach"]) * TILE, KPal.WELD_DEEP)
	if type == KDefs.B_MARKET or type == KDefs.B_GREEN:
		# Homes this market serves.
		var b := sim.buildings
		for h in b.capacity():
			if not b.alive(h) or b.types[h] != KDefs.B_HOUSE or b.household[h] < 0:
				continue
			if sim.market_for(b.household[h]) == id:
				KStitch.knot(self, _rect_px(h).get_center(), 4.0, KPal.WELD_DEEP)


func _draw_markers() -> void:
	if atlas == null or not atlas.is_ready:
		return
	var b := sim.buildings
	var alert := atlas.sprite_src(KArtAtlas.SPRITE_ALERT)
	var limit := atlas.sprite_src(KArtAtlas.SPRITE_LIMIT)
	for id in b.capacity():
		if not b.alive(id) or b.state[id] != KBuildings.ST_ACTIVE:
			continue
		var fl := b.flags[id]
		if fl == 0:
			continue
		var r := _rect_px(id)
		var c := Vector2(r.end.x - 4.0, r.position.y + 4.0)
		# Madder "!" for a stalled workplace, weld "=" for one resting at its stock limit.
		var src := alert if (fl & ~KBuildings.F_LIMIT) != 0 else limit
		draw_texture_rect_region(atlas.texture, KArtAtlas.sprite_dest(c), src)


# --- production chains ----------------------------------------------------------------------------------

static func output_good(type: int) -> int:
	var out: Dictionary = KDefs.building(type)["out"]
	for g: int in out:
		return g
	return -1


func _stores_of_class(c: int) -> PackedInt32Array:
	var b := sim.buildings
	var out := PackedInt32Array()
	for id in b.capacity():
		if not b.alive(id) or b.state[id] != KBuildings.ST_ACTIVE:
			continue
		var store: Array = KDefs.building(b.types[id])["store"]
		if int(store[c]) > 0:
			out.append(id)
	return out


func _nearest(from: Vector2, ids: PackedInt32Array) -> int:
	var best := -1
	var best_d := INF
	for id in ids:
		var d := from.distance_squared_to(_rect_px(id).get_center())
		if d < best_d:
			best_d = d
			best = id
	return best


func _build_chains() -> void:
	_arrows.clear()
	_tags.clear()
	var b := sim.buildings
	var stores := [_stores_of_class(0), _stores_of_class(1)]
	for id in b.capacity():
		if not b.alive(id) or b.state[id] != KBuildings.ST_ACTIVE:
			continue
		var type := b.types[id]
		var d := KDefs.building(type)
		var c := _rect_px(id).get_center()
		var out_g := output_good(type)
		var flow := sim.flow[id] if id < sim.flow.size() else 0.0
		if out_g >= 0:
			var store := _nearest(c, stores[KDefs.GOOD_CLASS[out_g]])
			if store >= 0:
				_arrows.append({"a": c, "b": _rect_px(store).get_center(), "good": out_g, "width": 1.6 + minf(flow, 40.0) * 0.12})
			if type == KDefs.B_FIELD:
				var stage := "fallow"
				if b.fa[id] > 0.0:
					stage = "growing %d%%" % int(b.fb[id] * 100.0)
				if b.fc[id] > 0.0:
					stage = "harvested %d%%" % int(b.fc[id] * 100.0)
				_tags.append({"pos": c, "text": stage, "good": out_g})
			else:
				_tags.append({"pos": c, "text": "%.1f %s a day" % [flow, KDefs.GOOD_NAMES[out_g].to_lower()], "good": out_g})
		var inp: Dictionary = d["inp"]
		for g: int in inp:
			var store := _nearest(c, stores[KDefs.GOOD_CLASS[g]])
			if store >= 0:
				var use := flow * float(inp[g]) / maxf(1.0, float((d["out"] as Dictionary).values()[0]))
				_arrows.append({"a": _rect_px(store).get_center(), "b": c, "good": g, "width": 1.4 + minf(use, 40.0) * 0.12})
		if type == KDefs.B_MARKET:
			var store := _nearest(c, stores[0])
			if store >= 0:
				_arrows.append({"a": _rect_px(store).get_center(), "b": c, "good": KDefs.BREAD, "width": 2.4})
	_place_tags()


## Gives every output tag its linen box above its building, moved up or down by whole tag heights until it
## covers no tag placed before it, so tags of neighbouring workplaces stay readable.
func _place_tags() -> void:
	if font_bold == null:
		return
	var placed: Array[Rect2] = []
	for t in _tags:
		var size := font_bold.get_string_size(String(t["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT)
		var pos := Vector2(t["pos"]) + Vector2(0.0, -26.0)
		var box := Rect2(pos - Vector2(size.x * 0.5 + 6.0, size.y * 0.5 + 2.0), Vector2(size.x + 12.0, size.y + 4.0))
		box = free_spot(box, placed)
		placed.append(box)
		t["box"] = box
		t["size"] = size


## The first of box, box one height up, one down, two up, two down... that overlaps none of placed.
## When every try overlaps, the box stays where it was.
static func free_spot(box: Rect2, placed: Array[Rect2]) -> Rect2:
	var step := box.size.y + 3.0
	for k: int in [0, -1, 1, -2, 2, -3, 3]:
		var tried := Rect2(box.position + Vector2(0.0, step * float(k)), box.size)
		var clear := true
		for p in placed:
			if p.grow(1.0).intersects(tried):
				clear = false
				break
		if clear:
			return tried
	return box


func _draw_chains() -> void:
	var m := Rect2(Vector2.ZERO, Vector2(sim.terrain.w, sim.terrain.h) * TILE)
	draw_rect(m, KPal.with_alpha(KPal.LINEN, 0.42))
	# Every arrow's stitches are gathered by colour and thickness, then each group is sewn in one command.
	var shadows := {}
	var threads := {}
	var heads := {}
	for a in _arrows:
		var bucket := clampi(int(roundf((float(a["width"]) - 1.6) / 1.2)), 0, 3)
		var key := int(a["good"]) * 4 + bucket
		if not threads.has(key):
			shadows[key] = PackedVector2Array()
			threads[key] = PackedVector2Array()
			heads[key] = PackedVector2Array()
		_arrow_segments(shadows[key], threads[key], heads[key], a["a"], a["b"], _bucket_width(bucket))
	var shadow_col := KPal.with_alpha(KPal.WALNUT_DARK, 0.45)
	for key: int in threads:
		_multiline(shadows[key], shadow_col, _bucket_width(key % 4))
	for key: int in threads:
		var col := KPal.GOOD_COLOR[key / 4]
		var w := _bucket_width(key % 4)
		_multiline(threads[key], col, w)
		_multiline(heads[key], col.darkened(0.2), w + 0.6)
	if font_bold != null:
		_draw_tags()


static func _bucket_width(bucket: int) -> float:
	return 1.6 + float(bucket) * 1.2


func _multiline(points: PackedVector2Array, col: Color, width: float) -> void:
	if points.size() >= 2:
		draw_multiline(points, col, width, true)


func _arrow_segments(shadow: PackedVector2Array, thread: PackedVector2Array, head_out: PackedVector2Array,
		a: Vector2, b: Vector2, width: float) -> void:
	var length := a.distance_to(b)
	if length < 30.0:
		return
	var dir := (b - a) / length
	var p0 := a + dir * 18.0
	var p1 := b - dir * 22.0
	var off := Vector2(1.2, 1.6)
	KStitch.running_segments(shadow, p0 + off, p1 + off, 7.0, 3.0)
	KStitch.running_segments(thread, p0, p1, 7.0, 3.0)
	var nrm := Vector2(-dir.y, dir.x)
	var head := 7.0 + width
	head_out.append(p1)
	head_out.append(p1 - dir * head + nrm * head * 0.6)
	head_out.append(p1)
	head_out.append(p1 - dir * head - nrm * head * 0.6)


## Output tags of the chain view: all linen boxes, then their stitched frames by colour, then the words.
func _draw_tags() -> void:
	var f := font_bold
	var fs := TAG_FONT
	var frames := {}
	var items: Array = []
	for t in _tags:
		if not t.has("box"):
			continue
		var text := String(t["text"])
		var size: Vector2 = t["size"]
		var box: Rect2 = t["box"]
		draw_rect(box, KPal.with_alpha(KPal.LINEN, 0.94))
		var g := int(t["good"])
		if not frames.has(g):
			frames[g] = PackedVector2Array()
		KStitch.frame_segments(frames[g], box, 1.5, 3.0, 2.0)
		items.append([box, size, text])
	for g: int in frames:
		_multiline(frames[g], KPal.GOOD_COLOR[g].darkened(0.35), 1.0)
	for it: Array in items:
		var box: Rect2 = it[0]
		var size: Vector2 = it[1]
		draw_string(f, Vector2(box.position.x + 6.0, box.position.y + size.y * 0.5 + 2.0 + fs * 0.35), String(it[2]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, KPal.INK)


func _label(pos: Vector2, text: String, col: Color) -> void:
	var f := font_bold if font_bold != null else font
	var fs := 14
	var size := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var box := Rect2(pos - Vector2(size.x * 0.5 + 6.0, size.y * 0.5 + 2.0), Vector2(size.x + 12.0, size.y + 4.0))
	draw_rect(box, KPal.with_alpha(KPal.LINEN, 0.94))
	KStitch.frame(self, box, col, 1.5, 1.0, 3.0, 2.0)
	draw_string(f, Vector2(box.position.x + 6.0, box.position.y + size.y * 0.5 + 2.0 + fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, KPal.INK)


func _dashed_circle(c: Vector2, radius: float, col: Color) -> void:
	var n := maxi(24, int(radius / 6.0))
	for k in n:
		if k % 2 == 1:
			continue
		var a0 := TAU * float(k) / float(n)
		var a1 := TAU * float(k + 1) / float(n)
		draw_line(c + Vector2(cos(a0), sin(a0)) * radius, c + Vector2(cos(a1), sin(a1)) * radius, col, 2.0, true)
