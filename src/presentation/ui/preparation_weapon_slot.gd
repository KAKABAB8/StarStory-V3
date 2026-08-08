class_name PreparationWeaponSlot
extends Button

signal weapon_dropped(weapon_id: String)

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and String(data.get("kind", "")) == "weapon"

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	weapon_dropped.emit(String(data.get("data_id", "")))
