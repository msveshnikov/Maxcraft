class_name Style
## Colours, fonts and panels of the interface.

const TEXT := Color(1.0, 0.95, 0.89)
const DIM := Color(0.86, 0.72, 0.63)
const ORANGE := Color(1.0, 0.56, 0.2)
const RED := Color(1.0, 0.36, 0.26)
const GREEN := Color(0.47, 0.93, 0.5)
const IRON := Color(1.0, 0.68, 0.42)
const ICE := Color(0.66, 0.89, 1.0)
const ENERGY := Color(1.0, 0.88, 0.35)

static var _head: Font
static var _body: Font

static func head() -> Font:
	if _head == null:
		_head = load("res://assets/fonts/RussoOne-Regular.ttf")
	return _head

static func body() -> Font:
	if _body == null:
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Rubik.ttf")
		f.variation_opentype = {"wght": 500}
		_body = f
	return _body

static func box(bg: Color, edge: Color, w := 2, r := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(w)
	s.set_corner_radius_all(r)
	s.anti_aliasing_size = 0.8
	return s

static func panel(alpha := 0.86) -> StyleBoxFlat:
	return box(Color(0.13, 0.065, 0.045, alpha), Color(0.62, 0.30, 0.14, 0.9))

static func label(text: String, size: int, color := TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font != null else body())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02, 0.85))
	l.add_theme_constant_override("outline_size", maxi(size / 7, 2))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func icon(n: String) -> Texture2D:
	var p := "res://assets/ui/%s.png" % n
	return load(p) if ResourceLoader.exists(p) else null

## The largest size not above want at which the text fits the width.
static func fit(font: Font, text: String, want: int, width: float) -> int:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, want).x
	return want if w <= width else maxi(int(want * width / w), 9)
