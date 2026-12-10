class_name UITheme
extends RefCounted

const INK = Color("f6e4ba")
const PANEL = Color("f4ead2")
const RAISED = Color("e5c893")
const PAPER = Color("36281c")
const WOOD_DARK = Color("2b211b")
const COPPER = Color("a87c47")
const PAPER_CARD = Color("f4ead2")
const SLOT_BG = Color("e3d0ab")
const INK_DARK = Color("36281c")
const MUTED = Color("7a6144")
const GOLD = Color("a26b2d")
const GREEN = Color("39714a")
const RED = Color("a34838")
const LINE = Color("b58a55")
const ACCENT = Color("3b6e4c")
static var icons: Dictionary = {}

static func make() -> Theme:
	var t = Theme.new()
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC", "Hiragino Sans GB", "Arial"])
	font.font_weight = 500
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.hinting = TextServer.HINTING_NORMAL
	font.oversampling = 2.0
	t.default_font = font
	t.default_font_size = 19
	t.set_color("font_color", "Label", PAPER)
	t.set_constant("line_spacing", "Label", 5)
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, box(RAISED, 8, 12))
		t.set_stylebox("hover", kind, box(Color("f5dca5"), 0, 12, GOLD))
		t.set_stylebox("pressed", kind, box(Color("c9aa76"), 0, 12, GOLD))
		t.set_stylebox("disabled", kind, box(Color("ddcea9"), 0, 12))
		t.set_stylebox("focus", kind, focus_box())
		t.set_color("font_color", kind, PAPER)
		t.set_color("font_hover_color", kind, PAPER)
		t.set_color("font_focus_color", kind, PAPER)
		t.set_color("icon_focus_color", kind, GOLD)
		t.set_color("font_pressed_color", kind, PAPER)
		t.set_color("font_disabled_color", kind, Color("988567"))
		t.set_color("icon_normal_color", kind, GOLD)
		t.set_color("icon_disabled_color", kind, Color("988567"))
		t.set_constant("h_separation", kind, 9)
		t.set_constant("icon_max_width", kind, 22)
	t.set_stylebox("normal", "LineEdit", box(INK, 6, 10, LINE))
	t.set_stylebox("focus", "LineEdit", box(INK, 6, 10, GOLD))
	t.set_color("font_color", "LineEdit", PAPER)
	t.set_stylebox("panel", "PopupMenu", box(PANEL, 8, 10, LINE))
	t.set_color("font_color", "PopupMenu", PAPER)
	t.set_stylebox("panel", "TooltipPanel", box(PAPER, 6, 12))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font_size("font_size", "TooltipLabel", 17)
	t.set_stylebox("background", "ProgressBar", box(INK, 4, 0))
	t.set_stylebox("fill", "ProgressBar", box(GREEN, 4, 0))
	return t

static func box(color: Color, radius: int = 12, padding: int = 18, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(padding)
	s.border_color = border if border.a > 0 else LINE
	s.set_border_width_all(2)
	if color.a > 0:
		s.shadow_color = Color(0.06, 0.04, 0.03, 0.42)
		s.shadow_offset = Vector2(0, 4)
		s.shadow_size = 3
	return s

static func focus_box() -> StyleBoxFlat:
	var s = box(Color.TRANSPARENT, 8, 0, GOLD)
	s.set_border_width_all(2)
	return s

static func icon(name: String) -> Texture2D:
	if not icons.has(name):
		icons[name] = load("res://assets/icons/%s.svg" % name)
	return icons[name]

static func picture(name: String, minimum: Vector2) -> Control:
	var p = PixelArt.new()
	p.kind = name
	p.custom_minimum_size = minimum
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func money(cents: float, signed_value: bool = false) -> String:
	return ("%+.2f" if signed_value else "¥%.2f") % (cents / 100.0)


static func rarity_color(tier: int) -> Color:
	return Color(["8d7b66", "3f8c5b", "3b79ab", "c47d28", "9b52c7"][clampi(tier - 1, 0, 4)])
