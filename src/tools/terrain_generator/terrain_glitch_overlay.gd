class_name TerrainGlitchOverlay
extends Control

var effects: Array = []
var map_offset := Vector2.ZERO
var map_scale := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive


func configure(next_effects: Array, next_offset: Vector2, next_scale: float) -> void:
	effects = next_effects
	map_offset = next_offset
	map_scale = next_scale
	queue_redraw()


func _draw() -> void:
	for effect in effects:
		var values: Array = effect.region.rect
		var destination := Rect2(map_offset + Vector2(values[0], values[1]) * map_scale, Vector2(values[2], values[3]) * map_scale)
		var fade: float = clampf(float(effect.life) / float(effect.duration), 0.0, 1.0)
		var travel := 1.0 - fade
		if bool(effect.red_enabled):
			_draw_channel_rect(destination, Vector2(effect.red_shift) * map_scale * travel, Color(effect.colour.r, 0.0, 0.0, 0.26 * fade))
		if bool(effect.green_enabled):
			_draw_channel_rect(destination, Vector2(effect.green_shift) * map_scale * travel, Color(0.0, effect.colour.g, 0.0, 0.22 * fade))
		if bool(effect.blue_enabled):
			_draw_channel_rect(destination, Vector2(effect.blue_shift) * map_scale * travel, Color(0.0, 0.0, effect.colour.b, 0.26 * fade))


func _draw_channel_rect(rect: Rect2, shift: Vector2, colour: Color) -> void:
	# Full offset rectangles are added as light, so overlapping R/G/B channels
	# become brighter rather than darker, matching optical additive colour mixing.
	draw_rect(Rect2(rect.position + shift, rect.size), colour)
