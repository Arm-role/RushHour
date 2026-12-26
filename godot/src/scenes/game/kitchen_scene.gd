extends Control

## Minimal playable Phase 1 Offline Kitchen Scene.
## All game rules live in KitchenState; this view only dispatches commands
## and reflects state updates onto Godot UI controls.

const LOCAL_PLAYER_ID: int = 0

var state := KitchenState.new()
var current_level: int = 1
var status_message: String = "Click an ingredient bin to pick up, then click CutBoard, Pan, or Plate."

var _lbl_level: Label
var _lbl_score: Label
var _lbl_timer: Label
var _lbl_hand: Label
var _lbl_status: Label
var _orders_box: HBoxContainer
var _station_widgets: Dictionary = {}
var _overlay_panel: PanelContainer
var _lbl_overlay: Label
var _btn_next_level: Button


func _ready() -> void:
	_build_ui()
	state.state_changed.connect(_on_state_changed)
	_start_level(1)


func _process(delta: float) -> void:
	state.tick(delta)
	_refresh_dynamic_ui()


func _start_level(level_num: int) -> void:
	current_level = clampi(level_num, 1, GameCatalog.LEVELS.size())
	_overlay_panel.visible = false
	state.start_level(current_level)
	state.spawn_order()
	status_message = "Started %s — serve orders before time runs out!" % String(state.level_config["name"])
	_refresh_all()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color("#1b1f2a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 16)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.add_child(root_vbox)
	add_child(margin)

	# 1. Top HUD Bar
	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 24)
	_lbl_level = Label.new()
	_lbl_level.add_theme_font_size_override("font_size", 28)
	_lbl_score = Label.new()
	_lbl_score.add_theme_font_size_override("font_size", 28)
	_lbl_timer = Label.new()
	_lbl_timer.add_theme_font_size_override("font_size", 28)
	var btn_restart := Button.new()
	btn_restart.text = "Restart Level"
	btn_restart.pressed.connect(func(): _start_level(current_level))
	hud.add_child(_lbl_level)
	hud.add_child(_lbl_score)
	hud.add_child(_lbl_timer)
	hud.add_child(btn_restart)
	root_vbox.add_child(hud)

	# 2. Active Orders Row
	var orders_header := Label.new()
	orders_header.text = "Active Orders"
	orders_header.add_theme_font_size_override("font_size", 22)
	root_vbox.add_child(orders_header)

	_orders_box = HBoxContainer.new()
	_orders_box.custom_minimum_size = Vector2(0, 140)
	_orders_box.add_theme_constant_override("separation", 16)
	root_vbox.add_child(_orders_box)

	# 3. Kitchen Stations Row
	var stations_header := Label.new()
	stations_header.text = "Kitchen Stations"
	stations_header.add_theme_font_size_override("font_size", 22)
	root_vbox.add_child(stations_header)

	var stations_row := HBoxContainer.new()
	stations_row.add_theme_constant_override("separation", 18)
	stations_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(stations_row)

	for st_id in [&"cut_board_1", &"pan_1", &"plate_1", &"plate_2"]:
		var card := _make_station_card(st_id)
		stations_row.add_child(card)

	# Trash station button
	var trash_card := PanelContainer.new()
	trash_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var trash_vb := VBoxContainer.new()
	var trash_btn := Button.new()
	trash_btn.text = "TRASH BOX\n(Discard Held Item)"
	trash_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	trash_btn.pressed.connect(_on_trash_pressed)
	trash_vb.add_child(trash_btn)
	trash_card.add_child(trash_vb)
	stations_row.add_child(trash_card)

	# 4. Ingredient Bins Row
	var bins_header := Label.new()
	bins_header.text = "Ingredient Bins (Click to Pick Up)"
	bins_header.add_theme_font_size_override("font_size", 22)
	root_vbox.add_child(bins_header)

	var bins_row := HBoxContainer.new()
	bins_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(bins_row)

	for raw_id in GameCatalog.get_raw_ids():
		var btn := Button.new()
		btn.text = GameCatalog.get_item_name(raw_id)
		btn.custom_minimum_size = Vector2(180, 64)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func(): _on_spawn_bin(raw_id))
		bins_row.add_child(btn)

	# 5. Player Hand & Feedback Bar
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 24)
	_lbl_hand = Label.new()
	_lbl_hand.add_theme_font_size_override("font_size", 24)
	_lbl_status = Label.new()
	_lbl_status.add_theme_font_size_override("font_size", 20)
	_lbl_status.modulate = Color("#a8dadc")
	footer.add_child(_lbl_hand)
	footer.add_child(_lbl_status)
	root_vbox.add_child(footer)

	# 6. End-of-Level Overlay
	_overlay_panel = PanelContainer.new()
	_overlay_panel.visible = false
	_overlay_panel.set_anchors_preset(Control.PRESET_CENTER)
	_overlay_panel.custom_minimum_size = Vector2(520, 260)
	var ov_box := VBoxContainer.new()
	ov_box.alignment = BoxContainer.ALIGNMENT_CENTER
	ov_box.add_theme_constant_override("separation", 16)
	_lbl_overlay = Label.new()
	_lbl_overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_overlay.add_theme_font_size_override("font_size", 26)
	var ov_btns := HBoxContainer.new()
	ov_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	ov_btns.add_theme_constant_override("separation", 16)
	var btn_retry := Button.new()
	btn_retry.text = "Play Again"
	btn_retry.pressed.connect(func(): _start_level(current_level))
	_btn_next_level = Button.new()
	_btn_next_level.text = "Next Level"
	_btn_next_level.pressed.connect(func(): _start_level(current_level + 1))
	ov_btns.add_child(btn_retry)
	ov_btns.add_child(_btn_next_level)
	ov_box.add_child(_lbl_overlay)
	ov_box.add_child(ov_btns)
	_overlay_panel.add_child(ov_box)
	add_child(_overlay_panel)


