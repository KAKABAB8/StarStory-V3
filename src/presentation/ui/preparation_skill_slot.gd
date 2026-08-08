class_name PreparationSkillSlot
extends Button

signal skill_dropped(skill_id: String)
signal removal_requested


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and String(data.get("kind", "")) == "skill"


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	skill_dropped.emit(String(data.get("data_id", "")))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		removal_requested.emit()
		accept_event()
