class_name KGroundView
extends Sprite2D
## The valley floor: a sprite whose texture is the per-tile data image (one texel per tile) and whose
## shader embroiders it. The data image is rebuilt from the terrain when trees change; season, snow and
## flood are uniforms, so a new day costs one small upload.

const TILE := 24.0

var sim: KSim
var _data := Image.new()
var _aux := Image.new()
var _tex: ImageTexture
var _aux_tex: ImageTexture
var _mat: ShaderMaterial
var _flood_shown := 0.0
var _snow_shown := 0.0
var _season_shown := 0.0
var _last_day := -1


func _init() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/ground.gdshader")
	material = _mat


func bind(s: KSim) -> void:
	sim = s
	var t := sim.terrain
	scale = Vector2(TILE, TILE)
	_build_images()
	_tex = ImageTexture.create_from_image(_data)
	_aux_tex = ImageTexture.create_from_image(_aux)
	texture = _tex
	_mat.set_shader_parameter("data_tex", _tex)
	_mat.set_shader_parameter("aux_tex", _aux_tex)
	_mat.set_shader_parameter("map_size", Vector2(t.w, t.h))
	_mat.set_shader_parameter("tile_px", TILE)
	_mat.set_shader_parameter("flow_dir", -1.0 if t.river_axis_flip else 1.0)
	_last_day = sim.day
	settle()


## Show the current day's season, snow and flood at once instead of easing towards them.
func settle() -> void:
	_season_shown = _season_value()
	_snow_shown = sim.weather.snow
	_flood_shown = 1.0 if sim.weather.flooding(sim.day) else 0.0
	_push_uniforms()


func set_show_fertility(on: bool) -> void:
	_mat.set_shader_parameter("show_fertility", 1.0 if on else 0.0)


func _season_value() -> float:
	return float(KDefs.season_of(sim.day)) + float(KDefs.day_in_season(sim.day)) / float(KDefs.DAYS_PER_SEASON) * 0.35


func _process(delta: float) -> void:
	if sim == null:
		return
	if sim.day != _last_day:
		# Play moves at most three days a frame; a longer jump (days stepped at once by the screenshot
		# tour or the debug key) would otherwise ease for seconds from a season long gone.
		var jumped := absi(sim.day - _last_day) > 3
		_last_day = sim.day
		_refresh_trees()
		if jumped:
			settle()
			return
	var k := clampf(delta * 1.5, 0.0, 1.0)
	_season_shown = _approach_season(_season_shown, _season_value(), k)
	_snow_shown = lerpf(_snow_shown, sim.weather.snow, k)
	_flood_shown = lerpf(_flood_shown, 1.0 if sim.weather.flooding(sim.day) else 0.0, k * 0.6)
	_push_uniforms()


func _approach_season(cur: float, target: float, k: float) -> float:
	var d := target - cur
	if d < -2.0:
		d += 4.0
	elif d > 2.0:
		d -= 4.0
	return fposmod(cur + d * k, 4.0)


func _push_uniforms() -> void:
	_mat.set_shader_parameter("season_t", _season_shown)
	_mat.set_shader_parameter("snow", _snow_shown)
	_mat.set_shader_parameter("flood", _flood_shown)
	_mat.set_shader_parameter("drought", 1.0 if sim.weather.drought(sim.day) else 0.0)
	_mat.set_shader_parameter("time_s", float(Time.get_ticks_msec() % 1000000) / 1000.0)


func _build_images() -> void:
	var t := sim.terrain
	var n := t.w * t.h
	var lo := INF
	var hi := -INF
	for i in n:
		lo = minf(lo, t.elev[i])
		hi = maxf(hi, t.elev[i])
	var span := maxf(1.0, hi - lo)
	var a := PackedByteArray()
	a.resize(n * 4)
	var b := PackedByteArray()
	b.resize(n * 4)
	for i in n:
		var o := i * 4
		a[o] = t.ground[i]
		a[o + 1] = t.forest[i] * 20
		a[o + 2] = int(clampf((t.elev[i] - lo) / span, 0.0, 1.0) * 255.0)
		a[o + 3] = t.water[i] | (4 if t.flood_zone[i] == 1 else 0)
		b[o] = int(clampf(t.fertility[i], 0.0, 1.0) * 255.0)
		b[o + 1] = int(clampf(t.clay[i], 0.0, 1.0) * 255.0)
		b[o + 2] = int(clampf(t.stone[i], 0.0, 1.0) * 255.0)
		b[o + 3] = int(clampf(t.fish[i], 0.0, 1.0) * 255.0)
	_data = Image.create_from_data(t.w, t.h, false, Image.FORMAT_RGBA8, a)
	_aux = Image.create_from_data(t.w, t.h, false, Image.FORMAT_RGBA8, b)


## Trees fall and grow back every day, and tiles are cleared for roads and buildings.
func _refresh_trees() -> void:
	var t := sim.terrain
	var a := _data.get_data()
	var changed := false
	for i in t.w * t.h:
		var o := i * 4
		var g := t.forest[i] * 20
		if a[o + 1] != g or a[o] != t.ground[i]:
			a[o + 1] = g
			a[o] = t.ground[i]
			changed = true
	if changed:
		_data = Image.create_from_data(t.w, t.h, false, Image.FORMAT_RGBA8, a)
		_tex.update(_data)
