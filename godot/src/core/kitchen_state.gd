class_name KitchenState
extends RefCounted

## Pure simulation state for RushHour (Single Source of Truth).
## No SceneTree / Node / Network dependencies so it can be unit-tested headlessly
## and synchronized cleanly over any multiplayer transport (including snapshot resync).

signal state_changed(event_name: StringName, details: Dictionary)

const ORDER_EXPIRE_PENALTY: int = 30
const MAX_PLATE_ITEMS: int = 4

var level_number: int = 1
var level_config: Dictionary = {}
var next_item_id: int = 1
var next_order_id: int = 1
var score: int = 0
var served_count: int = 0
var missed_count: int = 0
var time_remaining: float = 120.0
var order_spawn_cooldown: float = 0.0
var is_game_over: bool = false
var is_victory: bool = false

## Active loose food items keyed by int instance_id -> Dictionary
var items: Dictionary = {}
## Active customer orders keyed by int order_id -> Dictionary
var orders: Dictionary = {}
## Stations keyed by StringName station_id -> Dictionary
var stations: Dictionary = {}
## Player held item keyed by int player_id -> int item_id (-1 if empty)
var player_hands: Dictionary = {}

var _rng := RandomNumberGenerator.new()


func start_level(lvl_num: int = 1, seed_value: int = 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()

	level_number = clampi(lvl_num, 1, GameCatalog.LEVELS.size())
	level_config = GameCatalog.get_level(level_number)
	next_item_id = 1
	next_order_id = 1
	score = 0
	served_count = 0
	missed_count = 0
	time_remaining = float(level_config.get("duration", 120.0))
	order_spawn_cooldown = 0.5
	is_game_over = false
	is_victory = false
	items.clear()
	orders.clear()
	player_hands.clear()
	_init_default_stations()
	state_changed.emit(&"level_started", {"level": level_number, "config": level_config})


func _init_default_stations() -> void:
	stations = {
		&"cut_board_1": {"id": &"cut_board_1", "type": &"cut_board", "item_id": -1, "plate_contents": []},
		&"pan_1": {"id": &"pan_1", "type": &"pan", "item_id": -1, "plate_contents": []},
		&"plate_1": {"id": &"plate_1", "type": &"plate", "item_id": -1, "plate_contents": []},
		&"plate_2": {"id": &"plate_2", "type": &"plate", "item_id": -1, "plate_contents": []},
	}


func export_snapshot() -> Dictionary:
	var wire_items: Dictionary = {}
	for id in items:
		var it: Dictionary = items[id]
		wire_items[str(id)] = {
			"id": int(it["id"]),
			"data_id": String(it["data_id"]),
			"owner_player_id": int(it["owner_player_id"]),
			"held_by": int(it["held_by"]),
			"station_id": String(it["station_id"]),
			"processing": bool(it["processing"]),
			"progress": float(it["progress"]),
			"duration": float(it["duration"]),
			"result_id": String(it["result_id"]),
		}

	var wire_orders: Dictionary = {}
	for oid in orders:
		var ord: Dictionary = orders[oid]
		var ings: Array[String] = []
		for ing in ord["ingredients"]:
			ings.append(String(ing))
		wire_orders[str(oid)] = {
			"id": int(ord["id"]),
			"recipe_id": String(ord["recipe_id"]),
			"name": String(ord["name"]),
			"ingredients": ings,
			"score": int(ord["score"]),
			"time_limit": float(ord["time_limit"]),
			"time_left": float(ord["time_left"]),
		}

	var wire_stations: Dictionary = {}
	for st_id in stations:
		var st: Dictionary = stations[st_id]
		var p_list: Array[String] = []
		for c in st["plate_contents"]:
			p_list.append(String(c))
		wire_stations[String(st_id)] = {
			"id": String(st["id"]),
			"type": String(st["type"]),
			"item_id": int(st["item_id"]),
			"plate_contents": p_list,
		}

	var wire_hands: Dictionary = {}
	for pid in player_hands:
		wire_hands[str(pid)] = int(player_hands[pid])

	return {
		"level_number": level_number,
		"next_item_id": next_item_id,
		"next_order_id": next_order_id,
		"score": score,
		"served_count": served_count,
		"missed_count": missed_count,
		"time_remaining": time_remaining,
		"order_spawn_cooldown": order_spawn_cooldown,
		"is_game_over": is_game_over,
		"is_victory": is_victory,
		"items": wire_items,
		"orders": wire_orders,
		"stations": wire_stations,
		"player_hands": wire_hands,
	}


func apply_snapshot(snap: Dictionary) -> void:
	level_number = int(snap.get("level_number", 1))
	level_config = GameCatalog.get_level(level_number)
	next_item_id = int(snap.get("next_item_id", 1))
	next_order_id = int(snap.get("next_order_id", 1))
	score = int(snap.get("score", 0))
	served_count = int(snap.get("served_count", 0))
	missed_count = int(snap.get("missed_count", 0))
	time_remaining = float(snap.get("time_remaining", 120.0))
	order_spawn_cooldown = float(snap.get("order_spawn_cooldown", 1.0))
	is_game_over = bool(snap.get("is_game_over", false))
	is_victory = bool(snap.get("is_victory", false))

	items.clear()
	var wire_items: Dictionary = snap.get("items", {})
	for k in wire_items:
		var it: Dictionary = wire_items[k]
		var id := int(it["id"])
		items[id] = {
			"id": id,
			"data_id": StringName(String(it["data_id"])),
			"owner_player_id": int(it["owner_player_id"]),
			"held_by": int(it["held_by"]),
			"station_id": StringName(String(it["station_id"])),
			"processing": bool(it["processing"]),
			"progress": float(it["progress"]),
			"duration": float(it["duration"]),
			"result_id": StringName(String(it["result_id"])),
		}

	orders.clear()
	var wire_orders: Dictionary = snap.get("orders", {})
	for k in wire_orders:
		var ord: Dictionary = wire_orders[k]
		var oid := int(ord["id"])
		var ings: Array[StringName] = []
		for ing in ord.get("ingredients", []):
			ings.append(StringName(String(ing)))
		orders[oid] = {
			"id": oid,
			"recipe_id": StringName(String(ord["recipe_id"])),
			"name": String(ord["name"]),
			"ingredients": ings,
			"score": int(ord["score"]),
			"time_limit": float(ord["time_limit"]),
			"time_left": float(ord["time_left"]),
		}

	stations.clear()
	var wire_stations: Dictionary = snap.get("stations", {})
	for k in wire_stations:
		var st: Dictionary = wire_stations[k]
		var st_id := StringName(String(st["id"]))
		var p_list: Array[StringName] = []
		for c in st.get("plate_contents", []):
			p_list.append(StringName(String(c)))
		stations[st_id] = {
			"id": st_id,
			"type": StringName(String(st["type"])),
			"item_id": int(st["item_id"]),
			"plate_contents": p_list,
		}

	player_hands.clear()
	var wire_hands: Dictionary = snap.get("player_hands", {})
	for k in wire_hands:
		player_hands[int(k)] = int(wire_hands[k])

	state_changed.emit(&"snapshot_applied", {"score": score, "level": level_number})


func handle_player_disconnect(player_id: int) -> void:
	## Safely releases any item held by a disconnected player without breaking the match.
	var held_id := get_held_item_id(player_id)
	if held_id != -1 and items.has(held_id):
		items[held_id]["held_by"] = -1
	player_hands.erase(player_id)
	state_changed.emit(&"player_disconnected", {"player_id": player_id, "released_item_id": held_id})


func get_held_item_id(player_id: int) -> int:
	return int(player_hands.get(player_id, -1))


func spawn_item(data_id: StringName, owner_player_id: int = 0, auto_hold: bool = true) -> int:
	if not GameCatalog.ITEMS.has(data_id):
		return -1
	if auto_hold and get_held_item_id(owner_player_id) != -1:
		return -1
	var id := next_item_id
	next_item_id += 1
	items[id] = {
		"id": id,
		"data_id": data_id,
		"owner_player_id": owner_player_id,
		"held_by": owner_player_id if auto_hold else -1,
		"station_id": &"",
		"processing": false,
		"progress": 0.0,
		"duration": 0.0,
		"result_id": &"",
	}
	if auto_hold:
		player_hands[owner_player_id] = id
	state_changed.emit(&"item_spawned", items[id])
	return id


func spawn_order(forced_recipe_id: StringName = &"") -> int:
	var pool: Array = level_config.get("recipes", [])
	if forced_recipe_id == &"" and pool.is_empty():
		return -1
	var recipe_id: StringName = forced_recipe_id
	if recipe_id == &"":
		recipe_id = pool[_rng.randi_range(0, pool.size() - 1)]
	if not GameCatalog.RECIPES.has(recipe_id):
		return -1
	var recipe: Dictionary = GameCatalog.RECIPES[recipe_id]
	var oid := next_order_id
	next_order_id += 1
	orders[oid] = {
		"id": oid,
		"recipe_id": recipe_id,
		"name": recipe["name"],
		"ingredients": recipe["ingredients"].duplicate(),
		"score": int(recipe["score"]),
		"time_limit": float(recipe["time_limit"]),
		"time_left": float(recipe["time_limit"]),
	}
	state_changed.emit(&"order_spawned", orders[oid])
	return oid


func tick(delta: float) -> void:
	if is_game_over or delta <= 0.0:
		return

	time_remaining = maxf(0.0, time_remaining - delta)
	if time_remaining <= 0.0:
		is_game_over = true
		is_victory = score >= int(level_config.get("target_score", 0))
		state_changed.emit(&"level_ended", {
			"victory": is_victory,
			"score": score,
			"served": served_count,
			"missed": missed_count,
		})
		return

	for station_id in stations:
		var st: Dictionary = stations[station_id]
		var item_id: int = int(st["item_id"])
		if item_id == -1 or not items.has(item_id):
			continue
		var item: Dictionary = items[item_id]
		if not bool(item["processing"]):
			continue
		item["progress"] = float(item["progress"]) + delta
		if float(item["progress"]) >= float(item["duration"]):
			item["data_id"] = item["result_id"]
			item["processing"] = false
			item["progress"] = 1.0
			item["duration"] = 0.0
			item["result_id"] = &""
			state_changed.emit(&"item_processed", {
				"item_id": item_id,
				"station_id": station_id,
				"new_data_id": item["data_id"],
			})

	var expired_ids: Array[int] = []
	for oid in orders:
		var ord: Dictionary = orders[oid]
		ord["time_left"] = float(ord["time_left"]) - delta
		if float(ord["time_left"]) <= 0.0:
			expired_ids.append(int(oid))
	for oid in expired_ids:
		orders.erase(oid)
		missed_count += 1
		score = maxi(0, score - ORDER_EXPIRE_PENALTY)
		state_changed.emit(&"order_expired", {"order_id": oid, "score": score})

	var max_orders: int = int(level_config.get("max_orders", 4))
	if orders.size() < max_orders:
		order_spawn_cooldown -= delta
		if order_spawn_cooldown <= 0.0:
			spawn_order()
			order_spawn_cooldown = float(level_config.get("spawn_interval", 10.0))


func apply_command(cmd: Dictionary) -> Dictionary:
	if is_game_over:
		return {"ok": false, "reason": "game_over"}

	var cmd_type: int = int(cmd.get("type", -1))
	var player_id: int = int(cmd.get("player_id", 0))
	var payload: Dictionary = cmd.get("payload", {})

	match cmd_type:
		CommandProtocol.CommandType.SPAWN_ITEM:
			var data_id := StringName(payload.get("data_id", ""))
			var new_id := spawn_item(data_id, player_id, true)
			if new_id == -1:
				return {"ok": false, "reason": "cannot_spawn_or_hands_full"}
			return {"ok": true, "item_id": new_id}
		CommandProtocol.CommandType.PICK_UP:
			return _handle_pick_up(player_id, int(payload.get("item_id", -1)))
		CommandProtocol.CommandType.DROP_ON:
			return _handle_drop_on(player_id, int(payload.get("item_id", -1)), StringName(payload.get("station_id", "")))
		CommandProtocol.CommandType.TRANSFER_ITEM:
			return _handle_transfer(player_id, int(payload.get("item_id", -1)), int(payload.get("target_player_id", -1)))
		CommandProtocol.CommandType.SERVE_ORDER:
			return _handle_serve_plate(player_id, StringName(payload.get("station_id", "")))
		CommandProtocol.CommandType.TRASH_ITEM:
			return _handle_trash(player_id, int(payload.get("item_id", -1)), StringName(payload.get("station_id", "")))
		_:
			return {"ok": false, "reason": "unhandled_command"}


func _handle_pick_up(player_id: int, item_id: int) -> Dictionary:
	if get_held_item_id(player_id) != -1:
		return {"ok": false, "reason": "hands_full"}
	if not items.has(item_id):
		return {"ok": false, "reason": "item_not_found"}
	var item: Dictionary = items[item_id]
	if bool(item["processing"]):
		return {"ok": false, "reason": "item_still_processing"}
	if int(item["held_by"]) != -1 and int(item["held_by"]) != player_id:
		return {"ok": false, "reason": "already_held"}

	var old_station: StringName = item["station_id"]
	if old_station != &"" and stations.has(old_station) and int(stations[old_station]["item_id"]) == item_id:
		stations[old_station]["item_id"] = -1
	item["station_id"] = &""
	item["held_by"] = player_id
	player_hands[player_id] = item_id
	state_changed.emit(&"item_picked_up", {"item_id": item_id, "player_id": player_id})
	return {"ok": true}


func _handle_drop_on(player_id: int, item_id: int, station_id: StringName) -> Dictionary:
	if not items.has(item_id):
		return {"ok": false, "reason": "item_not_found"}
	if not stations.has(station_id):
		return {"ok": false, "reason": "station_not_found"}
	var item: Dictionary = items[item_id]
	if int(item["held_by"]) != player_id:
		return {"ok": false, "reason": "not_holding_item"}

	var st: Dictionary = stations[station_id]
	var st_type: StringName = st["type"]

	if st_type == &"plate":
		if not GameCatalog.is_plateable(item["data_id"]):
			return {"ok": false, "reason": "item_not_plateable"}
		var plate_list: Array = st["plate_contents"]
		if plate_list.size() >= MAX_PLATE_ITEMS:
			return {"ok": false, "reason": "plate_full"}
		plate_list.append(item["data_id"])
		player_hands[player_id] = -1
		items.erase(item_id)
		state_changed.emit(&"item_plated", {
			"station_id": station_id,
			"data_id": item["data_id"],
			"plate_contents": plate_list.duplicate(),
		})
		return {"ok": true}

	if st_type == &"cut_board" or st_type == &"pan":
		if int(st["item_id"]) != -1:
			return {"ok": false, "reason": "station_occupied"}
		var rule: Dictionary = GameCatalog.get_process_rule(st_type, item["data_id"])
		if rule.is_empty():
			return {"ok": false, "reason": "incompatible_tool"}
		item["held_by"] = -1
		item["station_id"] = station_id
		item["processing"] = true
		item["progress"] = 0.0
		item["duration"] = float(rule["duration"])
		item["result_id"] = rule["result"]
		st["item_id"] = item_id
		player_hands[player_id] = -1
		state_changed.emit(&"item_processing_started", {
			"item_id": item_id,
			"station_id": station_id,
			"duration": item["duration"],
		})
		return {"ok": true}

	return {"ok": false, "reason": "unsupported_station"}


func _handle_serve_plate(_player_id: int, station_id: StringName) -> Dictionary:
	if not stations.has(station_id) or stations[station_id]["type"] != &"plate":
		return {"ok": false, "reason": "not_a_plate"}
	var plate_list: Array = stations[station_id]["plate_contents"]
	if plate_list.is_empty():
		return {"ok": false, "reason": "plate_empty"}

	var best_oid: int = -1
	var best_time: float = INF
	for oid in orders:
		var ord: Dictionary = orders[oid]
		if GameCatalog.match_recipe_ids(plate_list, ord["recipe_id"]):
			if float(ord["time_left"]) < best_time:
				best_time = float(ord["time_left"])
				best_oid = int(oid)

	if best_oid == -1:
		state_changed.emit(&"serve_failed", {"station_id": station_id, "contents": plate_list.duplicate()})
		return {"ok": false, "reason": "no_matching_order"}

	var served_order: Dictionary = orders[best_oid]
	var base_score: int = int(served_order["score"])
	var speed_ratio: float = clampf(float(served_order["time_left"]) / maxf(1.0, float(served_order["time_limit"])), 0.0, 1.0)
	var tip_bonus: int = int(round(base_score * 0.25 * speed_ratio))
	score += base_score + tip_bonus
	served_count += 1
	orders.erase(best_oid)
	plate_list.clear()

	state_changed.emit(&"order_served", {
		"order_id": best_oid,
		"recipe_id": served_order["recipe_id"],
		"points": base_score + tip_bonus,
		"score": score,
	})
	return {"ok": true, "points": base_score + tip_bonus}


func _handle_transfer(player_id: int, item_id: int, target_player_id: int) -> Dictionary:
	if not items.has(item_id):
		return {"ok": false, "reason": "item_not_found"}
	if int(items[item_id]["held_by"]) != player_id:
		return {"ok": false, "reason": "not_holding_item"}
	if get_held_item_id(target_player_id) != -1:
		return {"ok": false, "reason": "target_hands_full"}

	var item: Dictionary = items[item_id]
	player_hands[player_id] = -1
	item["held_by"] = target_player_id
	item["owner_player_id"] = target_player_id
	item["station_id"] = &""
	player_hands[target_player_id] = item_id
	state_changed.emit(&"item_transferred", {
		"item_id": item_id,
		"from_player_id": player_id,
		"to_player_id": target_player_id,
	})
	return {"ok": true}


func _handle_trash(player_id: int, item_id: int, station_id: StringName) -> Dictionary:
	if station_id != &"" and stations.has(station_id) and stations[station_id]["type"] == &"plate":
		stations[station_id]["plate_contents"].clear()
		state_changed.emit(&"plate_cleared", {"station_id": station_id})
		return {"ok": true}

	if not items.has(item_id):
		return {"ok": false, "reason": "item_not_found"}
	var item: Dictionary = items[item_id]
	if int(item["held_by"]) == player_id:
		player_hands[player_id] = -1
	var old_station: StringName = item["station_id"]
	if old_station != &"" and stations.has(old_station) and int(stations[old_station]["item_id"]) == item_id:
		stations[old_station]["item_id"] = -1
	items.erase(item_id)
	state_changed.emit(&"item_trashed", {"item_id": item_id})
	return {"ok": true}
