class_name PreparationNodeGraph
extends Control

signal node_selected(kind: String, data_id: String)
signal graph_changed

var nodes: Array[Dictionary] = []
var links: Array[Dictionary] = []
var zoom := 1.0
var pan := Vector2.ZERO
var selected_uid := ""
var dragging_uid := ""
var panning := false
var pending_link_uid := ""
var _last_mouse := Vector2.ZERO
var _sequence := 0


func _ready() -> void:
	custom_minimum_size = Vector2(420, 280)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Left drag nodes. Shift + left drag creates a link. Right drag empty space pans. Mouse wheel zooms. Right click a node or line removes it."
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		_draw_graph()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom = clampf(zoom * 1.12, 0.60, 1.75)
			queue_redraw()
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom = clampf(zoom / 1.12, 0.60, 1.75)
			queue_redraw()
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var hit := _node_at(mouse)
				if not pending_link_uid.is_empty():
					if not hit.is_empty() and String(hit.uid) != pending_link_uid:
						_add_link(pending_link_uid, String(hit.uid))
						selected_uid = String(hit.uid)
						pending_link_uid = ""
						graph_changed.emit()
					queue_redraw()
					return
				if not hit.is_empty():
					selected_uid = String(hit.uid)
					node_selected.emit(String(hit.kind), String(hit.data_id))
					if event.shift_pressed:
						pending_link_uid = selected_uid
					else:
						dragging_uid = selected_uid
					queue_redraw()
				else:
					selected_uid = ""
			elif not pending_link_uid.is_empty():
				var target := _node_at(mouse)
				if not target.is_empty() and String(target.uid) != pending_link_uid:
					_add_link(pending_link_uid, String(target.uid))
				pending_link_uid = ""
				queue_redraw()
			elif not dragging_uid.is_empty():
				dragging_uid = ""
				graph_changed.emit()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				var node := _node_at(mouse)
				if not node.is_empty():
					_remove_node(String(node.uid))
				elif _remove_link_at(mouse):
					graph_changed.emit()
				else:
					panning = true
					_last_mouse = mouse
			else:
				panning = false
	if event is InputEventMouseMotion:
		if not dragging_uid.is_empty():
			var node := _node_by_uid(dragging_uid)
			if not node.is_empty():
				node.position = _to_world(event.position) - Vector2(68, 30)
				_set_node(node)
				queue_redraw()
		elif panning:
			pan += event.position - _last_mouse
			_last_mouse = event.position
			queue_redraw()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and (String(data.get("kind", "")) == "mech" or String(data.get("kind", "")) == "driver")


func _drop_data(at_position: Vector2, data: Variant) -> void:
	var entry: Dictionary = data
	add_library_node(String(entry.kind), String(entry.data_id), _to_world(at_position))


func add_library_node(kind: String, data_id: String, world_position := Vector2(100, 90)) -> void:
	for node in nodes:
		if String(node.kind) == kind and String(node.data_id) == data_id:
			selected_uid = String(node.uid)
			node_selected.emit(kind, data_id)
			queue_redraw()
			return
	_sequence += 1
	var node := {"uid": "node_%d" % _sequence, "kind": kind, "data_id": data_id, "position": world_position}
	nodes.append(node)
	selected_uid = String(node.uid)
	# Dropping a mech immediately picks up one unassigned driver. Drivers added
	# later receive the symmetric behavior so the initial graph is paired too.
	var counterpart := "driver" if kind == "mech" else "mech"
	for candidate in nodes:
		if String(candidate.kind) == counterpart and not _is_linked(String(candidate.uid)):
			_add_link(String(candidate.uid), String(node.uid), false)
			break
	node_selected.emit(kind, data_id)
	graph_changed.emit()
	queue_redraw()


func begin_manual_link() -> bool:
	if selected_uid.is_empty() or _node_by_uid(selected_uid).is_empty():
		return false
	pending_link_uid = selected_uid
	queue_redraw()
	return true


