class_name KStructureView
extends Node2D
## Everything people built, stitched over the valley floor: fields, roads and bridges, buildings and
## construction sites, plus the embroidered border of the map and the cartouche with the valley's name.
## Each kind lives on its own canvas layer and is redrawn only when the simulation says it changed.

const TILE := 24.0
const BORDER := 64.0

var sim: KSim
var atlas: KArtAtlas
var title_font: Font
var _fields := KDrawLayer.new()
var _roads := KDrawLayer.new()
var _builds := KDrawLayer.new()
var _border := KDrawLayer.new()
var _road_rev := -1
var _build_rev := -1
var _field_day := -1
var _winter_drawn := false
var _old_road := PackedByteArray()
var _atlas_seen := false
var _field_key := 0


func _init() -> void:
	for layer: KDrawLayer in [_border, _fields, _roads, _builds]:
		add_child(layer)
	_border.painter = _paint_border
	_fields.painter = _paint_fields
	_roads.painter = _paint_roads
	_builds.painter = _paint_buildings


func bind(s: KSim) -> void:
	sim = s
	if title_font == null:
		title_font = load("res://assets/fonts/IMFeENsc28P.ttf")
	_old_road = PackedByteArray()
	_old_road.resize(sim.terrain.w * sim.terrain.h)
	for i in sim.terrain.old_road:
		_old_road[i] = 1
	_road_rev = -1
	_build_rev = -1
	_field_day = -1
	_border.queue_redraw()


func map_rect() -> Rect2:
	if sim == null:
		return Rect2()
	return Rect2(Vector2.ZERO, Vector2(sim.terrain.w, sim.terrain.h) * TILE)


func _process(_delta: float) -> void:
	if sim == null:
		return
	if atlas != null and atlas.is_ready != _atlas_seen:
		_atlas_seen = atlas.is_ready
		_road_rev = -1
		_build_rev = -1
		_border.queue_redraw()
	if sim.roads.revision != _road_rev:
		_road_rev = sim.roads.revision
		_roads.queue_redraw()
	var winter := sim.weather.snow > 0.3
	if sim.buildings.revision != _build_rev or winter != _winter_drawn:
		_build_rev = sim.buildings.revision
		_winter_drawn = winter
		_builds.queue_redraw()
		_fields.queue_redraw()
	if sim.day != _field_day:
		_field_day = sim.day
		var key := _fields_key()
		if key != _field_key:
			_field_key = key
			_fields.queue_redraw()
		# Sites rise a little every day.
		_builds.queue_redraw()


func _paint_roads(ci: CanvasItem) -> void:
	if atlas == null or not atlas.is_ready:
		return
	var t := sim.terrain
	var r := sim.roads
	var w := t.w
	var tex := atlas.texture
	var corners: Array[Vector2i] = []
	for i in r.road.size():
		var kind := r.road[i]
		if kind == 0:
			continue
		var x := i % w
		var y := i / w
		var mask := 0
		if y > 0 and r.road[i - w] != 0:
			mask |= 1
		if x + 1 < w and r.road[i + 1] != 0:
			mask |= 2
		if y + 1 < t.h and r.road[i + w] != 0:
			mask |= 4
		if x > 0 and r.road[i - 1] != 0:
			mask |= 8
		var src := atlas.road_src(mask, _old_road[i] == 1, kind == 2, (mask & 10) != 0 or (mask & 5) == 0)
		ci.draw_texture_rect_region(tex, Rect2(Vector2(x, y) * TILE, Vector2(TILE, TILE)), src)
		if kind != 2:
			corners.append(Vector2i(i, mask))
	# Second pass, after every textured piece so the pieces stay one batch: where four road tiles meet in a
	# block, fill the corner so wide roads read as one plaza.
	for cv in corners:
		var i := cv.x
		var mask := cv.y
		var p := Vector2(i % w, i / w) * TILE
		var col := KArtAtlas.ROAD_OLD if _old_road[i] == 1 else KArtAtlas.ROAD_FILL
		if mask & 3 == 3 and r.road[i - w + 1] == 1:
			ci.draw_rect(Rect2(p + Vector2(TILE - 6.5, 0.0), Vector2(6.5, 6.5)), col)
		if mask & 6 == 6 and r.road[i + w + 1] == 1:
			ci.draw_rect(Rect2(p + Vector2(TILE - 6.5, TILE - 6.5), Vector2(6.5, 6.5)), col)
		if mask & 12 == 12 and r.road[i + w - 1] == 1:
			ci.draw_rect(Rect2(p + Vector2(0.0, TILE - 6.5), Vector2(6.5, 6.5)), col)
		if mask & 9 == 9 and r.road[i - w - 1] == 1:
			ci.draw_rect(Rect2(p, Vector2(6.5, 6.5)), col)


