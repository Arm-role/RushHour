class_name DragSlot
extends PanelContainer

## Reusable Drag-and-Drop control for Ingredient Bins, Stations, Plates, and Trash.
## Supports native Godot drag-and-drop alongside standard button clicks.

var drag_payload_provider: Callable
var can_accept_drop: Callable
var on_drop_received: Callable


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not drag_payload_provider.is_valid():
		return null
	var payload: Variant = drag_payload_provider.call()
	if payload == null:
		return null

	var preview := PanelContainer.new()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	if payload is Dictionary and payload.get("texture", null) != null:
		var icon := TextureRect.new()
		icon.texture = payload["texture"]
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(icon)
	var lbl := Label.new()
	lbl.text = String(payload.get("label", "Item")) if payload is Dictionary else "Item"
	hb.add_child(lbl)
	preview.add_child(hb)
	set_drag_preview(preview)
	return payload


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not can_accept_drop.is_valid():
		return false
	return bool(can_accept_drop.call(data))


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if on_drop_received.is_valid():
		on_drop_received.call(data)
