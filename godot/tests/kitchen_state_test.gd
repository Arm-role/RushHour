extends SceneTree

## Headless unit tests verifying 100% parity with original RushHour FixCodeLayer business logic.
## Run: godot --headless --path godot --script res://tests/kitchen_state_test.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_test_order_spawns_food_and_decoys()
	_test_order_activation_spawns_linked_plate()
	_test_cut_board_requires_5_clicks_and_ejects()
	_test_pan_time_cooking_and_ejects()
	_test_two_stage_salmon_to_fried_salmon()
	_test_tool_cancel_ejects_raw_item()
	_test_ware_over_order_fulfills_and_destroys_both()
	_test_wrong_linked_plate_rejected()
	_test_order_timeout_destroys_linked_plate()
	_test_arrow_left_right_transfer()
	_test_level_request_count_victory()
	_test_endless_level_progression()

	print("RUSHHOUR_ORIGINAL_LOGIC_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", msg)


func _new_state(level: int = 1) -> KitchenState:
	var s := KitchenState.new()
	s.start_level(level, 42)
	return s


func _find_item(s: KitchenState, data_id: StringName) -> int:
	for id in s.items:
		if s.items[id]["data_id"] == data_id:
			return int(id)
	return -1


func _test_order_spawns_food_and_decoys() -> void:
	var s := _new_state(1)
	s.create_order(0, &"fried_egg")
	_assert(s.items.size() == 3, "Fried Egg should launch 1 raw Egg + 2 decoys")
	_assert(_find_item(s, &"egg") != -1, "Launched items must include raw Egg")


func _test_order_activation_spawns_linked_plate() -> void:
	var s := _new_state(1)
	var oid := s.create_order(0, &"fried_egg")
	_assert(s.orders[oid]["phase"] == KitchenState.OrderPhase.AWAITING_ACTIVATION, "Starts AwaitingActivation")
	var res := s.apply_command(CommandProtocol.activate_order(0, oid))
	_assert(bool(res["ok"]) and s.orders[oid]["phase"] == KitchenState.OrderPhase.ASSEMBLING, "Activates to Assembling")
	_assert(s.plates.has(int(res["plate_id"])), "Spawns LinkedPlate bound to order")


func _test_cut_board_requires_5_clicks_and_ejects() -> void:
	var s := _new_state(1)
	var mid := s.spawn_loose_item(&"mushroom", 0)
	s.apply_command(CommandProtocol.drop_food_on_tool(0, mid, &"cut_board_1"))
	for i in range(4):
		s.apply_command(CommandProtocol.tool_action(0, &"cut_board_1"))
	_assert(bool(s.tools[&"cut_board_1"]["is_working"]), "Should still be cutting after 4 clicks")
	s.apply_command(CommandProtocol.tool_action(0, &"cut_board_1"))
	_assert(not bool(s.tools[&"cut_board_1"]["is_working"]), "5th click finishes cutting")
	_assert(_find_item(s, &"mushroom_slide") != -1, "Ejects mushroom_slide onto workbench")


func _test_pan_time_cooking_and_ejects() -> void:
	var s := _new_state(1)
	var eid := s.spawn_loose_item(&"egg", 0)
	s.apply_command(CommandProtocol.drop_food_on_tool(0, eid, &"pan_1"))
	s.tick(4.0)
	_assert(bool(s.tools[&"pan_1"]["is_working"]), "Egg takes 5s on Pan")
	s.tick(1.5)
	_assert(not bool(s.tools[&"pan_1"]["is_working"]) and _find_item(s, &"egg_star") != -1, "Ejects egg_star after 5s")


func _test_two_stage_salmon_to_fried_salmon() -> void:
	var s := _new_state(2)
	var sid := s.spawn_loose_item(&"salmon", 0)
	s.apply_command(CommandProtocol.drop_food_on_tool(0, sid, &"cut_board_1"))
	for i in range(5):
		s.apply_command(CommandProtocol.tool_action(0, &"cut_board_1"))
	var slide_id := _find_item(s, &"salmon_slide")
	_assert(slide_id != -1, "Stage 1: Salmon -> CutBoard (5 clicks) -> SalmonSlide")
	s.apply_command(CommandProtocol.drop_food_on_tool(0, slide_id, &"pan_1"))
	s.tick(5.5)
	_assert(_find_item(s, &"fried_salmon") != -1, "Stage 2: SalmonSlide -> Pan (5s) -> FriedSalmon")


