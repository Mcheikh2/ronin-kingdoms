class_name KPal
extends RefCounted
## The thread box: every colour of the tapestry. Linen ground, wool threads dyed with madder, woad, weld,
## walnut hulls and sage, as a medieval embroiderer would have had them. Nothing else is used on screen.

const LINEN := Color("e8dcc0")
const LINEN_SHADE := Color("d8c9a7")
const LINEN_DARK := Color("bfae8a")
const LINEN_DEEP := Color("a8946c")

const MADDER := Color("a8362a")
const MADDER_LIGHT := Color("c9574a")
const MADDER_DEEP := Color("7a2219")

const WOAD := Color("3e5c7e")
const WOAD_LIGHT := Color("6f8ca8")
const WOAD_PALE := Color("a9bccb")
const WOAD_DEEP := Color("2a3f5a")

const WELD := Color("d9b23a")
const WELD_PALE := Color("e6cb6e")
const WELD_DEEP := Color("a9831c")

const WALNUT := Color("5b4030")
const WALNUT_DARK := Color("3b2a20")
const WALNUT_LIGHT := Color("8a6a4e")

const SAGE := Color("8a9a6b")
const SAGE_DARK := Color("5e6e48")
const SAGE_LIGHT := Color("aebb8d")
const MOSS := Color("4f6b3a")
const MOSS_DEEP := Color("36502a")

const OAT := Color("cdb77a")
const HEATHER := Color("8e6e7a")
const SLATE := Color("7d7a72")
const SLATE_LIGHT := Color("a29e94")
const SNOW := Color("f4f1e8")
const SMOKE := Color("cfc8bc")
const INK := Color("3b2a20")
const INK_SOFT := Color("6b5643")

## Thread colour per storage class and per good (for chips, arrows and chart lines).
const GOOD_COLOR: Array[Color] = [
	Color("cdb77a"),  # grain: oat
	Color("e6dcc4"),  # flour: pale linen
	Color("b9894e"),  # bread: baked walnut-weld
	Color("6f8ca8"),  # fish: woad light
	Color("8a6a4e"),  # logs: walnut light
	Color("d9b23a"),  # planks: weld
	Color("7d7a72"),  # stone: slate
	Color("b0703a"),  # clay: ochre
	Color("a8362a"),  # pottery: madder
	Color("a9831c"),  # ale: weld deep
]

## Guild colours: farmers sage, crafts walnut, merchants woad, commons madder.
const FACTION_COLOR: Array[Color] = [Color("5e6e48"), Color("8a6a4e"), Color("3e5c7e"), Color("a8362a")]


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)
