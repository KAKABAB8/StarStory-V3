class_name ShipSteering
extends RefCounted

## 船舶式运动：只处理转向、加减速与障碍规避。深空战场没有地图边界。

static func step(ship: Dictionary, desired_position: Vector2, delta: float, gear_speeds: Array, obstacles: Array) -> void:
	var goal := _avoid_obstacles(ship, desired_position, obstacles)
	var desired_heading: float = (goal - ship.pos).angle()
	var difference: float = angle_difference(float(ship.heading), desired_heading)
	var speed_ratio: float = float(ship.speed) / maxf(1.0, float(ship.top_speed))
	var turn_rate: float = lerpf(2.9, 0.98, speed_ratio)
	ship.heading = wrapf(float(ship.heading) + clampf(difference, -turn_rate * delta, turn_rate * delta), -PI, PI)
	var gear: int = clampi(int(ship.gear), 0, gear_speeds.size() - 1)
	if ship.energy < 15.0:
		gear = mini(gear, 0)
	var desired_speed := minf(float(gear_speeds[gear]), float(ship.top_speed))
	if absf(difference) > 1.45:
		desired_speed *= 0.48
	desired_speed *= float(ship.get("speed_multiplier", 1.0))
	ship.speed = move_toward(float(ship.speed), desired_speed, 74.0 * delta)
	ship.pos += Vector2.RIGHT.rotated(float(ship.heading)) * float(ship.speed) * delta
	_resolve_obstacle_collision(ship, obstacles)


static func _avoid_obstacles(ship: Dictionary, desired_position: Vector2, obstacles: Array) -> Vector2:
	var adjusted: Vector2 = desired_position
	var nearest_intersection := INF
	for obstacle in obstacles:
		var safe_rect: Rect2 = obstacle.rect.grow(62.0)
		var route: Vector2 = adjusted - ship.pos
		var route_length_sq: float = route.length_squared()
		if route_length_sq < 0.01:
			continue
		var obstacle_center: Vector2 = safe_rect.get_center()
		var along: float = clampf((obstacle_center - ship.pos).dot(route) / route_length_sq, 0.0, 1.0)
		var closest: Vector2 = ship.pos.lerp(adjusted, along)
		var clearance: float = closest.distance_to(_closest_point(safe_rect, closest))
		var current_distance: float = ship.pos.distance_to(_closest_point(safe_rect, ship.pos))
		if clearance > 0.1 and current_distance > 0.1:
			continue
		var route_distance: float = ship.pos.distance_to(closest)
		if route_distance >= nearest_intersection:
			continue
		nearest_intersection = route_distance
		var direction: Vector2 = route.normalized()
		var side: Vector2 = Vector2(-direction.y, direction.x)
		var relative: Vector2 = ship.pos - obstacle_center
		if relative.dot(side) < 0.0:
			side = -side
		# 可见的切线导航点：先绕至障碍侧面，再继续原目标，而非只在靠近后被弹开。
		var tangent: Vector2 = obstacle_center + side * maxf(safe_rect.size.x, safe_rect.size.y) * 0.72 - direction * maxf(safe_rect.size.x, safe_rect.size.y) * 0.34
		if current_distance < 0.1:
			var outward: Vector2 = relative.normalized() if relative.length_squared() > 1.0 else side
			tangent += outward * 42.0
		adjusted = tangent
	return adjusted


static func _resolve_obstacle_collision(ship: Dictionary, obstacles: Array) -> void:
	for obstacle in obstacles:
		var rect: Rect2 = obstacle.rect.grow(18.0)
		if not rect.has_point(ship.pos):
			continue
		var distances := [ship.pos.x - rect.position.x, rect.end.x - ship.pos.x, ship.pos.y - rect.position.y, rect.end.y - ship.pos.y]
		var side: int = distances.find(distances.min())
		ship.pos = [Vector2(rect.position.x, ship.pos.y), Vector2(rect.end.x, ship.pos.y), Vector2(ship.pos.x, rect.position.y), Vector2(ship.pos.x, rect.end.y)][side]
		ship.speed = minf(float(ship.speed), 14.0)


static func _closest_point(rect: Rect2, point: Vector2) -> Vector2:
	return Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))
