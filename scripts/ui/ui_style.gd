class_name UiStyle
## Shared look for all menus and the HUD: dark panels with bronze borders,
## soft drop shadows and outlined text. Change the colors here to restyle
## every screen at once.

const BG := Color(0.055, 0.06, 0.07, 0.94)
const BG_LIGHT := Color(0.10, 0.11, 0.125, 0.96)
const BORDER := Color(0.62, 0.52, 0.32)
const BORDER_DIM := Color(0.30, 0.27, 0.21)
const TEXT := Color(0.92, 0.90, 0.85)
const TEXT_DIM := Color(0.58, 0.57, 0.54)
const ACCENT := Color(0.45, 0.90, 1.0) # Ki blue
const LOCKED := Color(0.35, 0.35, 0.36)


static func panel(bg: Color = BG, border: Color = BORDER, width: int = 2, radius: int = 4,
		shadow: int = 14, margin: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = shadow
	sb.shadow_offset = Vector2(0, 4)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = true
	return sb


static func label(text: String, size: int = 16, color: Color = TEXT, outline: int = 4) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A bordered progress bar with a two-tone fill.
static func bar(color: Color, width: float, height: float = 14.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(width, height)
	b.show_percentage = false
	b.value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.03, 0.04, 0.85)
	bg.border_color = Color(0.0, 0.0, 0.0, 0.9)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(3)
	bg.shadow_color = Color(0, 0, 0, 0.45)
	bg.shadow_size = 4
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.border_color = color.lightened(0.35)
	fill.border_width_top = 2 # highlight along the top edge
	fill.set_corner_radius_all(2)
	fill.set_expand_margin_all(-2)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	return b


## A glowing round icon (stand-in until real icon art exists).
static func orb(color: Color, size: float, dim: bool = false) -> TextureRect:
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.95, 0.5)
	var g := Gradient.new()
	var c := color if not dim else LOCKED
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.62, 1.0])
	g.colors = PackedColorArray([c.lightened(0.6), c, Color(c.darkened(0.55), 0.85), Color(c.darkened(0.6), 0.0)])
	tex.gradient = g
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Tab-style toggle button.
static func tab_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(170, 40)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", TEXT_DIM)
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.65))
	b.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.9, 0.65))
	b.add_theme_stylebox_override("normal", panel(Color(0.08, 0.085, 0.095, 0.9), BORDER_DIM, 1, 3, 0, 8))
	b.add_theme_stylebox_override("hover", panel(Color(0.12, 0.12, 0.13, 0.95), BORDER, 1, 3, 0, 8))
	b.add_theme_stylebox_override("pressed", panel(Color(0.17, 0.15, 0.11, 0.98), BORDER, 2, 3, 6, 8))
	b.add_theme_stylebox_override("hover_pressed", panel(Color(0.19, 0.17, 0.12, 0.98), BORDER, 2, 3, 6, 8))
	return b
