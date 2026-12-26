extends Control

## RushHour 2D Physics Kitchen Arena (Godot 4 Clean Reboot v0.2.1)
## Synced with v0.2.0 FixCodeLayer KitchenState + CommandProtocol + 6-state DragManager2D.

const WORLD_SIZE := Vector2(1280, 720)
const ORDER_COLORS := [Color("#f4a261"), Color("#2ec4b6"), Color("#a78bfa"), Color("#f472b6"), Color("#38bdf8")]

var state: KitchenState = KitchenState.new()
var drag_manager: DragManager2D = DragManager2D.new()
var active_player_id: int = 0
var bodies: Dictionary = {} # key ("food_1", "plate_1", "order_1") -> Dictionary (pos, vel, radius/size, sort_order)
var stations: Array[Dictionary] = []
var hud_label: Label
var status_label: Label


func _ready() -> void:
	add_child(drag_manager)
	drag_manager.hold_triggered.connect(_on_hold_triggered)
	drag_manager.drop_resolved.connect(_on_drop_resolved)
	drag_manager.station_clicked.connect(_on_station_clicked)

	stations = [
		{"id": &"arrow_left", "kind": &"arrow", "dir": 0, "layer": &"Interactable", "tag": &"ArrowLeft", "pos": Vector2(40, 360), "size": Vector2(64, 520)},
		{"id": &"arrow_right", "kind": &"arrow", "dir": 1, "layer": &"Interactable", "tag": &"ArrowRight", "pos": Vector2(1240, 360), "size": Vector2(64, 520)},
		{"id": &"cut_board_1", "kind": &"tool", "tool_type": GameCatalog.ToolType.CUT_BOARD, "layer": &"Interactable", "tag": &"Tool", "pos": Vector2(310, 405), "size": Vector2(210, 168)},
		{"id": &"pan_1", "kind": &"tool", "tool_type": GameCatalog.ToolType.PAN, "layer": &"Interactable", "tag": &"Tool", "pos": Vector2(640, 405), "size": Vector2(210, 168)},
		{"id": &"trash_1", "kind": &"trash", "layer": &"Interactable", "tag": &"Trash", "pos": Vector2(980, 405), "size": Vector2(150, 150)},
	]

	hud_label = Label.new()
	hud_label.position = Vector2(20, 12)
	add_child(hud_label)

	status_label = Label.new()
	status_label.position = Vector2(20, 688)
	status_label.text = "Hold an Order for 0.5s (HoldOrder) to spawn its LinkedPlate, then drag items onto CutBoard/Pan!"
	add_child(status_label)

	state.start_level(1)
	_sync_bodies_from_state()


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var world_pos := get_local_mouse_position()
		drag_manager.handle_input_event(event, world_pos)


func _process(delta: float) -> void:
	if state.is_game_over:
		return
	state.tick(delta)
	_sync_bodies_from_state()
	drag_manager.step(delta, _all_entities())
	_step_physics(delta)
	hud_label.text = "L%d | Orders: %d/%d | Score: %d | Time: %ds | Drag: %s" % [
		state.level_number, state.completed_orders, int(state.level_config.get("request_count", 5)),
		state.total_score, int(ceil(state.time_remaining)), DragManager2D.DragState.keys()[drag_manager.current_state]
	]
	queue_redraw()


func _sync_bodies_from_state() -> void:
	var alive_keys := {}
	for oid in state.orders.keys():
		var k := "order_%d" % oid
		alive_keys[k] = true
		if not bodies.has(k):
			bodies[k] = {
				"key": k, "kind": &"order", "id": oid, "layer": &"Dragable", "tag": &"Order",
				"pos": Vector2(clampf(250.0 + bodies.size() * 140.0, 220.0, 1040.0), 120.0),
				"vel": Vector2(randf_range(-40, 40), 40), "size": Vector2(240, 122), "sort_order": 20 + oid,
			}
	for pid in state.plates.keys():
		var k := "plate_%d" % pid
		alive_keys[k] = true
		if not bodies.has(k):
			var pl: Dictionary = state.plates[pid]
			var ord_key := "order_%d" % int(pl.get("order_id", 0))
			var origin: Vector2 = bodies[ord_key]["pos"] + Vector2(0, 110) if bodies.has(ord_key) else Vector2(640, 260)
			bodies[k] = {
				"key": k, "kind": &"plate", "id": pid, "layer": &"Dragable", "tag": &"Ware",
				"pos": origin, "vel": Vector2(randf_range(-100, 100), 100), "radius": 44.0, "sort_order": 50 + pid,
			}
	for iid in state.items.keys():
		var k := "food_%d" % iid
		alive_keys[k] = true
		if not bodies.has(k):
			bodies[k] = {
				"key": k, "kind": &"food", "id": iid, "layer": &"Dragable", "tag": &"Food",
				"pos": Vector2(randf_range(220, 1060), 630),
				"vel": Vector2(randf_range(-260, 260), randf_range(-380, -200)), "radius": 34.0, "sort_order": 100 + iid,
			}
	for existing_k in bodies.keys():
		if not alive_keys.has(existing_k):
			if drag_manager.dragged_entity == bodies[existing_k]:
				drag_manager.dragged_entity = {}
				drag_manager.current_state = DragManager2D.DragState.IDLE
			bodies.erase(existing_k)


