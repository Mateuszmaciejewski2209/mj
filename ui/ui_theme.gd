class_name UiTheme
## Wspólny wygląd okienek (menu, kreator): ciemne panele z pikselowymi ramkami i złotym
## podświetleniem, napisy z obrysem jak w grze.

const GOLD := Color("e3c26b")
const TEXT := Color("e8e4dc")
const MUTED := Color("a8a2b0")
const BG := Color("2a2233")
const BORDER := Color("5a4a66")


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	var outline := HumanoidArt.OUTLINE

	t.set_stylebox("normal", "Button", box(BG, BORDER))
	t.set_stylebox("hover", "Button", box(Color("3a2f48"), GOLD))
	t.set_stylebox("pressed", "Button", box(Color("1e1826"), GOLD))
	t.set_stylebox("disabled", "Button", box(Color("221c29"), Color("3a3342")))
	var focus := box(Color(0, 0, 0, 0), GOLD)
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color("ffe9a8"))
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", Color("ffe9a8"))
	t.set_color("font_disabled_color", "Button", Color("6a6470"))
	t.set_color("font_outline_color", "Button", outline)
	t.set_constant("outline_size", "Button", 4)

	t.set_stylebox("normal", "LineEdit", box(Color("16121c"), BORDER))
	t.set_stylebox("focus", "LineEdit", box(Color("16121c"), GOLD))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", GOLD)

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", outline)
	t.set_constant("outline_size", "Label", 4)

	t.set_stylebox("panel", "PanelContainer", box(Color(0.07, 0.05, 0.1, 0.9), BORDER, 3, 14))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return t


static func box(bg: Color, border: Color, width := 2, margin := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_content_margin_all(margin)
	sb.content_margin_top = margin * 0.6
	sb.content_margin_bottom = margin * 0.6
	return sb


static func label(text: String, size := 16, col := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


static func button(text: String, cb: Callable, size := 18, min_h := 38.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, min_h)
	b.pressed.connect(cb)
	return b
