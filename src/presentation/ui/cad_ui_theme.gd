class_name CADUITheme
extends RefCounted

## Sixteen-colour, high-saturation avionics/CAD palette.
## Tactical CRT palette supplied for 星海物语. Aliases deliberately reuse
## these ten colours; the UI never creates blended or intermediate shades.
const VOID := Color("050a0a")
const PAPER := Color("050a0a")
const PANEL := Color("050a0a")
const PANEL_2 := Color("050a0a")
const GRID := Color("aaaaaa")
const MUTED := Color("aaaaaa")
const INK := Color("ffffff")
const WHITE := Color("ffffff")
const CYAN := Color("00ffff")
const BLUE := Color("0099ff")
const GREEN := Color("39ff14")
const LIME := Color("00ff66")
const YELLOW := Color("ffff00")
const ORANGE := Color("ffff00")
const RED := Color("ff3333")
const HOSTILE := Color("ff0000")
const MAGENTA := Color("ff00ff")

const PALETTE := [VOID, GREEN, LIME, CYAN, BLUE, RED, HOSTILE, MAGENTA, YELLOW, WHITE, GRID]


static func create_theme() -> Theme:
	var result := Theme.new()
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Cascadia Mono", "JetBrains Mono", "Consolas", "Noto Sans Mono"])
	result.default_font = mono
	result.default_font_size = 12

	result.set_color("font_color", "Label", INK)
	result.set_color("font_shadow_color", "Label", VOID)
	result.set_constant("shadow_offset_x", "Label", 1)
	result.set_constant("shadow_offset_y", "Label", 1)

	result.set_stylebox("normal", "Button", panel_style(PANEL_2, MUTED, 1, 0, 8))
	result.set_stylebox("hover", "Button", panel_style(PANEL, CYAN, 1, 0, 8))
	result.set_stylebox("pressed", "Button", panel_style(PANEL_2, WHITE, 2, 0, 7))
	result.set_stylebox("disabled", "Button", panel_style(PAPER, GRID, 1, 0, 8))
	result.set_stylebox("focus", "Button", panel_style(VOID, YELLOW, 1, 0, 5))
	result.set_color("font_color", "Button", INK)
	result.set_color("font_hover_color", "Button", WHITE)
	result.set_color("font_pressed_color", "Button", YELLOW)
	result.set_color("font_disabled_color", "Button", MUTED)
	result.set_font_size("font_size", "Button", 11)

	result.set_stylebox("panel", "PanelContainer", panel_style(PANEL, GRID, 1))
	result.set_stylebox("background", "ProgressBar", panel_style(VOID, GRID, 1))
	result.set_stylebox("fill", "ProgressBar", panel_style(CYAN, CYAN, 0))
	result.set_color("font_color", "ProgressBar", VOID)
	result.set_stylebox("separator", "HSeparator", line_style(GRID, 1))
	result.set_stylebox("separator", "VSeparator", line_style(GRID, 1))
	result.set_stylebox("scroll", "VScrollBar", panel_style(PAPER, GRID, 1))
	result.set_stylebox("grabber", "VScrollBar", panel_style(GRID, CYAN, 1))
	result.set_stylebox("grabber_highlight", "VScrollBar", panel_style(PANEL_2, WHITE, 1))
	return result


static func panel_style(background: Color, border: Color, width := 1, radius := 0, content_margin := -1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	if content_margin >= 0:
		style.content_margin_left = content_margin
		style.content_margin_top = content_margin
		style.content_margin_right = content_margin
		style.content_margin_bottom = content_margin
	return style


static func line_style(color: Color, thickness := 1) -> StyleBoxLine:
	var style := StyleBoxLine.new()
	style.color = color
	style.thickness = thickness
	return style


static func accent_for(kind: String) -> Color:
	match kind.to_lower():
		"weapon": return ORANGE
		"npc": return GREEN
		"ship": return BLUE
		"skill": return MAGENTA
		"warning": return RED
		_: return CYAN


static func snap(color: Color) -> Color:
	var best: Color = PALETTE[0]
	var best_distance := INF
	for candidate in PALETTE:
		var distance := Vector3(color.r, color.g, color.b).distance_squared_to(Vector3(candidate.r, candidate.g, candidate.b))
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best
