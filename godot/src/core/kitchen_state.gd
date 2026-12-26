class_name KitchenState
extends RefCounted

## Exact RushHour FixCodeLayer Business Logic (Pure GDScript Simulation):
## 1. OrderCreator spawns Order + launches _FoodSpanw & _OtherFoodSpawn onto the workbench.
## 2. OrderLifecycle State Machine:
##    AwaitingActivation -> (Hold/Click) -> SpawnPlate (creates LinkedPlate) -> Assembling
##    -> (WareOverOrder: drag LinkedPlate onto Order when Collected == Required) -> Fulfilled (+200)
##    -> (CurrentTime <= 0) -> Failed (destroys Order & LinkedPlate).
## 3. ToolWork Strategies:
##    - CutBoard (ToolType.CUT_BOARD): RepetitiveAction_Work (click 5x -> ejects cooked item).
##    - Pan (ToolType.PAN): TimeCooking_Work (timer 5s/10s -> ejects cooked item).
##    - Cancel on either tool ejects the raw item back onto the workbench.
## 4. Two-stage cooking: Salmon -> CutBoard (5 clicks) -> SalmonSlide -> Pan (5s) -> FriedSalmon.
## 5. LevelProgression: MaxGameTime=100s, clear when completed_orders >= request_count.

signal state_changed(event_name: StringName, details: Dictionary)

enum OrderPhase {
	AWAITING_ACTIVATION,
	ASSEMBLING,
	FULFILLED,
	FAILED,
}

var level_number: int = 1
var level_config: Dictionary = {}
var max_active_orders: int = 3
var order_spawn_interval: float = 9.0
var order_spawn_cooldown: float = 0.2

var next_item_id: int = 1
var next_order_id: int = 1
var next_plate_id: int = 1

var total_score: int = 0
var completed_orders: int = 0
var failed_orders: int = 0
var time_remaining: float = 100.0
var is_game_over: bool = false
var is_victory: bool = false

## Loose food items on workbench keyed by int item_id -> Dictionary
var items: Dictionary = {}
## Orders keyed by int order_id -> Dictionary
var orders: Dictionary = {}
## Linked Plates spawned by activated orders keyed by int plate_id -> Dictionary
var plates: Dictionary = {}
## Tool stations (cut_board_1, pan_1) keyed by StringName -> Dictionary
var tools: Dictionary = {}

var _rng := RandomNumberGenerator.new()