func _test_tool_cancel_ejects_raw_item() -> void:
	var s := _new_state(1)
	var bid := s.spawn_loose_item(&"bread", 0)
	s.apply_command(CommandProtocol.drop_food_on_tool(0, bid, &"pan_1"))
	s.apply_command(CommandProtocol.tool_cancel(0, &"pan_1"))
	_assert(not bool(s.tools[&"pan_1"]["is_working"]) and _find_item(s, &"bread") != -1, "Cancel ejects raw Bread")


func _test_ware_over_order_fulfills_and_destroys_both() -> void:
	var s := _new_state(1)
	var oid := s.create_order(0, &"fried_egg")
	var act := s.apply_command(CommandProtocol.activate_order(0, oid))
	var pid := int(act["plate_id"])
	var egg_id := _find_item(s, &"egg")
	s.apply_command(CommandProtocol.drop_food_on_tool(0, egg_id, &"pan_1"))
	s.tick(5.2)
	var cooked_id := _find_item(s, &"egg_star")
	s.apply_command(CommandProtocol.drop_food_on_plate(0, cooked_id, pid))
	var serve := s.apply_command(CommandProtocol.serve_plate_on_order(0, pid, oid))
	_assert(bool(serve["ok"]) and s.total_score == 200 and s.completed_orders == 1, "WareOverOrder awards 200")
	_assert(not s.orders.has(oid) and not s.plates.has(pid), "Fulfilled order and LinkedPlate are both destroyed")


func _test_wrong_linked_plate_rejected() -> void:
	var s := _new_state(1)
	var o1 := s.create_order(0, &"fried_egg")
	var o2 := s.create_order(0, &"fried_egg")
	var p1 := int(s.apply_command(CommandProtocol.activate_order(0, o1))["plate_id"])
	s.apply_command(CommandProtocol.activate_order(0, o2))
	var cooked := s.spawn_loose_item(&"egg_star", 0)
	s.apply_command(CommandProtocol.drop_food_on_plate(0, cooked, p1))
	var res := s.apply_command(CommandProtocol.serve_plate_on_order(0, p1, o2))
	_assert(not bool(res["ok"]) and res["reason"] == "wrong_linked_plate", "Plate must match its own LinkedOrder")


func _test_order_timeout_destroys_linked_plate() -> void:
	var s := _new_state(1)
	var oid := s.create_order(0, &"fried_egg")
	var pid := int(s.apply_command(CommandProtocol.activate_order(0, oid))["plate_id"])
	s.tick(31.0)
	_assert(not s.orders.has(oid) and not s.plates.has(pid) and s.failed_orders == 1, "Timeout destroys both Order & LinkedPlate")


func _test_arrow_left_right_transfer() -> void:
	var s := _new_state(1)
	var tid := s.spawn_loose_item(&"tomato", 0)
	s.apply_command(CommandProtocol.arrow_transfer(0, tid, 1, 1))
	_assert(s.items[tid]["owner_player_id"] == 1, "ArrowTransfer moves loose item to target player")


func _test_level_request_count_victory() -> void:
	var s := _new_state(1)
	for i in range(5):
		var oid := s.create_order(0, &"fried_egg")
		var pid := int(s.apply_command(CommandProtocol.activate_order(0, oid))["plate_id"])
		var cooked := s.spawn_loose_item(&"egg_star", 0)
		s.apply_command(CommandProtocol.drop_food_on_plate(0, cooked, pid))
		s.apply_command(CommandProtocol.serve_plate_on_order(0, pid, oid))
	_assert(s.is_game_over and s.is_victory and s.total_score == 1000, "Level 1 clears at RequestCount=5")


func _test_endless_level_progression() -> void:
	var l8 := GameCatalog.get_level(8)
	var l9 := GameCatalog.get_level(9)
	_assert(int(l8["request_count"]) == 23 and int(l9["request_count"]) == 26, "Endless levels increment RequestCount by +3")
