class_name KTheme
extends RefCounted
## The interface theme, built in code: linen labels with stitched borders, walnut ink, madder and weld
## threads for emphasis, IM Fell English for titles, Alegreya Sans for the interface and Alegreya for the
## council's and the reeve's words. Icons (check boxes, slider knots, arrows) are drawn into small images.

static var _fonts := {}


static func font(name: String) -> Font:
	if not _fonts.has(name):
		var path := {
			"title": "res://assets/fonts/IMFeENsc28P.ttf",
			"ui": "res://assets/fonts/AlegreyaSans-Medium.ttf",
			"ui_bold": "res://assets/fonts/AlegreyaSans-Bold.ttf",
			"ui_regular": "res://assets/fonts/AlegreyaSans-Regular.ttf",
			"story": "res://assets/fonts/Alegreya[wght].ttf",
		}.get(name, "res://assets/fonts/AlegreyaSans-Medium.ttf") as String
		_fonts[name] = load(path)
	return _fonts[name]


static func box(fill: Color, thread: Color, margin: float = 10.0) -> KStitchBox:
	return KStitchBox.new(fill, thread, margin)


static func build() -> Theme:
	var th := Theme.new()
	th.default_font = font("ui")
	th.default_font_size = 17

	th.set_color("font_color", "Label", KPal.INK)
	th.set_constant("line_spacing", "Label", 1)

	# Panels.
	var panel := box(KPal.LINEN, KPal.MADDER, 14.0)
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_stylebox("panel", "Panel", panel)

	# Buttons.
	var normal := box(KPal.LINEN_SHADE, KPal.LINEN_DEEP, 8.0)
	normal.shadow_offset = Vector2(1.0, 2.0)
	normal.inset = 3.0
	var hover := box(KPal.LINEN, KPal.MADDER, 8.0)
	hover.shadow_offset = Vector2(1.0, 2.0)
	hover.inset = 3.0
	var pressed := box(KPal.OAT, KPal.WALNUT, 8.0)
	pressed.shadow_offset = Vector2(0.0, 1.0)
	pressed.inset = 3.0
	var disabled := box(KPal.with_alpha(KPal.LINEN_SHADE, 0.6), KPal.with_alpha(KPal.LINEN_DEEP, 0.4), 8.0)
	disabled.shadow = Color(0, 0, 0, 0)
	disabled.edge = KPal.with_alpha(KPal.WALNUT, 0.35)
	disabled.inset = 3.0
	var focus := box(Color(0, 0, 0, 0), KPal.WELD_DEEP, 8.0)
	focus.shadow = Color(0, 0, 0, 0)
	focus.edge_width = 0.0
	focus.weave = false
	focus.inset = 2.0
	for t in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		th.set_stylebox("normal", t, normal)
		th.set_stylebox("hover", t, hover)
		th.set_stylebox("pressed", t, pressed)
		th.set_stylebox("hover_pressed", t, pressed)
		th.set_stylebox("disabled", t, disabled)
		th.set_stylebox("focus", t, focus)
		th.set_color("font_color", t, KPal.INK)
		th.set_color("font_hover_color", t, KPal.MADDER_DEEP)
		th.set_color("font_pressed_color", t, KPal.INK)
		th.set_color("font_hover_pressed_color", t, KPal.INK)
		th.set_color("font_focus_color", t, KPal.INK)
		th.set_color("font_disabled_color", t, KPal.with_alpha(KPal.INK_SOFT, 0.6))
		th.set_constant("h_separation", t, 8)
	# Check boxes are plain text with a stitched square.
	var flat := StyleBoxEmpty.new()
	flat.content_margin_left = 4
	flat.content_margin_right = 4
	flat.content_margin_top = 4
	flat.content_margin_bottom = 4
	for t in ["CheckBox", "CheckButton"]:
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			th.set_stylebox(s, t, flat)
	th.set_icon("checked", "CheckBox", _check_icon(true))
	th.set_icon("unchecked", "CheckBox", _check_icon(false))
	th.set_icon("checked_disabled", "CheckBox", _check_icon(true))
	th.set_icon("unchecked_disabled", "CheckBox", _check_icon(false))
	th.set_icon("arrow", "OptionButton", _arrow_icon())

	# Text fields.
	var field := box(KPal.with_alpha(KPal.SNOW, 1.0), KPal.LINEN_DARK, 8.0)
	field.shadow = Color(0, 0, 0, 0)
	field.weave = false
	var field_focus := box(KPal.SNOW, KPal.MADDER, 8.0)
	field_focus.shadow = Color(0, 0, 0, 0)
	field_focus.weave = false
	th.set_stylebox("normal", "LineEdit", field)
	th.set_stylebox("focus", "LineEdit", field_focus)
	th.set_stylebox("read_only", "LineEdit", field)
	th.set_color("font_color", "LineEdit", KPal.INK)
	th.set_color("caret_color", "LineEdit", KPal.MADDER)
	th.set_color("selection_color", "LineEdit", KPal.with_alpha(KPal.WELD, 0.5))
	th.set_color("font_placeholder_color", "LineEdit", KPal.INK_SOFT)

	# Sliders: a walnut cord with a madder knot.
	var groove := StyleBoxFlat.new()
	groove.bg_color = KPal.LINEN_DARK
	groove.content_margin_top = 2
	groove.content_margin_bottom = 2
	var groove_fill := StyleBoxFlat.new()
	groove_fill.bg_color = KPal.MADDER_LIGHT
	groove_fill.content_margin_top = 2
	groove_fill.content_margin_bottom = 2
	th.set_stylebox("slider", "HSlider", groove)
	th.set_stylebox("grabber_area", "HSlider", groove_fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", groove_fill)
	th.set_icon("grabber", "HSlider", _knot_icon(KPal.MADDER))
	th.set_icon("grabber_highlight", "HSlider", _knot_icon(KPal.MADDER_LIGHT))
	th.set_icon("grabber_disabled", "HSlider", _knot_icon(KPal.LINEN_DEEP))
	th.set_icon("tick", "HSlider", ImageTexture.new())

	# Popups and tooltips.
	var pop := box(KPal.LINEN, KPal.MADDER, 8.0)
	th.set_stylebox("panel", "PopupMenu", pop)
	var pop_hover := StyleBoxFlat.new()
	pop_hover.bg_color = KPal.with_alpha(KPal.WELD_PALE, 0.8)
	th.set_stylebox("hover", "PopupMenu", pop_hover)
	th.set_color("font_color", "PopupMenu", KPal.INK)
	th.set_color("font_hover_color", "PopupMenu", KPal.INK)
	th.set_color("font_separator_color", "PopupMenu", KPal.INK_SOFT)
	th.set_icon("radio_checked", "PopupMenu", _knot_icon(KPal.MADDER))
	th.set_icon("radio_unchecked", "PopupMenu", ImageTexture.new())
	th.set_icon("checked", "PopupMenu", _check_icon(true))
	th.set_icon("unchecked", "PopupMenu", _check_icon(false))
	var tip := box(KPal.LINEN, KPal.WALNUT_LIGHT, 8.0)
	th.set_stylebox("panel", "TooltipPanel", tip)
	th.set_color("font_color", "TooltipLabel", KPal.INK)
	th.set_font("font", "TooltipLabel", font("ui_regular"))
	th.set_font_size("font_size", "TooltipLabel", 15)

	# Scroll bars: a thin walnut cord.
	var sb_back := StyleBoxFlat.new()
	sb_back.bg_color = KPal.with_alpha(KPal.LINEN_DARK, 0.6)
	sb_back.content_margin_left = 4
	sb_back.content_margin_right = 4
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = KPal.WALNUT_LIGHT
	sb_grab.content_margin_left = 4
	sb_grab.content_margin_right = 4
	var sb_grab_hi := StyleBoxFlat.new()
	sb_grab_hi.bg_color = KPal.MADDER
	for t in ["VScrollBar", "HScrollBar"]:
		th.set_stylebox("scroll", t, sb_back)
		th.set_stylebox("grabber", t, sb_grab)
		th.set_stylebox("grabber_highlight", t, sb_grab_hi)
		th.set_stylebox("grabber_pressed", t, sb_grab_hi)

	# Separators: a running stitch.
	var sep := KStitchBox.new(KPal.LINEN, KPal.LINEN_DEEP, 0.0)
	sep.only_line = true
	sep.content_margin_top = 4
	sep.content_margin_bottom = 4
	th.set_stylebox("separator", "HSeparator", sep)
	th.set_constant("separation", "HSeparator", 10)

	# Progress bars (build progress, needs).
	var pb_back := StyleBoxFlat.new()
	pb_back.bg_color = KPal.LINEN_DARK
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = KPal.WELD_DEEP
	th.set_stylebox("background", "ProgressBar", pb_back)
	th.set_stylebox("fill", "ProgressBar", pb_fill)
	th.set_color("font_color", "ProgressBar", KPal.INK)

	# Named variations.
	th.set_type_variation("TitleLabel", "Label")
	th.set_font("font", "TitleLabel", font("title"))
	th.set_font_size("font_size", "TitleLabel", 30)
	th.set_color("font_color", "TitleLabel", KPal.INK)
	th.set_type_variation("HeadLabel", "Label")
	th.set_font("font", "HeadLabel", font("title"))
	th.set_font_size("font_size", "HeadLabel", 22)
	th.set_color("font_color", "HeadLabel", KPal.MADDER_DEEP)
	th.set_type_variation("StoryLabel", "Label")
	th.set_font("font", "StoryLabel", font("story"))
	th.set_font_size("font_size", "StoryLabel", 18)
	th.set_type_variation("SmallLabel", "Label")
	th.set_font("font", "SmallLabel", font("ui_regular"))
	th.set_font_size("font_size", "SmallLabel", 14)
	th.set_color("font_color", "SmallLabel", KPal.INK_SOFT)
	th.set_type_variation("BoldLabel", "Label")
	th.set_font("font", "BoldLabel", font("ui_bold"))
	th.set_type_variation("StatLabel", "Label")
	th.set_font("font", "StatLabel", font("ui_bold"))
	th.set_font_size("font_size", "StatLabel", 18)
	th.set_type_variation("ToolButton", "Button")
	th.set_font_size("font_size", "ToolButton", 15)
	var bar := box(KPal.LINEN, KPal.MADDER, 6.0)
	bar.inset = 3.0
	th.set_type_variation("BarPanel", "PanelContainer")
	th.set_stylebox("panel", "BarPanel", bar)
	var card := box(KPal.LINEN, KPal.WOAD, 18.0)
	card.inset = 6.0
	th.set_type_variation("CardPanel", "PanelContainer")
	th.set_stylebox("panel", "CardPanel", card)
	var note := box(KPal.WELD_PALE.lerp(KPal.LINEN, 0.55), KPal.WALNUT, 14.0)
	th.set_type_variation("NotePanel", "PanelContainer")
	th.set_stylebox("panel", "NotePanel", note)
	var chip := box(KPal.LINEN_SHADE, Color(0, 0, 0, 0), 4.0)
	chip.shadow = Color(0, 0, 0, 0)
	chip.weave = false
	chip.edge = KPal.LINEN_DEEP
	th.set_type_variation("ChipPanel", "PanelContainer")
	th.set_stylebox("panel", "ChipPanel", chip)
	return th


static func _image(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


## A soft-edged disc: coverage of a pixel by a circle, for anti-aliased icons.
static func _cover(x: float, y: float, cx: float, cy: float, r: float) -> float:
	var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
	return clampf(r - d + 0.5, 0.0, 1.0)


static func _knot_icon(col: Color) -> ImageTexture:
	var s := 18
	var img := _image(s, s)
	for y in s:
		for x in s:
			var a := _cover(x, y, 9.0, 9.0, 7.5)
			var inner := _cover(x, y, 7.5, 7.5, 2.5)
			var c := col.lerp(col.lightened(0.3), inner)
			var ring := clampf(a - _cover(x, y, 9.0, 9.0, 6.5), 0.0, 1.0)
			c = c.lerp(KPal.WALNUT_DARK, ring)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return ImageTexture.create_from_image(img)


static func _check_icon(on: bool) -> ImageTexture:
	var s := 20
	var img := _image(s, s)
	for y in s:
		for x in s:
			var border := x <= 1 or y <= 1 or x >= s - 2 or y >= s - 2
			var c := KPal.SNOW
			if border:
				c = KPal.WALNUT
			if on:
				var fx := float(x) + 0.5
				var fy := float(y) + 0.5
				var d1 := absf(fx - fy) / sqrt(2.0)
				var d2 := absf(fx + fy - float(s)) / sqrt(2.0)
				var inside := fx > 4.0 and fx < float(s) - 4.0 and fy > 4.0 and fy < float(s) - 4.0
				if inside and (d1 < 1.4 or d2 < 1.4):
					c = KPal.MADDER
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _arrow_icon() -> ImageTexture:
	var w := 14
	var h := 10
	var img := _image(w, h)
	for y in h:
		for x in w:
			var fx := float(x) + 0.5
			var fy := float(y) + 0.5
			var half := (float(h) - fy) * 0.7
			var a := clampf(half - absf(fx - float(w) * 0.5) + 0.5, 0.0, 1.0) if fy > 2.0 else 0.0
			img.set_pixel(x, y, Color(KPal.WALNUT.r, KPal.WALNUT.g, KPal.WALNUT.b, a))
	return ImageTexture.create_from_image(img)
