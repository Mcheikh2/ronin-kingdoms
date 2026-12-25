class_name KRoads
extends RefCounted
## The road grid (1 = road, 2 = bridge over water), its connected components, breadth-first distance over
## roads, and an AStarGrid2D over road tiles for walker paths. Distances are counted in road tiles.

var w: int = 0
var h: int = 0
var road := PackedByteArray()
## Component label per road tile (0 = not a road); recomputed when roads change.
var comp := PackedInt32Array()
var astar := AStarGrid2D.new()
## Bumped on every change, so views and caches know when to refresh.
var revision: int = 0
var _comp_dirty := true
# Scratch for breadth-first searches (stamp array avoids clearing a full map per search).
var _stamp := PackedInt32Array()
var _dist := PackedInt32Array()
var _stamp_id: int = 0


func setup(width: int, height: int) -> void:
	w = width
	h = height
	road = PackedByteArray()
	road.resize(w * h)
	comp = PackedInt32Array()
	comp.resize(w * h)
	_stamp = PackedInt32Array()
	_stamp.resize(w * h)
	_dist = PackedInt32Array()
	_dist.resize(w * h)
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, w, h)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()
	astar.fill_solid_region(Rect2i(0, 0, w, h), true)
	_comp_dirty = true
	revision += 1


func is_road(i: int) -> bool:
	return road[i] != 0


func set_road(i: int, kind: int) -> void:
	road[i] = kind
	astar.set_point_solid(Vector2i(i % w, i / w), kind == 0)
	_comp_dirty = true
	revision += 1


## Rebuild the AStarGrid2D and components from the road array (after loading a save).
func rebuild() -> void:
	astar.fill_solid_region(Rect2i(0, 0, w, h), true)
	for i in w * h:
		if road[i] != 0:
			astar.set_point_solid(Vector2i(i % w, i / w), false)
	_comp_dirty = true
	revision += 1


func component(i: int) -> int:
	if _comp_dirty:
		_label_components()
	return comp[i]


func _label_components() -> void:
	comp.fill(0)
	var label := 0
	var queue := PackedInt32Array()
	for s in w * h:
		if road[s] == 0 or comp[s] != 0:
			continue
		label += 1
		comp[s] = label
		queue.clear()
		queue.append(s)
		var head := 0
		while head < queue.size():
			var i := queue[head]
			head += 1
			var x := i % w
			var y := i / w
			if x > 0 and road[i - 1] != 0 and comp[i - 1] == 0:
				comp[i - 1] = label
				queue.append(i - 1)
			if x < w - 1 and road[i + 1] != 0 and comp[i + 1] == 0:
				comp[i + 1] = label
				queue.append(i + 1)
			if y > 0 and road[i - w] != 0 and comp[i - w] == 0:
				comp[i - w] = label
				queue.append(i - w)
			if y < h - 1 and road[i + w] != 0 and comp[i + w] == 0:
				comp[i + w] = label
				queue.append(i + w)
	_comp_dirty = false


## First road tile next to a rectangle (scanned below, right, left, above, in a fixed order); -1 if none.
## With `want_comp` >= 0 only road tiles of that connected component count.
func access_tile(x: int, y: int, rw: int, rh: int, want_comp: int = -1) -> int:
	if y + rh < h:
		for xx in range(x, x + rw):
			var i := (y + rh) * w + xx
			if xx >= 0 and xx < w and _usable(i, want_comp):
				return i
	if x + rw < w:
		for yy in range(y, y + rh):
			var i := yy * w + x + rw
			if yy >= 0 and yy < h and _usable(i, want_comp):
				return i
	if x - 1 >= 0:
		for yy in range(y, y + rh):
			var i := yy * w + x - 1
			if yy >= 0 and yy < h and _usable(i, want_comp):
				return i
	if y - 1 >= 0:
		for xx in range(x, x + rw):
			var i := (y - 1) * w + xx
			if xx >= 0 and xx < w and _usable(i, want_comp):
				return i
	return -1


func _usable(i: int, want_comp: int) -> bool:
	if road[i] == 0:
		return false
	return want_comp < 0 or component(i) == want_comp


## Breadth-first distances over roads from `sources` (road tile indices), up to `max_dist`.
## Returns a full-map array: distance in road tiles, or -1 where unreachable or not a road.
func distance_field(sources: PackedInt32Array, max_dist: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(w * h)
	out.fill(-1)
	var queue := PackedInt32Array()
	for s in sources:
		if s >= 0 and road[s] != 0 and out[s] != 0:
			out[s] = 0
			queue.append(s)
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var nd := out[i] + 1
		if nd > max_dist:
			continue
		var x := i % w
		var y := i / w
		if x > 0 and road[i - 1] != 0 and out[i - 1] < 0:
			out[i - 1] = nd
			queue.append(i - 1)
		if x < w - 1 and road[i + 1] != 0 and out[i + 1] < 0:
			out[i + 1] = nd
			queue.append(i + 1)
		if y > 0 and road[i - w] != 0 and out[i - w] < 0:
			out[i - w] = nd
			queue.append(i - w)
		if y < h - 1 and road[i + w] != 0 and out[i + w] < 0:
			out[i + w] = nd
			queue.append(i + w)
	return out


## Road tiles reachable from `source` in increasing distance (ties in a fixed order), up to `max_dist`.
## Fills `out_tiles` and `out_dist` (cleared first). Uses shared scratch, so it allocates no map array.
func ring_search(source: int, max_dist: int, out_tiles: PackedInt32Array, out_dist: PackedInt32Array) -> void:
	out_tiles.clear()
	out_dist.clear()
	if source < 0 or road[source] == 0:
		return
	_stamp_id += 1
	var sid := _stamp_id
	_stamp[source] = sid
	_dist[source] = 0
	out_tiles.append(source)
	out_dist.append(0)
	var head := 0
	while head < out_tiles.size():
		var i := out_tiles[head]
		head += 1
		var nd := _dist[i] + 1
		if nd > max_dist:
			continue
		var x := i % w
		var y := i / w
		for k in 4:
			var j := i
			if k == 0:
				if x >= w - 1:
					continue
				j = i + 1
			elif k == 1:
				if x <= 0:
					continue
				j = i - 1
			elif k == 2:
				if y >= h - 1:
					continue
				j = i + w
			else:
				if y <= 0:
					continue
				j = i - w
			if road[j] != 0 and _stamp[j] != sid:
				_stamp[j] = sid
				_dist[j] = nd
				out_tiles.append(j)
				out_dist.append(nd)


## Road distance between two road tiles (breadth-first), or -1 when not connected within `max_dist`.
func road_distance(a: int, b: int, max_dist: int = 100000) -> int:
	if a < 0 or b < 0 or road[a] == 0 or road[b] == 0:
		return -1
	if a == b:
		return 0
	var tiles := PackedInt32Array()
	var dist := PackedInt32Array()
	ring_search(a, max_dist, tiles, dist)
	for k in tiles.size():
		if tiles[k] == b:
			return dist[k]
	return -1


## Tile path along roads from road tile a to road tile b (AStarGrid2D); empty when not connected.
func path(a: int, b: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if a < 0 or b < 0 or road[a] == 0 or road[b] == 0:
		return out
	if component(a) != component(b):
		return out
	var ids: Array[Vector2i] = astar.get_id_path(Vector2i(a % w, a / w), Vector2i(b % w, b / w))
	for p in ids:
		out.append(Vector2(p))
	return out