func _make_station_card(station_id: StringName) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.text = String(station_id).to_upper().replace("_", " ")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)

	var content_lbl := Label.new()
	content_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.value = 0.0
	bar.visible = not String(station_id).begins_with("plate")

	var main_btn := Button.new()
	main_btn.text = "Interact"
	main_btn.custom_minimum_size = Vector2(0, 48)
	main_btn.pressed.connect(func(): _on_station_interact(station_id))

	vb.add_child(title)
	vb.add_child(content_lbl)
	vb.add_child(bar)
	vb.add_child(main_btn)

	if String(station_id).begins_with("plate"):
		var plate_actions := HBoxContainer.new()
		var btn_serve := Button.new()
		btn_serve.text = "Serve"
		btn_serve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_serve.pressed.connect(func(): _on_serve_plate(station_id))
		var btn_clear := Button.new()
		btn_clear.text = "Clear"
		btn_clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_clear.pressed.connect(func(): _on_clear_plate(station_id))
		plate_actions.add_child(btn_serve)
		plate_actions.add_child(btn_clear)
		vb.add_child(plate_actions)

	panel.add_child(vb)
	_station_widgets[station_id] = {
		"label": content_lbl,
		"progress": bar,
		"button": main_btn,
	}
	return panel


func _on_spawn_bin(raw_id: StringName) -> void:
	var res := state.apply_command(CommandProtocol.make_command(
		CommandProtocol.CommandType.SPAWN_ITEM,
		LOCAL_PLAYER_ID,
		{"data_id": raw_id}
	))
	if not bool(res["ok"]):
		status_message = "Cannot pick up: %s" % String(res.get("reason", ""))
	else:
		status_message = "Picked up %s" % GameCatalog.get_item_name(raw_id)
	_refresh_all()


func _on_station_interact(station_id: StringName) -> void:
	var held_id := state.get_held_item_id(LOCAL_PLAYER_ID)
	var st: Dictionary = state.stations[station_id]

	if held_id != -1:
		var res := state.apply_command(CommandProtocol.drop_on(LOCAL_PLAYER_ID, held_id, station_id))
		if bool(res["ok"]):
			status_message = "Placed item on %s" % String(station_id)
		else:
			status_message = "Cannot place here: %s" % String(res.get("reason", ""))
	elif int(st["item_id"]) != -1:
		var res := state.apply_command(CommandProtocol.pick_up(LOCAL_PLAYER_ID, int(st["item_id"])))
		if bool(res["ok"]):
			status_message = "Picked up cooked item from %s" % String(station_id)
		else:
			status_message = "Wait: %s" % String(res.get("reason", ""))
	_refresh_all()


func _on_serve_plate(station_id: StringName) -> void:
	var res := state.apply_command(CommandProtocol.make_command(
		CommandProtocol.CommandType.SERVE_ORDER,
		LOCAL_PLAYER_ID,
		{"station_id": station_id}
	))
	if bool(res["ok"]):
		status_message = "Order served! +%d pts" % int(res.get("points", 0))
	else:
		status_message = "Serve failed: %s" % String(res.get("reason", ""))
	_refresh_all()