func _all_entities() -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for s in stations:
		arr.append(s)
	for b in bodies.values():
		arr.append(b)
	return arr


func _step_physics(delta: float) -> void:
	var damp := pow(0.06, delta)
	for b in bodies.values():
		if b == drag_manager.dragged_entity:
			continue
		var pos: Vector2 = b["pos"] + b["vel"] * delta
		var vel: Vector2 = b["vel"] * damp
		var hw: float = float(b["radius"]) if b.has("radius") else (b["size"] as Vector2).x * 0.5
		var hh: float = float(b["radius"]) if b.has("radius") else (b["size"] as Vector2).y * 0.5
		if pos.x - hw < 78.0:
			pos.x = 78.0 + hw; vel.x = absf(vel.x) * 0.55
		elif pos.x + hw > WORLD_SIZE.x - 78.0:
			pos.x = WORLD_SIZE.x - 78.0 - hw; vel.x = -absf(vel.x) * 0.55
		if pos.y - hh < 16.0:
			pos.y = 16.0 + hh; vel.y = absf(vel.y) * 0.55
		elif pos.y + hh > WORLD_SIZE.y - 16.0:
			pos.y = WORLD_SIZE.y - 16.0 - hh; vel.y = -absf(vel.y) * 0.55
		b["pos"] = pos
		b["vel"] = vel


func _on_hold_triggered(entity: Dictionary) -> void:
	if entity.get("kind") == &"order":
		state.apply_command(CommandProtocol.activate_order(active_player_id, int(entity["id"])))


func _on_station_clicked(pos: Vector2) -> void:
	for s in stations:
		if s["kind"] == &"tool" and s["tool_type"] == GameCatalog.ToolType.CUT_BOARD:
			var spos: Vector2 = s["pos"]
			var ssize: Vector2 = s["size"]
			if absf(pos.x - spos.x) <= ssize.x * 0.5 and absf(pos.y - spos.y) <= ssize.y * 0.5:
				state.apply_command(CommandProtocol.tool_action(active_player_id, s["id"]))


func _on_drop_resolved(source: Dictionary, target: Dictionary) -> void:
	var skind: StringName = source.get("kind", &"")
	var tkind: StringName = target.get("kind", &"")
	if skind == &"food":
		if tkind == &"tool":
			state.apply_command(CommandProtocol.drop_food_on_tool(active_player_id, int(source["id"]), target["id"]))
		elif tkind == &"plate":
			state.apply_command(CommandProtocol.drop_food_on_plate(active_player_id, int(source["id"]), int(target["id"])))
		elif tkind == &"trash":
			state.apply_command(CommandProtocol.trash_item(active_player_id, int(source["id"]), -1))
		elif tkind == &"arrow":
			state.apply_command(CommandProtocol.arrow_transfer(active_player_id, int(source["id"]), int(target["dir"]), 1 - active_player_id))
	elif skind == &"plate":
		if tkind == &"order":
			state.apply_command(CommandProtocol.serve_plate_on_order(active_player_id, int(source["id"]), int(target["id"])))
		elif tkind == &"trash":
			state.apply_command(CommandProtocol.trash_item(active_player_id, -1, int(source["id"])))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#182032"))
	draw_rect(Rect2(Vector2(76, 12), Vector2(WORLD_SIZE.x - 152, WORLD_SIZE.y - 24)), Color("#334155"), false, 3.0)
	for s in stations:
		var r := Rect2((s["pos"] as Vector2) - (s["size"] as Vector2) * 0.5, s["size"])
		draw_rect(r, Color("#20283d"))
		draw_rect(r, Color("#3b496b"), false, 2.0)
	var draw_list: Array = bodies.values()
	draw_list.sort_custom(func(a, b): return int(a["sort_order"]) < int(b["sort_order"]))
	for b in draw_list:
		if b["kind"] == &"order":
			var r := Rect2((b["pos"] as Vector2) - (b["size"] as Vector2) * 0.5, b["size"])
			draw_rect(r, Color("#1f273b"))
			draw_rect(r, ORDER_COLORS[(int(b["id"]) - 1) % ORDER_COLORS.size()], false, 3.0)
		elif b["kind"] == &"plate":
			draw_circle(b["pos"], float(b["radius"]), Color("#242e45"))
			draw_arc(b["pos"], float(b["radius"]), 0, TAU, 32, Color("#2ec4b6"), 3.0)
		else:
			draw_circle(b["pos"], float(b["radius"]), Color("#f4a261"))
