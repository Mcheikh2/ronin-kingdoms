class_name KLifeView
extends Node2D
## What moves: people walking the roads to work and home again, tents of families camping on the green,
## chimney smoke, turning mill sails and the carts of arriving caravans. Purely cosmetic: it reads the
## simulation and never changes it. Walkers are a sample of the real workers, on their real road paths.

const TILE := 24.0
const MAX_WALKERS := 140
const PATHS_PER_FRAME := 6

var sim: KSim
var atlas: KArtAtlas         ## walkers and smoke puffs are sprites baked in the art atlas
var day_frac := 0.0          ## day + fraction of the day, set by the game each frame
var view_rect := Rect2()     ## visible map rectangle in pixels, for culling

var _walk_paths: Array[PackedVector2Array] = []
var _walk_offset := PackedFloat32Array()
var _walk_faction := PackedInt32Array()
var _walk_key := PackedInt64Array()
var _path_cache := {}
var _walk_rev := -1
var _road_rev := -1
var _walk_day := -999
var _smoke: Array[Vector3] = []     ## x, y, kind (0 house, 1 workshop id + 1)
var _mills: Array[Vector3] = []     ## hub x, y, building id
var _caravan_path := PackedVector2Array()
var _caravan_start := -10.0
var _caravan_seen := -1
var _time := 0.0
var _since_draw := 1.0
## Walkers and smoke move slowly: sixty redraws a second are plenty, whatever the display rate.
const REDRAW_EVERY := 1.0 / 60.0 - 0.0005


func bind(s: KSim) -> void:
	sim = s
	_path_cache.clear()
	_walk_paths.clear()
	_walk_offset = PackedFloat32Array()
	_walk_faction = PackedInt32Array()
	_walk_key = PackedInt64Array()
	_walk_rev = -1
	_road_rev = -1
	_walk_day = -999
	_caravan_seen = sim.trade.caravans.size()
	_caravan_start = -10.0
	_rebuild_sources()


func _process(delta: float) -> void:
	if sim == null:
		return
	_time += delta
	if sim.buildings.revision != _walk_rev or sim.roads.revision != _road_rev or sim.day - _walk_day >= 10:
		if sim.roads.revision != _road_rev:
			_path_cache.clear()
		_walk_rev = sim.buildings.revision
		_road_rev = sim.roads.revision
		_walk_day = sim.day
		_pick_walkers()
		_rebuild_sources()
	_fill_paths()
	_watch_caravans()
	_since_draw += delta
	if _since_draw >= REDRAW_EVERY:
		_since_draw = 0.0
		queue_redraw()


## Choose up to MAX_WALKERS employed people, spread evenly over the population.
func _pick_walkers() -> void:
	var pp := sim.people
	var b := sim.buildings
	_walk_key = PackedInt64Array()
	_walk_offset = PackedFloat32Array()
	_walk_faction = PackedInt32Array()
	var stride := maxi(1, sim.employed / MAX_WALKERS)
	var seen := 0
	for p in pp.person_capacity():
		if pp.p_alive[p] == 0 or pp.p_job[p] < 0:
			continue
		seen += 1
		if seen % stride != 0 or _walk_key.size() >= MAX_WALKERS:
			continue
		var job := pp.p_job[p]
		var hh := pp.p_house[p]
		var home := pp.h_home[hh] if hh >= 0 else -1
		if home < 0:
			home = sim.green_id
		if not b.alive(job) or not b.alive(home):
			continue
		var a := b.access[home]
		var z := b.access[job]
		if a < 0 or z < 0 or a == z:
			continue
		_walk_key.append((int(a) << 32) | int(z))
		_walk_offset.append(float((p * 7919) % 100) / 100.0 * 0.18)
		_walk_faction.append(clampi(int(KDefs.building(b.types[job])["faction"]), 0, 3))
	_walk_paths.resize(_walk_key.size())
	for k in _walk_key.size():
		_walk_paths[k] = _path_cache.get(_walk_key[k], PackedVector2Array())


func _fill_paths() -> void:
	var budget := PATHS_PER_FRAME
	for k in _walk_key.size():
		if budget <= 0:
			return
		if not _walk_paths[k].is_empty():
			continue
		var key := _walk_key[k]
		if _path_cache.has(key):
			_walk_paths[k] = _path_cache[key]
			continue
		var a := int(key >> 32)
		var z := int(key & 0xFFFFFFFF)
		var path := sim.roads.path(a, z)
		if path.is_empty():
			path = PackedVector2Array([Vector2(-1, -1)])   # marks "no path" so it is not asked again
		_path_cache[key] = path
		_walk_paths[k] = path
		budget -= 1