func _on_clear_plate(station_id: StringName) -> void:
	state.apply_command(CommandProtocol.make_command(
		CommandProtocol.CommandType.TRASH_ITEM,
		LOCAL_PLAYER_ID,
		{"station_id": station_id}
	))
	status_message = "Cleared %s" % String(station_id)
	_refresh_all()


func _on_trash_pressed() -> void:
	var held_id := state.get_held_item_id(LOCAL_PLAYER_ID)
	if held_id == -1:
		status_message = "Hands are already empty."
		_refresh_all()
		return
	state.apply_command(CommandProtocol.trash_item(LOCAL_PLAYER_ID, held_id))
	status_message = "Discarded held item."
	_refresh_all()


func _on_state_changed(event_name: StringName, details: Dictionary) -> void:
	if event_name == &"level_ended":
		var won := bool(details.get("victory", false))
		_lbl_overlay.text = "%s\nScore: %d / %d\nServed: %d | Missed: %d" % [
			"LEVEL CLEAR!" if won else "TIME UP!",
			int(details.get("score", 0)),
			int(state.level_config.get("target_score", 0)),
			int(details.get("served", 0)),
			int(details.get("missed", 0)),
		]
		_btn_next_level.visible = won and current_level < GameCatalog.LEVELS.size()
		_overlay_panel.visible = true
	_refresh_all()


func _refresh_all() -> void:
	_lbl_level.text = String(state.level_config.get("name", "RushHour"))
	_lbl_score.text = "Score: %d / %d" % [state.score, int(state.level_config.get("target_score", 0))]
	var held_id := state.get_held_item_id(LOCAL_PLAYER_ID)
	if held_id != -1 and state.items.has(held_id):
		_lbl_hand.text = "Holding: [ %s ]" % GameCatalog.get_item_name(state.items[held_id]["data_id"])
	else:
		_lbl_hand.text = "Holding: (Empty)"
	_lbl_status.text = status_message
	_rebuild_orders_ui()
	_refresh_dynamic_ui()


func _rebuild_orders_ui() -> void:
	for child in _orders_box.get_children():
		child.queue_free()
	for oid in state.orders:
		var ord: Dictionary = state.orders[oid]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(260, 120)
		var vb := VBoxContainer.new()
		var name_lbl := Label.new()
		name_lbl.text = "#%d %s (+%d)" % [int(ord["id"]), String(ord["name"]), int(ord["score"])]
		var ing_names: Array[String] = []
		for ing in ord["ingredients"]:
			ing_names.append(GameCatalog.get_item_name(ing))
		var ing_lbl := Label.new()
		ing_lbl.text = "Needs: " + " + ".join(ing_names)
		ing_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var time_bar := ProgressBar.new()
		time_bar.max_value = float(ord["time_limit"])
		time_bar.value = float(ord["time_left"])
		vb.add_child(name_lbl)
		vb.add_child(ing_lbl)
		vb.add_child(time_bar)
		card.add_child(vb)
		_orders_box.add_child(card)


func _refresh_dynamic_ui() -> void:
	_lbl_timer.text = "Time: %02d:%02d" % [int(state.time_remaining) / 60, int(state.time_remaining) % 60]
	for st_id in _station_widgets:
		var w: Dictionary = _station_widgets[st_id]
		var st: Dictionary = state.stations[st_id]
		var lbl: Label = w["label"]
		var bar: ProgressBar = w["progress"]
		if st["type"] == &"plate":
			var contents: Array = st["plate_contents"]
			if contents.is_empty():
				lbl.text = "(Empty Plate)"
			else:
				var names: Array[String] = []
				for c in contents:
					names.append(GameCatalog.get_item_name(c))
				lbl.text = "\n".join(names)
		else:
			var item_id: int = int(st["item_id"])
			if item_id == -1 or not state.items.has(item_id):
				lbl.text = "(Empty)"
				bar.value = 0.0
			else:
				var item: Dictionary = state.items[item_id]
				if bool(item["processing"]):
					lbl.text = "Cooking %s..." % GameCatalog.get_item_name(item["data_id"])
					bar.value = clampf(float(item["progress"]) / maxf(0.01, float(item["duration"])), 0.0, 1.0)
				else:
					lbl.text = "READY: %s\n(Click to Pick Up)" % GameCatalog.get_item_name(item["data_id"])
					bar.value = 1.0
