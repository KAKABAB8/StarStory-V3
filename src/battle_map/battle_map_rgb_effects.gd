class_name BattleMapRGBEffects
extends RefCounted

var clock := 0.0
var events: Array = []
var rng := RandomNumberGenerator.new()
var frequency := 10.0
var batch_size := 10
var duration := 0.65
var duration_randomness := 0.45

func configure(values: Dictionary) -> void:
	frequency = clampf(float(values.get("height_glitch_frequency", 10.0)), 0.0, 30.0)
	batch_size = clampi(int(values.get("height_glitch_batch_size", 10)), 1, 120)
	duration = clampf(float(values.get("height_glitch_duration", 0.65)), 0.10, 10.0)
	duration_randomness = clampf(float(values.get("height_glitch_duration_randomness", 0.45)), 0.0, 1.0)

func update(delta: float, regions: Array) -> void:
	clock += delta
	if frequency > 0.0 and clock >= 1.0 / frequency and not regions.is_empty():
		clock = 0.0
		for amount in batch_size:
			var region: Dictionary = regions[rng.randi_range(0, regions.size() - 1)]
			var channels := [rng.randi_range(0, 2)]
			if rng.randf() < 0.5:
				channels.append((int(channels[0]) + 1) % 3)
			var event_duration := clampf(duration * (1.0 + rng.randf_range(-1.0, 1.0) * duration_randomness), 0.10, 10.0)
			events.append({"region": region, "channels": channels, "life": event_duration, "duration": event_duration, "axis": Vector2.RIGHT if rng.randf() < 0.5 else Vector2.DOWN})
	for index in range(events.size() - 1, -1, -1):
		events[index].life = float(events[index].life) - delta
		if float(events[index].life) <= 0.0:
			events.remove_at(index)

func draw(canvas: CanvasItem, session: Node, origin: Vector2, metres_per_pixel: float) -> void:
	for event in events:
		var values: Array = event.region.rect
		var fade := clampf(float(event.life) / float(event.duration), 0.0, 1.0)
		var rect := Rect2(session._world_to_screen(origin + Vector2(values[0], values[1]) * metres_per_pixel), Vector2(values[2], values[3]) * metres_per_pixel * session.map_zoom)
		var shift := Vector2(event.axis) * (1.0 - fade) * 9.0
		for channel in event.channels:
			var colour := Color(1.0, 0.0, 0.0, 0.19 * fade) if int(channel) == 0 else Color(0.0, 1.0, 0.0, 0.16 * fade) if int(channel) == 1 else Color(0.0, 0.0, 1.0, 0.19 * fade)
			canvas.draw_rect(Rect2(rect.position + shift * (1.0 if int(channel) != 1 else -1.0), rect.size), colour)