func _rebuild_sources() -> void:
	_smoke.clear()
	_mills.clear()
	var b := sim.buildings
	for id in b.capacity():
		if not b.alive(id) or b.state[id] != KBuildings.ST_ACTIVE:
			continue
		var type := b.types[id]
		var r := _rect_px(id)
		if type == KDefs.B_MILL:
			var hub := KBuildingArt.hub_of(r)
			_mills.append(Vector3(hub.x, hub.y, id))
			continue
		var c := KBuildingArt.chimney_of(type, r, int(b.level[id]), id)
		if c.x < 0.0:
			continue
		if type == KDefs.B_HOUSE:
			if b.household[id] >= 0:
				_smoke.append(Vector3(c.x, c.y, 0.0))
		else:
			_smoke.append(Vector3(c.x, c.y, float(id + 1)))


func _watch_caravans() -> void:
	var cs := sim.trade.caravans
	if cs.size() == _caravan_seen and (cs.is_empty() or int(cs[cs.size() - 1]["day"]) != sim.day):
		return
	if cs.is_empty():
		_caravan_seen = 0
		return
	var last: Dictionary = cs[cs.size() - 1]
	if int(last["day"]) != sim.day or _caravan_start >= float(sim.day) - 0.01:
		_caravan_seen = cs.size()
		return
	_caravan_seen = cs.size()
	var post := sim.trading_post_ready()
	if post < 0:
		return
	var t := sim.terrain
	var a := t.idx(t.entry.x, t.entry.y)
	var z := sim.buildings.access[post]
	if z < 0:
		return
	_caravan_path = sim.roads.path(a, z)
	_caravan_start = float(sim.day)


func _rect_px(id: int) -> Rect2:
	var r := sim.buildings.rect(id)
	return Rect2(Vector2(r.position) * TILE, Vector2(r.size) * TILE)


func _draw() -> void:
	if sim == null:
		return
	var cull := view_rect.grow(40.0)
	var f := fposmod(day_frac, 1.0)
	_draw_tents()
	_draw_caravan(cull)
	_draw_mills(cull)
	# Walkers and smoke last and together: all sprites of one texture, so they go out as one batch.
	if atlas == null or not atlas.is_ready:
		return
	_draw_walkers(f, cull)
	_draw_smoke(f, cull)


func _draw_tents() -> void:
	var n := mini(sim.homeless_households, 8)
	if n <= 0 or not sim.buildings.alive(sim.green_id):
		return
	var g := _rect_px(sim.green_id)
	var spots := [Vector2(0.14, 0.2), Vector2(0.38, 0.12), Vector2(0.12, 0.5), Vector2(0.34, 0.86),
		Vector2(0.12, 0.82), Vector2(0.6, 0.88), Vector2(0.58, 0.12), Vector2(0.86, 0.5)]
	for k in n:
		var s: Vector2 = spots[k]
		var c := g.position + g.size * s
		var col := KPal.OAT if k % 2 == 0 else KPal.LINEN_SHADE
		var pts := PackedVector2Array([c + Vector2(-6.0, 4.0), c + Vector2(0.0, -6.0), c + Vector2(6.0, 4.0)])
		draw_colored_polygon(pts, col)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), KPal.WALNUT, 1.1, true)
		draw_line(c + Vector2(0.0, -6.0), c + Vector2(0.0, 4.0), KPal.WALNUT_DARK, 1.0)


func _draw_walkers(f: float, cull: Rect2) -> void:
	for k in _walk_paths.size():
		var path := _walk_paths[k]
		if path.size() < 2:
			continue
		var o := _walk_offset[k]
		var t := -1.0
		if f >= 0.08 + o and f <= 0.4 + o:
			t = (f - 0.08 - o) / 0.32
		elif f >= 0.58 + o and f <= 0.9 + o:
			t = 1.0 - (f - 0.58 - o) / 0.32
		if t < 0.0:
			continue
		var u := clampf(t, 0.0, 1.0) * float(path.size() - 1)
		var i0 := int(u)
		var i1 := mini(i0 + 1, path.size() - 1)
		var tile := path[i0].lerp(path[i1], u - float(i0))
		var side := float(k % 3 - 1) * 3.0
		var pos := (tile + Vector2(0.5, 0.5)) * TILE + Vector2(side, side * 0.5)
		if not cull.has_point(pos):
			continue
		var swing := sin(_time * 9.0 + float(k))
		var step := 0 if swing < -0.5 else (2 if swing > 0.5 else 1)
		var src := atlas.sprite_src(KArtAtlas.SPRITE_WALKER + _walk_faction[k] * 3 + step)
		draw_texture_rect_region(atlas.texture, KArtAtlas.sprite_dest(pos - Vector2(0.0, 2.0)), src)


