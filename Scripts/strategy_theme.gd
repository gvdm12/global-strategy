extends RefCounted

const NAVY := Color("#17252b")
const NAVY_DEEP := Color("#101b20")
const PANEL := Color("#25343a")
const PANEL_RAISED := Color("#304149")
const PAPER := Color("#e0d1ad")
const PAPER_DARK := Color("#c8b68c")
const GOLD := Color("#b99a5c")
const GOLD_LIGHT := Color("#dfc78f")
const INK := Color("#202b2e")
const TEXT := Color("#eee7d6")
const FONT_SMALL := 10
const FONT_BODY := 12
const FONT_TITLE := 18
const MUTED := Color("#b9c0b7")
const GREEN := Color("#81977b")
const RED := Color("#a9685c")

static func panel_style(background: Color = PANEL, border: Color = GOLD, radius: int = 3, margin: int = 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style

static func apply_panel(panel: PanelContainer, variant: String = "default") -> void:
	var bg := PANEL
	var border := GOLD
	if variant == "dark":
		bg = NAVY_DEEP
		border = Color("#59666a")
	elif variant == "raised":
		bg = PANEL_RAISED
		border = GOLD_LIGHT
	elif variant == "paper":
		bg = PAPER
		border = PAPER_DARK
	panel.add_theme_stylebox_override("panel", panel_style(bg, border, 3, 10))

static func apply_button(button: Button, variant: String = "default", font_size: int = 12) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	var bg := PANEL_RAISED
	var border := Color("#6c7b78")
	var text_color := TEXT
	if variant == "gold":
		bg = Color("#76613b")
		border = GOLD_LIGHT
	elif variant == "quiet":
		bg = NAVY
		border = Color("#53656a")
	elif variant == "danger":
		bg = Color("#593a36")
		border = RED
	var normal := panel_style(bg, border, 2, 9)
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.13)
	hover.border_color = GOLD_LIGHT
	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.12)
	pressed.border_color = GOLD_LIGHT
	var disabled := normal.duplicate()
	disabled.bg_color = NAVY
	disabled.border_color = Color("#39484b")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", Color("#fff9e9"))
	button.add_theme_color_override("font_pressed_color", GOLD_LIGHT)
	button.add_theme_color_override("font_disabled_color", Color("#78827d"))
	button.add_theme_color_override("icon_disabled_color", Color("#78827d"))
	button.tooltip_text = button.tooltip_text.strip_edges()

static func apply_tooltip(control: Control, description: String) -> void:
	if not description.strip_edges().is_empty():
		control.tooltip_text = description

static func label(text_value: String, font_size: int = 13, color: Color = TEXT, wrap: bool = true) -> Label:
	var result := Label.new()
	result.text = text_value
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	return result

static func divider() -> HSeparator:
	var result := HSeparator.new()
	result.add_theme_color_override("separator_color", Color("#86734f", 0.8))
	return result
