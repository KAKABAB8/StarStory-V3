class_name PreparationGraphEdit
extends GraphEdit

signal library_node_selected(kind: String, data_id: String)
signal graph_changed

var nodes: Array[Dictionary] = []
var links: Array[Dictionary] = []
var selected_uid := ""
var _sequence := 0


func _ready() -> void:
	custom_minimum_size = Vector2(420, 280)
	show_zoom_label = true
	minimap_enabled = false
	connection_request.connect(_on_connection_request)
	disconnection_request.connect(_on_disconnection_request)
	delete_nodes_request.connect(_on_delete_nodes_request)


func delete_selected_node() -> void:
	if not selected_uid.is_empty():
		_on_delete_nodes_request([StringName(selected_uid)])


func disconnect_selected_node() -> void:
	if selected_uid.is_empty():
		return
	for index in range(links.size() - 1, -1, -1):
		var link: Dictionary = links[index]
		if String(link.from) == selected_uid or String(link.to) == selected_uid:
			disconnect_node(StringName(link.from), 0, StringName(link.to), 0)
			links.remove_at(index)
	graph_changed.emit()


func add_library_node(kind: String, data_id: String, position := Vector2(100, 90)) -> void:
	for existing in nodes:
		if String(existing.kind) == kind and String(existing.data_id) == data_id:
			selected_uid = String(existing.uid)
			library_node_selected.emit(kind, data_id)
			return
	_sequence += 1
	var node_data := {"uid": "node_%d" % _sequence, "kind": kind, "data_id": data_id, "position": position}
	nodes.append(node_data)
	_create_graph_node(node_data)
	selected_uid = String(node_data.uid)
	library_node_selected.emit(kind, data_id)
	graph_changed.emit()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and String(data.get("kind", "")) in ["mech", "driver"]


func _drop_data(at_position: Vector2, data: Variant) -> void:
	var graph_position: Vector2 = (at_position / zoom) + scroll_offset
	add_library_node(String(data.get("kind", "")), String(data.get("data_id", "")), graph_position)


func load_snapshot(saved_nodes: Array, saved_links: Array) -> void:
	_clear_graph()
	for entry in saved_nodes:
		var node_data: Dictionary = entry.duplicate(true)
		_sequence = maxi(_sequence, int(String(node_data.get("uid", "node_0")).trim_prefix("node_")))
		nodes.append(node_data)
		_create_graph_node(node_data)
	for link in saved_links:
		var connection: Dictionary = link.duplicate(true)
		if _node_by_uid(String(connection.from)).is_empty() or _node_by_uid(String(connection.to)).is_empty():
			continue
		links.append(connection)
		connect_node(String(connection.from), 0, String(connection.to), 0)


func snapshot_nodes() -> Array:
	for index in nodes.size():
		var node_data: Dictionary = nodes[index]
		var graph_node := get_node_or_null(NodePath(String(node_data.uid))) as GraphNode
		if graph_node != null:
			node_data.position = graph_node.position_offset
			nodes[index] = node_data
	return nodes.duplicate(true)


func selected_node() -> Dictionary:
	return _node_by_uid(selected_uid)


func set_node_display_name(kind: String, data_id: String, display_name: String) -> void:
	var uid := _uid_for(kind, data_id)
	var graph_node := get_node_or_null(NodePath(uid)) as GraphNode
	if graph_node != null:
		graph_node.title = ("机甲 / " if kind == "mech" else "驾驶员 / ") + display_name


func link_library_nodes(from_kind: String, from_data_id: String, to_kind: String, to_data_id: String) -> void:
	var from_uid := _uid_for(from_kind, from_data_id)
	var to_uid := _uid_for(to_kind, to_data_id)
	if from_uid.is_empty() or to_uid.is_empty():
		return
	for existing in links:
		if String(existing.from) == from_uid and String(existing.to) == to_uid:
			return
	connect_node(from_uid, 0, to_uid, 0)
	links.append({"from": from_uid, "to": to_uid})