## A number that changes when any field would look different (sown, growth or harvest stage, season, snow).
func _fields_key() -> int:
	var b := sim.buildings
	var key := int(sim.weather.snow * 8.0) * 104729
	for id in b.capacity():
		if b.types[id] != KDefs.B_FIELD or not b.alive(id) or b.state[id] != KBuildings.ST_ACTIVE:
			continue
		var q := KBuildingArt.field_stage(b.fa[id], b.fb[id], b.fc[id])
		key = (key * 31 + q + id * 4099) & 0x3FFFFFFF
	return key


## Fields come from the atlas by stage (one textured rectangle each); snow is a wash laid over them after.
func _paint_fields(ci: CanvasItem) -> void:
	if atlas == null or not atlas.is_ready:
		return
	var b := sim.buildings
	var snow := clampf(sim.weather.snow, 0.0, 1.0)
	var washes: Array[Rect2] = []
	for id in b.capacity():
		if b.types[id] != KDefs.B_FIELD or not b.alive(id) or b.state[id] != KBuildings.ST_ACTIVE:
			continue
		var r := _rect_px(id)
		var stage := KBuildingArt.field_stage(b.fa[id], b.fb[id], b.fc[id])
		ci.draw_texture_rect_region(atlas.texture, KArtAtlas.building_dest(r), atlas.field_src(stage, id % 2 == 0))
		if snow > 0.2:
			washes.append(r.grow(-2.0))
	var wash := KPal.with_alpha(KPal.SNOW, snow * 0.75)
	for q in washes:
		ci.draw_rect(q, wash)


## Finished buildings first, all from the atlas (one batch), then the few construction sites on top.
func _paint_buildings(ci: CanvasItem) -> void:
	var b := sim.buildings
	var winter := sim.weather.snow > 0.3
	var sites: Array[int] = []
	var ready := atlas != null and atlas.is_ready
	for id in b.capacity():
		if not b.alive(id):
			continue
		var type := b.types[id]
		if b.state[id] == KBuildings.ST_SITE:
			sites.append(id)
			continue
		if type == KDefs.B_FIELD or not ready:
			continue
		var r := _rect_px(id)
		ci.draw_texture_rect_region(atlas.texture, KArtAtlas.building_dest(r), atlas.building_src(type, int(b.level[id]), id, winter))
		if type == KDefs.B_HOUSE and b.household[id] < 0:
			# An empty house waits with its shutters closed: a sage tag at the door.
			var at := r.position + Vector2(r.size.x * 0.82, r.size.y * 0.86)
			ci.draw_texture_rect_region(atlas.texture, KArtAtlas.sprite_dest(at), atlas.sprite_src(KArtAtlas.SPRITE_EMPTY))
	for id in sites:
		var type := b.types[id]
		var total := float(KDefs.building(type)["build"])
		var done := 1.0 - b.build_left[id] / maxf(total, 0.001)
		KBuildingArt.draw_site(ci, type, _rect_px(id), done)


