class_name KWeatherFx
extends Control
## Rain as slanting running stitches and snow as falling cross stitches, drawn over the map in screen
## space. Positions come from a hash of the flake's index and the time, so nothing is allocated per frame.

var sim: KSim
var intensity_override := -1.0   ## tests and the capture tour can force a strength
var _time := 0.0
var _shown := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_time += delta
	if sim == null:
		_shown = 0.0
		return
	var target := 0.0
	match sim.weather.today:
		KWeather.RAIN:
			target = 0.55
		KWeather.STORM:
			target = 1.0
		KWeather.SNOW:
			target = 0.7
	if intensity_override >= 0.0:
		target = intensity_override
	_shown = lerpf(_shown, target, clampf(delta * 1.5, 0.0, 1.0))
	if _shown > 0.01 or target > 0.0:
		queue_redraw()


func _hash(n: int) -> float:
	var x := (n * 374761393 + 668265263) & 0x7FFFFFFF
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7FFFFFFF
	return float(x & 0xFFFF) / 65535.0


func _draw() -> void:
	if sim == null or _shown < 0.02:
		return
	var w := size.x
	var h := size.y
	var snowing := sim.weather.today == KWeather.SNOW
	if snowing:
		var n := int(160.0 * _shown)
		for k in n:
			var sx := _hash(k * 3 + 1)
			var sy := _hash(k * 3 + 2)
			var sp := 0.04 + _hash(k * 3 + 3) * 0.05
			var y := fposmod(sy + _time * sp, 1.0) * (h + 20.0) - 10.0
			var x := fposmod(sx * w + sin(_time * 0.8 + float(k)) * 14.0 + _time * 10.0, w)
			var r := 2.0 + _hash(k * 7) * 2.2
			KStitch.cross(self, Vector2(x, y), r, KPal.with_alpha(KPal.SNOW, 0.9), 1.4)
	else:
		var n := int(240.0 * _shown)
		var slant := Vector2(-0.35, 1.0).normalized()
		for k in n:
			var sx := _hash(k * 3 + 1)
			var sy := _hash(k * 3 + 2)
			var sp := 0.9 + _hash(k * 3 + 3) * 0.6
			var y := fposmod(sy + _time * sp, 1.0) * (h + 60.0) - 30.0
			var x := fposmod(sx * (w + 200.0) - y * 0.35, w + 200.0) - 100.0
			var p := Vector2(x, y)
			draw_line(p, p + slant * 16.0, KPal.with_alpha(KPal.WOAD_LIGHT, 0.55), 1.4, true)
	# A wash over the whole view: greyer in rain, paler in snow.
	var wash := KPal.with_alpha(KPal.SNOW if snowing else KPal.WOAD_PALE, 0.10 * _shown)
	draw_rect(Rect2(Vector2.ZERO, size), wash)