func _uid_for(kind: String, data_id: String) -> String:
	for node_data in nodes:
		if String(node_data.kind) == kind and String(node_data.data_id) == data_id:
			return String(node_data.uid)
	return ""


func _create_graph_node(node_data: Dictionary) -> void:
	var graph_node := GraphNode.new()
	graph_node.name = String(node_data.uid)
	graph_node.title = ("机甲 / " if String(node_data.kind) == "mech" else "驾驶员 / ") + String(node_data.data_id).to_upper()
	graph_node.position_offset = Vector2(node_data.get("position", Vector2(100, 90)))
	graph_node.resizable = false
	graph_node.selectable = true
	graph_node.custom_minimum_size = Vector2(180, 0)
	var body := VBoxContainer.new()
	var label := Label.new()
	label.visible = false
	label.text = "拖动端口连线；选中后在下方编辑。"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 10)
	body.add_child(label)
	var option := OptionButton.new()
	option.add_item("标准配置" if String(node_data.kind) == "mech" else "战术偏好")
	option.add_item("突击配置" if String(node_data.kind) == "mech" else "在下方详细设置")
	body.add_child(option)
	graph_node.add_child(body)
	graph_node.set_slot_enabled_left(0, true)
	graph_node.set_slot_enabled_right(0, true)
	graph_node.size = Vector2(180, 72)
	graph_node.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			selected_uid = String(node_data.uid)
			library_node_selected.emit(String(node_data.kind), String(node_data.data_id))
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			selected_uid = String(node_data.uid)
			_on_delete_nodes_request([StringName(selected_uid)])
	)
	add_child(graph_node)


func _on_connection_request(from_node: StringName, _from_port: int, to_node: StringName, _to_port: int) -> void:
	if from_node == to_node or _node_by_uid(String(from_node)).is_empty() or _node_by_uid(String(to_node)).is_empty():
		return
	var from_data: Dictionary = _node_by_uid(String(from_node))
	var to_data: Dictionary = _node_by_uid(String(to_node))
	if String(from_data.kind) == String(to_data.kind):
		return
	# One-to-one mapping: joining a new pair replaces the old pair on both ends.
	for index in range(links.size() - 1, -1, -1):
		var existing: Dictionary = links[index]
		if String(existing.from) == String(from_node) or String(existing.to) == String(from_node) or String(existing.from) == String(to_node) or String(existing.to) == String(to_node):
			disconnect_node(StringName(existing.from), 0, StringName(existing.to), 0)
			links.remove_at(index)
	for link in links:
		if (String(link.from) == String(from_node) and String(link.to) == String(to_node)) or (String(link.from) == String(to_node) and String(link.to) == String(from_node)):
			return
	connect_node(from_node, 0, to_node, 0)
	links.append({"from": String(from_node), "to": String(to_node)})
	graph_changed.emit()


func _on_disconnection_request(from_node: StringName, _from_port: int, to_node: StringName, _to_port: int) -> void:
	disconnect_node(from_node, 0, to_node, 0)
	_remove_link(String(from_node), String(to_node))
	graph_changed.emit()


func _on_delete_nodes_request(requested_nodes: Array[StringName]) -> void:
	for requested in requested_nodes:
		var uid := String(requested)
		var graph_node := get_node_or_null(NodePath(uid))
		if graph_node != null:
			graph_node.queue_free()
		for index in range(nodes.size() - 1, -1, -1):
			if String(nodes[index].uid) == uid:
				nodes.remove_at(index)
		for index in range(links.size() - 1, -1, -1):
			if String(links[index].from) == uid or String(links[index].to) == uid:
				links.remove_at(index)
	graph_changed.emit()


func _remove_link(from_uid: String, to_uid: String) -> void:
	for index in range(links.size() - 1, -1, -1):
		if String(links[index].from) == from_uid and String(links[index].to) == to_uid:
			links.remove_at(index)


func _node_by_uid(uid: String) -> Dictionary:
	for node_data in nodes:
		if String(node_data.uid) == uid:
			return node_data
	return {}


func _clear_graph() -> void:
	for child in get_children():
		child.queue_free()
	nodes.clear()
	links.clear()
	_sequence = 0