func _rect_px(id: int) -> Rect2:
	var r := sim.buildings.rect(id)
	return Rect2(Vector2(r.position) * TILE, Vector2(r.size) * TILE)


## The embroidered border around the valley and the cartouche with its name. The band and its corners come
## from the art atlas, one period at a time, so the border costs a few hundred textured rectangles in one
## batch; the cartouche is plain rectangles and the name.
func _paint_border(ci: CanvasItem) -> void:
	if atlas == null or not atlas.is_ready:
		return
	var m := map_rect()
	var outer := m.grow(BORDER)
	var tex := atlas.texture
	var bw := BORDER
	# A negative size flips the tile; the rectangle's position stays its top-left corner.
	var corner := atlas.corner_src()
	ci.draw_texture_rect_region(tex, Rect2(outer.position, Vector2(bw, bw)), corner)
	ci.draw_texture_rect_region(tex, Rect2(Vector2(outer.end.x - bw, outer.position.y), Vector2(-bw, bw)), corner)
	ci.draw_texture_rect_region(tex, Rect2(Vector2(outer.position.x, outer.end.y - bw), Vector2(bw, -bw)), corner)
	ci.draw_texture_rect_region(tex, Rect2(outer.end - Vector2(bw, bw), Vector2(-bw, -bw)), corner)
	var x := outer.position.x + bw
	while x < outer.end.x - bw - 0.01:
		var run := minf(KArtAtlas.BAND_LEN, outer.end.x - bw - x)
		var src := atlas.band_h_src(run)
		ci.draw_texture_rect_region(tex, Rect2(Vector2(x, outer.position.y), Vector2(run, bw)), src)
		ci.draw_texture_rect_region(tex, Rect2(Vector2(x, outer.end.y - bw), Vector2(run, -bw)), src)
		x += run
	var y := outer.position.y + bw
	while y < outer.end.y - bw - 0.01:
		var run := minf(KArtAtlas.BAND_LEN, outer.end.y - bw - y)
		var src := atlas.band_v_src(run)
		ci.draw_texture_rect_region(tex, Rect2(Vector2(outer.position.x, y), Vector2(bw, run)), src)
		ci.draw_texture_rect_region(tex, Rect2(Vector2(outer.end.x - bw, y), Vector2(-bw, run)), src)
		y += run
	# The cartouche: a satin-stitched linen label with the valley's name.
	if title_font == null or sim == null:
		return
	var name := sim.terrain.name
	var fs := 40
	var tw := title_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var box := Rect2(Vector2(m.get_center().x - tw * 0.5 - 46.0, outer.position.y + 6.0), Vector2(tw + 92.0, 70.0))
	ci.draw_rect(Rect2(box.position + Vector2(3.0, 4.0), box.size), KPal.with_alpha(KPal.WALNUT_DARK, 0.5))
	ci.draw_rect(box, KPal.LINEN.darkened(0.12))
	var light := KPal.LINEN.lightened(0.10)
	var mid := box.get_center().x
	var catch := box.size.x * 0.18
	var ty := box.position.y + 1.3
	while ty < box.end.y - 0.5:
		ci.draw_rect(Rect2(box.position.x, ty - 0.9, box.size.x, 1.8), KPal.LINEN)
		ci.draw_rect(Rect2(mid - catch, ty - 0.55, catch * 2.0, 1.1), light)
		ty += 2.6
	ci.draw_rect(box, KPal.WALNUT_DARK, false, 2.0)
	KStitch.frame_rects(ci, box, KPal.MADDER, 6.0, 1.6, 6.0, 3.0)
	ci.draw_string(title_font, Vector2(box.position.x + 46.0, box.position.y + 50.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, KPal.INK)
	for side in [-1.0, 1.0]:
		var cx: float = box.get_center().x + side * (box.size.x * 0.5 - 22.0)
		KStitch.cross(ci, Vector2(cx, box.get_center().y), 6.0, KPal.MADDER, 2.0)