func start_level(lvl_num: int = 1, seed_value: int = 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()

	level_number = maxi(1, lvl_num)
	level_config = GameCatalog.get_level(level_number)
	next_item_id = 1
	next_order_id = 1
	next_plate_id = 1
	total_score = 0
	completed_orders = 0
	failed_orders = 0
	time_remaining = float(level_config.get("max_game_time", 100.0))
	order_spawn_cooldown = 0.2
	is_game_over = false
	is_victory = false
	items.clear()
	orders.clear()
	plates.clear()
	tools = {
		&"cut_board_1": {
			"id": &"cut_board_1",
			"tool_type": GameCatalog.ToolType.CUT_BOARD,
			"is_working": false,
			"source_data_id": &"",
			"result_data_id": &"",
			"action_count": 0.0,
			"required_actions": 0.0,
			"owner_player_id": 0,
		},
		&"pan_1": {
			"id": &"pan_1",
			"tool_type": GameCatalog.ToolType.PAN,
			"is_working": false,
			"source_data_id": &"",
			"result_data_id": &"",
			"action_count": 0.0,
			"required_actions": 0.0,
			"owner_player_id": 0,
		},
	}
	state_changed.emit(&"level_started", {"level": level_number, "config": level_config})


func spawn_loose_item(data_id: StringName, owner_player_id: int = 0) -> int:
	if not GameCatalog.ITEMS.has(data_id):
		return -1
	var id := next_item_id
	next_item_id += 1
	items[id] = {
		"id": id,
		"data_id": data_id,
		"owner_player_id": owner_player_id,
	}
	state_changed.emit(&"item_launched", items[id])
	return id


func create_order(owner_player_id: int = 0, forced_recipe_id: StringName = &"") -> int:
	var pool: Array = level_config.get("recipes", [])
	var recipe_id: StringName = forced_recipe_id
	if recipe_id == &"" and not pool.is_empty():
		recipe_id = pool[_rng.randi_range(0, pool.size() - 1)]
	if not GameCatalog.RECIPES.has(recipe_id):
		return -1

	var menu: Dictionary = GameCatalog.RECIPES[recipe_id]
	var oid := next_order_id
	next_order_id += 1
	orders[oid] = {
		"id": oid,
		"recipe_id": recipe_id,
		"name": String(menu["name"]),
		"required_items": menu["request"].duplicate(),
		"collected_items": [],
		"score": int(menu["score"]),
		"time_limit": float(menu["time_limit"]),
		"time_left": float(menu["time_limit"]),
		"phase": OrderPhase.AWAITING_ACTIVATION,
		"linked_plate_id": -1,
		"owner_player_id": owner_player_id,
	}
	state_changed.emit(&"order_spawned", orders[oid])

	# OrderCreator.cs: launch _FoodSpanw + _OtherFoodSpawn onto the workbench
	for raw_id in menu["food_spawn"]:
		spawn_loose_item(raw_id, owner_player_id)
	for decoy_id in menu["other_spawn"]:
		spawn_loose_item(decoy_id, owner_player_id)
	return oid


func tick(delta: float) -> void:
	if is_game_over or delta <= 0.0:
		return

	# 1. GameTimerLogic
	time_remaining = maxf(0.0, time_remaining - delta)
	if time_remaining <= 0.0:
		is_game_over = true
		is_victory = completed_orders >= int(level_config.get("request_count", 5))
		state_changed.emit(&"level_ended", {
			"victory": is_victory,
			"score": total_score,
			"completed": completed_orders,
			"failed": failed_orders,
		})
		return

	# 2. TimeCooking_Work update (Pan only; CutBoard uses RepetitiveAction_Work clicks)
	for st_id in tools:
		var st: Dictionary = tools[st_id]
		if not bool(st["is_working"]):
			continue
		if int(st["tool_type"]) == GameCatalog.ToolType.PAN:
			st["action_count"] = float(st["action_count"]) + delta
			if float(st["action_count"]) >= float(st["required_actions"]):
				_complete_tool_work(st_id)

	# 3. OrderLifecycle timers (ticks in both AwaitingActivation and Assembling)
	var failed_ids: Array[int] = []
	for oid in orders:
		var ord: Dictionary = orders[oid]
		if int(ord["phase"]) == OrderPhase.AWAITING_ACTIVATION or int(ord["phase"]) == OrderPhase.ASSEMBLING:
			ord["time_left"] = float(ord["time_left"]) - delta
			if float(ord["time_left"]) <= 0.0:
				failed_ids.append(int(oid))
	for oid in failed_ids:
		_fail_order(oid)

	# 4. Auto-spawn orders up to max_active_orders
	if orders.size() < max_active_orders:
		order_spawn_cooldown -= delta
		if order_spawn_cooldown <= 0.0:
			create_order(0)
			order_spawn_cooldown = order_spawn_interval


func apply_command(cmd: Dictionary) -> Dictionary:
	if is_game_over:
		return {"ok": false, "reason": "game_over"}

	var cmd_type := int(cmd.get("type", -1))
	var player_id := int(cmd.get("player_id", 0))
	var p: Dictionary = cmd.get("payload", {})

	match cmd_type:
		CommandProtocol.CommandType.ACTIVATE_ORDER:
			return _handle_activate_order(player_id, int(p.get("order_id", -1)))
		CommandProtocol.CommandType.DROP_FOOD_TOOL:
			return _handle_drop_food_tool(player_id, int(p.get("item_id", -1)), StringName(p.get("station_id", "")))
		CommandProtocol.CommandType.TOOL_ACTION:
			return _handle_tool_action(player_id, StringName(p.get("station_id", "")))
		CommandProtocol.CommandType.TOOL_CANCEL:
			return _handle_tool_cancel(player_id, StringName(p.get("station_id", "")))
		CommandProtocol.CommandType.DROP_FOOD_PLATE:
			return _handle_drop_food_plate(player_id, int(p.get("item_id", -1)), int(p.get("plate_id", -1)))
		CommandProtocol.CommandType.SERVE_PLATE_ORDER:
			return _handle_serve_plate_order(player_id, int(p.get("plate_id", -1)), int(p.get("order_id", -1)))
		CommandProtocol.CommandType.TRASH_ITEM:
			return _handle_trash(int(p.get("item_id", -1)), int(p.get("plate_id", -1)))
		CommandProtocol.CommandType.ARROW_TRANSFER:
			return _handle_arrow_transfer(player_id, int(p.get("item_id", -1)), int(p.get("direction", 0)), int(p.get("target_player_id", 1)))
		_:
			return {"ok": false, "reason": "unhandled_command"}


func _handle_activate_order(_player_id: int, order_id: int) -> Dictionary:
	if not orders.has(order_id):
		return {"ok": false, "reason": "order_not_found"}
	var ord: Dictionary = orders[order_id]
	if int(ord["phase"]) != OrderPhase.AWAITING_ACTIVATION:
		return {"ok": false, "reason": "already_activated"}

	var pid := next_plate_id
	next_plate_id += 1
	plates[pid] = {
		"id": pid,
		"linked_order_id": order_id,
		"food_request": ord["required_items"].duplicate(),
		"contents": [],
	}
	ord["linked_plate_id"] = pid
	ord["phase"] = OrderPhase.ASSEMBLING
	state_changed.emit(&"order_activated", {"order_id": order_id, "plate_id": pid})
	return {"ok": true, "plate_id": pid}


func _handle_drop_food_tool(player_id: int, item_id: int, station_id: StringName) -> Dictionary:
	if not items.has(item_id) or not tools.has(station_id):
		return {"ok": false, "reason": "invalid_target"}
	var st: Dictionary = tools[station_id]
	if bool(st["is_working"]):
		return {"ok": false, "reason": "tool_busy"}
	var item: Dictionary = items[item_id]
	var food_state: Dictionary = GameCatalog.get_food_state(item["data_id"])
	if food_state.is_empty() or int(food_state["tool"]) != int(st["tool_type"]):
		return {"ok": false, "reason": "incompatible_tool"}

	st["is_working"] = true
	st["source_data_id"] = item["data_id"]
	st["result_data_id"] = food_state["result"]
	st["action_count"] = 0.0
	st["required_actions"] = float(food_state["timer"])
	st["owner_player_id"] = player_id
	items.erase(item_id)
	state_changed.emit(&"work_started", {"station_id": station_id, "source": st["source_data_id"]})
	return {"ok": true}


func _handle_tool_action(_player_id: int, station_id: StringName) -> Dictionary:
	if not tools.has(station_id):
		return {"ok": false, "reason": "station_not_found"}
	var st: Dictionary = tools[station_id]
	if not bool(st["is_working"]) or int(st["tool_type"]) != GameCatalog.ToolType.CUT_BOARD:
		return {"ok": false, "reason": "not_cutting"}
	st["action_count"] = float(st["action_count"]) + 1.0
	state_changed.emit(&"work_progress", {
		"station_id": station_id,
		"count": st["action_count"],
		"required": st["required_actions"],
	})
	if float(st["action_count"]) >= float(st["required_actions"]):
		_complete_tool_work(station_id)
	return {"ok": true}


func _complete_tool_work(station_id: StringName) -> void:
	var st: Dictionary = tools[station_id]
	var result_id: StringName = st["result_data_id"]
	var owner_id: int = int(st["owner_player_id"])
	st["is_working"] = false
	st["source_data_id"] = &""
	st["result_data_id"] = &""
	st["action_count"] = 0.0
	st["required_actions"] = 0.0
	# RepetitiveAction_Work / TimeCooking_Work OnComplete: eject cooked item onto workbench
	var ejected_id := spawn_loose_item(result_id, owner_id)
	state_changed.emit(&"work_completed", {"station_id": station_id, "ejected_item_id": ejected_id, "data_id": result_id})


func _handle_tool_cancel(_player_id: int, station_id: StringName) -> Dictionary:
	if not tools.has(station_id):
		return {"ok": false, "reason": "station_not_found"}
	var st: Dictionary = tools[station_id]
	if not bool(st["is_working"]):
		return {"ok": false, "reason": "not_working"}
	var raw_id: StringName = st["source_data_id"]
	var owner_id: int = int(st["owner_player_id"])
	st["is_working"] = false
	st["source_data_id"] = &""
	st["result_data_id"] = &""
	st["action_count"] = 0.0
	st["required_actions"] = 0.0
	var ejected_id := spawn_loose_item(raw_id, owner_id)
	state_changed.emit(&"work_canceled", {"station_id": station_id, "ejected_item_id": ejected_id})
	return {"ok": true}


func _handle_drop_food_plate(_player_id: int, item_id: int, plate_id: int) -> Dictionary:
	if not items.has(item_id) or not plates.has(plate_id):
		return {"ok": false, "reason": "invalid_target"}
	var plate: Dictionary = plates[plate_id]
	var oid: int = int(plate["linked_order_id"])
	if not orders.has(oid):
		return {"ok": false, "reason": "order_missing"}
	var ord: Dictionary = orders[oid]
	var data_id: StringName = items[item_id]["data_id"]

	# Only accept items still needed by this linked Order (count-aware for multi-item e.g. 2x BreadCook)
	var needed_count := 0
	for req in ord["required_items"]:
		if req == data_id:
			needed_count += 1
	var have_count := 0
	for col in ord["collected_items"]:
		if col == data_id:
			have_count += 1
	if have_count >= needed_count:
		return {"ok": false, "reason": "not_required_for_this_plate"}

	plate["contents"].append(data_id)
	ord["collected_items"].append(data_id)
	items.erase(item_id)
	state_changed.emit(&"ingredient_added_to_plate", {"plate_id": plate_id, "order_id": oid, "data_id": data_id})
	return {"ok": true}


func _handle_serve_plate_order(_player_id: int, plate_id: int, order_id: int) -> Dictionary:
	if not plates.has(plate_id) or not orders.has(order_id):
		return {"ok": false, "reason": "invalid_target"}
	var ord: Dictionary = orders[order_id]
	if int(ord["phase"]) != OrderPhase.ASSEMBLING:
		return {"ok": false, "reason": "order_not_assembling"}
	if int(ord["linked_plate_id"]) != plate_id:
		return {"ok": false, "reason": "wrong_linked_plate"}
	if ord["collected_items"].size() != ord["required_items"].size():
		return {"ok": false, "reason": "order_incomplete"}

	# OrderState_Fulfilled + MasterOrderController
	var pts: int = int(ord["score"])
	total_score += pts
	completed_orders += 1
	plates.erase(plate_id)
	orders.erase(order_id)
	state_changed.emit(&"order_fulfilled", {"order_id": order_id, "points": pts, "total_score": total_score, "completed": completed_orders})

	if completed_orders >= int(level_config.get("request_count", 5)):
		is_game_over = true
		is_victory = true
		state_changed.emit(&"level_ended", {"victory": true, "score": total_score, "completed": completed_orders, "failed": failed_orders})
	return {"ok": true, "points": pts}


func _fail_order(order_id: int) -> void:
	if not orders.has(order_id):
		return
	var ord: Dictionary = orders[order_id]
	var pid: int = int(ord["linked_plate_id"])
	if pid != -1 and plates.has(pid):
		plates.erase(pid)
	orders.erase(order_id)
	failed_orders += 1
	state_changed.emit(&"order_failed", {"order_id": order_id, "failed": failed_orders})


func _handle_trash(item_id: int, plate_id: int) -> Dictionary:
	if plate_id != -1 and plates.has(plate_id):
		var plate: Dictionary = plates[plate_id]
		var oid: int = int(plate["linked_order_id"])
		plate["contents"].clear()
		if orders.has(oid):
			orders[oid]["collected_items"].clear()
		state_changed.emit(&"plate_trashed", {"plate_id": plate_id})
		return {"ok": true}
	if item_id != -1 and items.has(item_id):
		items.erase(item_id)
		state_changed.emit(&"item_trashed", {"item_id": item_id})
		return {"ok": true}
	return {"ok": false, "reason": "nothing_to_trash"}


func _handle_arrow_transfer(player_id: int, item_id: int, direction: int, target_player_id: int) -> Dictionary:
	if not items.has(item_id):
		return {"ok": false, "reason": "item_not_found"}
	items[item_id]["owner_player_id"] = target_player_id
	state_changed.emit(&"item_arrow_transferred", {
		"item_id": item_id,
		"from_player": player_id,
		"to_player": target_player_id,
		"direction": direction,
	})
	return {"ok": true}