func selected_node() -> Dictionary:
	return _node_by_uid(selected_uid)


func _draw_graph() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), CADUITheme.VOID, true)
	for link in links:
		var source := _node_by_uid(String(link.from))
		var target := _node_by_uid(String(link.to))
		if source.is_empty() or target.is_empty():
			continue
		draw_line(_node_center(source), _node_center(target), CADUITheme.CYAN, 2.0)
	if not pending_link_uid.is_empty():
		var source_pending := _node_by_uid(pending_link_uid)
		if not source_pending.is_empty():
			draw_line(_node_center(source_pending), get_local_mouse_position(), CADUITheme.YELLOW, 1.0)
	for node in nodes:
		var rect := _node_rect(node)
		var color: Color = CADUITheme.BLUE if String(node.kind) == "mech" else CADUITheme.GREEN
		var active := String(node.uid) == selected_uid
		draw_rect(rect, color if active else CADUITheme.PANEL_2, true)
		draw_rect(rect, CADUITheme.WHITE if active else color, false, 2.0 if active else 1.0)
		var title := "MECH" if String(node.kind) == "mech" else "DRIVER"
		draw_string(get_theme_default_font(), rect.position + Vector2(9, 20), title, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 18, 11, CADUITheme.VOID if active else color)
		draw_string(get_theme_default_font(), rect.position + Vector2(9, 42), String(node.data_id).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 18, 11, CADUITheme.WHITE)
	if nodes.is_empty():
		draw_string(get_theme_default_font(), Vector2(22, 38), "Drag a mech or driver here to create a node", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CADUITheme.MUTED)


func _node_rect(node: Dictionary) -> Rect2:
	return Rect2(_to_screen(Vector2(node.position)), Vector2(136, 60) * zoom)


func _node_center(node: Dictionary) -> Vector2:
	return _node_rect(node).get_center()


func _to_world(point: Vector2) -> Vector2:
	return (point - pan) / zoom


func _to_screen(point: Vector2) -> Vector2:
	return point * zoom + pan


func _node_at(point: Vector2) -> Dictionary:
	for index in range(nodes.size() - 1, -1, -1):
		if _node_rect(nodes[index]).has_point(point):
			return nodes[index]
	return {}


func _node_by_uid(uid: String) -> Dictionary:
	for node in nodes:
		if String(node.uid) == uid:
			return node
	return {}


func _set_node(replacement: Dictionary) -> void:
	for index in nodes.size():
		if String(nodes[index].uid) == String(replacement.uid):
			nodes[index] = replacement
			return


func _add_link(source_uid: String, target_uid: String, notify := true) -> void:
	if source_uid == target_uid:
		return
	for link in links:
		if (String(link.from) == source_uid and String(link.to) == target_uid) or (String(link.from) == target_uid and String(link.to) == source_uid):
			return
	links.append({"from": source_uid, "to": target_uid})
	if notify:
		graph_changed.emit()


func _is_linked(uid: String) -> bool:
	for link in links:
		if String(link.from) == uid or String(link.to) == uid:
			return true
	return false


func _remove_node(uid: String) -> void:
	for index in range(nodes.size() - 1, -1, -1):
		if String(nodes[index].uid) == uid:
			nodes.remove_at(index)
	for index in range(links.size() - 1, -1, -1):
		if String(links[index].from) == uid or String(links[index].to) == uid:
			links.remove_at(index)
	if selected_uid == uid:
		selected_uid = ""
	graph_changed.emit()
	queue_redraw()


func _remove_link_at(point: Vector2) -> bool:
	for index in range(links.size() - 1, -1, -1):
		var source := _node_by_uid(String(links[index].from))
		var target := _node_by_uid(String(links[index].to))
		if not source.is_empty() and not target.is_empty() and Geometry2D.get_closest_point_to_segment(point, _node_center(source), _node_center(target)).distance_to(point) < 8.0:
			links.remove_at(index)
			queue_redraw()
			return true
	return false
