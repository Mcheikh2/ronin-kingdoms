class_name KTerrain
extends RefCounted
## The valley as typed arrays, one value per tile, row-major (i = y * w + x). Made by KValleyGen from a
## Ronin WorldKit world. Only `forest` changes during play (felling and regrowth).

const MAX_TREES := 12

var w: int = 0
var h: int = 0
var seed_value: int = 0
var name: String = ""
var elev := PackedFloat32Array()       ## metres
var slope := PackedFloat32Array()      ## rise over run
var water := PackedByteArray()         ## 0 land, 1 river, 2 lake
var ground := PackedByteArray()        ## KDefs.G_* class
var fertility := PackedFloat32Array()  ## 0..1
var forest := PackedByteArray()        ## standing trees, 0..MAX_TREES (mutable)
var forest_max := PackedByteArray()    ## what the tile grows back to
var stone := PackedFloat32Array()      ## 0..1
var clay := PackedFloat32Array()       ## 0..1
var fish := PackedFloat32Array()       ## 0..1 on water tiles
var flood_zone := PackedByteArray()    ## 1 = floods in a spring flood
var green := Vector2i(-1, -1)          ## top-left tile of the village green
var entry := Vector2i(-1, -1)          ## map-edge tile of the old road
var old_road := PackedInt32Array()     ## tile indices of the old road, green to edge
var river_axis_flip := false           ## true when the river flows west (for the picture only)


func size() -> int:
	return w * h


func idx(x: int, y: int) -> int:
	return y * w + x


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func is_water(i: int) -> bool:
	return water[i] != 0


## A tile buildings may stand on (roads may also cross water as bridges).
func is_buildable(i: int, allow_steep: bool = false) -> bool:
	if water[i] != 0:
		return false
	if not allow_steep and slope[i] > 0.32:
		return false
	return true


## Mean of a float layer over a rectangle grown by `pad` tiles (clipped to the map).
func rect_mean(layer: PackedFloat32Array, x: int, y: int, rw: int, rh: int, pad: int = 0) -> float:
	var s := 0.0
	var n := 0
	for yy in range(maxi(0, y - pad), mini(h, y + rh + pad)):
		for xx in range(maxi(0, x - pad), mini(w, x + rw + pad)):
			s += layer[yy * w + xx]
			n += 1
	return s / float(n) if n > 0 else 0.0


## True when any tile of the rectangle grown by one touches water.
func touches_water(x: int, y: int, rw: int, rh: int) -> bool:
	for yy in range(maxi(0, y - 1), mini(h, y + rh + 1)):
		for xx in range(maxi(0, x - 1), mini(w, x + rw + 1)):
			if water[yy * w + xx] != 0:
				return true
	return false


## Standing trees within `radius` tiles of a point.
func trees_near(cx: int, cy: int, radius: int) -> int:
	var total := 0
	var r2 := radius * radius
	for yy in range(maxi(0, cy - radius), mini(h, cy + radius + 1)):
		for xx in range(maxi(0, cx - radius), mini(w, cx + radius + 1)):
			var dx := xx - cx
			var dy := yy - cy
			if dx * dx + dy * dy <= r2:
				total += forest[yy * w + xx]
	return total


## Fell up to `count` trees within `radius`, nearest rings first, in a fixed scan order. Returns trees felled.
func fell_near(cx: int, cy: int, radius: int, count: int) -> int:
	var left := count
	for r in range(0, radius + 1):
		if left <= 0:
			break
		for yy in range(maxi(0, cy - r), mini(h, cy + r + 1)):
			for xx in range(maxi(0, cx - r), mini(w, cx + r + 1)):
				if maxi(absi(xx - cx), absi(yy - cy)) != r:
					continue
				var i := yy * w + xx
				var t: int = forest[i]
				if t > 0 and left > 0:
					var take := mini(t, left)
					forest[i] = t - take
					left -= take
	return count - left


## Plant up to `count` trees within `radius` on felled forest tiles (below their natural density), nearest
## rings first, in a fixed scan order. Returns trees planted. Woodcutters replant what they fell.
func plant_near(cx: int, cy: int, radius: int, count: int) -> int:
	var left := count
	for r in range(0, radius + 1):
		if left <= 0:
			break
		for yy in range(maxi(0, cy - r), mini(h, cy + r + 1)):
			for xx in range(maxi(0, cx - r), mini(w, cx + r + 1)):
				if left <= 0 or maxi(absi(xx - cx), absi(yy - cy)) != r:
					continue
				var i := yy * w + xx
				if forest[i] < forest_max[i]:
					forest[i] += 1
					left -= 1
	return count - left


## Regrow one tree on every tile of a band of rows, rotating through the map `rows_per_day` rows a day.
## Built tiles have forest_max 0 (see clear_tile), so they never regrow.
func regrow(day: int, rows_per_day: int = 3) -> void:
	var y0 := (day * rows_per_day) % h
	for k in rows_per_day:
		var y := (y0 + k) % h
		var row := y * w
		for x in w:
			var i := row + x
			if forest[i] < forest_max[i]:
				forest[i] += 1


## Clear a tile for a road or a building: its trees are felled for good.
func clear_tile(i: int) -> void:
	forest[i] = 0
	forest_max[i] = 0
	if ground[i] == KDefs.G_FOREST:
		ground[i] = KDefs.G_MEADOW