func _draw_caravan(cull: Rect2) -> void:
	if _caravan_path.size() < 2:
		return
	var t := (day_frac - _caravan_start) / 1.6
	if t < 0.0 or t > 1.0:
		return
	var u := t * float(_caravan_path.size() - 1)
	var i0 := int(u)
	var i1 := mini(i0 + 1, _caravan_path.size() - 1)
	var pos := (_caravan_path[i0].lerp(_caravan_path[i1], u - float(i0)) + Vector2(0.5, 0.5)) * TILE
	if not cull.has_point(pos):
		return
	var dir := (_caravan_path[i1] - _caravan_path[i0])
	var flip := -1.0 if dir.x < 0.0 else 1.0
	# Ox, cart and a madder canopy.
	draw_rect(Rect2(pos + Vector2(-9.0, -6.0), Vector2(14.0, 8.0)), KPal.WALNUT_LIGHT)
	draw_rect(Rect2(pos + Vector2(-9.0, -6.0), Vector2(14.0, 8.0)), KPal.WALNUT_DARK, false, 1.0)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-10.0, -6.0), pos + Vector2(-2.0, -13.0), pos + Vector2(6.0, -6.0)]), KPal.MADDER)
	draw_circle(pos + Vector2(-6.0, 3.0), 3.0, KPal.WALNUT_DARK)
	draw_circle(pos + Vector2(2.0, 3.0), 3.0, KPal.WALNUT_DARK)
	var ox := pos + Vector2(13.0 * flip, -1.0)
	draw_rect(Rect2(ox - Vector2(5.0, 3.5), Vector2(10.0, 7.0)), KPal.WALNUT)
	draw_circle(ox + Vector2(6.0 * flip, -1.0), 2.6, KPal.WALNUT)


func _draw_mills(cull: Rect2) -> void:
	var b := sim.buildings
	for m in _mills:
		var hub := Vector2(m.x, m.y)
		if not cull.has_point(hub):
			continue
		var id := int(m.z)
		var turning := b.alive(id) and b.workers[id] > 0
		var ang := (_time * 1.3 + float(id)) if turning else float(id) * 0.4
		for k in 4:
			var a := ang + float(k) * PI * 0.5
			var dir := Vector2(cos(a), sin(a))
			var nrm := Vector2(-dir.y, dir.x)
			var tip := hub + dir * 15.0
			draw_line(hub, tip, KPal.WALNUT_DARK, 1.6, true)
			var sail := PackedVector2Array([hub + dir * 5.0, tip, tip + nrm * 4.5, hub + dir * 5.0 + nrm * 4.5])
			draw_colored_polygon(sail, KPal.LINEN)
			draw_polyline(PackedVector2Array([sail[0], sail[1], sail[2], sail[3], sail[0]]), KPal.WALNUT, 0.9, true)
		draw_circle(hub, 2.4, KPal.WALNUT_DARK)


func _draw_smoke(f: float, cull: Rect2) -> void:
	var season := KDefs.season_of(sim.day)
	var house_alpha := 0.0
	match season:
		KDefs.WINTER:
			house_alpha = 0.85
		KDefs.AUTUMN:
			house_alpha = 0.6
		KDefs.SPRING:
			house_alpha = 0.35
		_:
			house_alpha = 0.3 if (f < 0.25 or f > 0.75) else 0.0
	var b := sim.buildings
	var wind := 1.0 if sim.weather.today != KWeather.STORM else 2.4
	# Grey wool smoke; darker over snow so it still reads.
	var smoke_col := KPal.SMOKE.lerp(KPal.SLATE, clampf(sim.weather.snow, 0.0, 1.0) * 0.6)
	var tex := atlas.texture
	var puff_src: Array[Rect2] = []
	for k in KArtAtlas.PUFF_RADII.size():
		puff_src.append(atlas.sprite_src(KArtAtlas.SPRITE_PUFF + k))
	for s in _smoke:
		var c := Vector2(s.x, s.y)
		if not cull.has_point(c):
			continue
		var alpha := house_alpha
		if s.z > 0.0:
			var id := int(s.z) - 1
			alpha = 0.8 if (id < sim.flow.size() and sim.flow[id] > 0.05) else 0.0
		if alpha <= 0.01:
			continue
		var seed := fposmod(c.x * 0.37 + c.y * 0.11, 1.0)
		for k in 3:
			var t := fposmod(_time * 0.22 + float(k) / 3.0 + seed, 1.0)
			var p := c + Vector2(t * 16.0 * wind + sin(t * 6.0 + seed * 6.0) * 2.0, -t * 24.0)
			var r := 2.6 + t * 5.4
			var a := alpha * (1.0 - t) * (1.0 if t > 0.08 else t / 0.08)
			var size := 0 if r < 4.2 else (1 if r < 7.0 else 2)
			var dest := KArtAtlas.sprite_dest(p, r / KArtAtlas.PUFF_RADII[size])
			draw_texture_rect_region(tex, dest, puff_src[size], KPal.with_alpha(smoke_col, a))
