extends Control

## Title & Mode Selection Scene for RushHour Godot 4 Reboot.
## Supports Solo Offline, Local 2P Co-op Sandbox (ArrowTransport test),
## and Online WebSocket Room Co-op.

var audio: AudioManager
var _level_select: OptionButton
var _url_input: LineEdit
var _room_input: LineEdit


func _ready() -> void:
	audio = AudioManager.new()
	add_child(audio)
	_build_ui()
	audio.play_bgm("start_scene")


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color("#141824")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(640, 520)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "RUSHHOUR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	vb.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Godot 4 Clean Reboot — Offline, Local 2P & Online WebSocket Co-op"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.modulate = Color("#a8dadc")
	vb.add_child(subtitle)

	# Level Selector
	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 12)
	var lvl_lbl := Label.new()
	lvl_lbl.text = "Starting Level:"
	_level_select = OptionButton.new()
	_level_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for lvl in GameCatalog.LEVELS:
		_level_select.add_item(String(lvl["name"]))
	lvl_row.add_child(lvl_lbl)
	lvl_row.add_child(_level_select)
	vb.add_child(lvl_row)

	# Mode Buttons
	var btn_solo := Button.new()
	btn_solo.text = "Play Solo (Offline)"
	btn_solo.custom_minimum_size = Vector2(0, 54)
	btn_solo.pressed.connect(func(): _launch("solo"))
	vb.add_child(btn_solo)

	var btn_local_2p := Button.new()
	btn_local_2p.text = "Play 2P Co-op Sandbox (Local P1 / P2 Transfer Test)"
	btn_local_2p.custom_minimum_size = Vector2(0, 54)
	btn_local_2p.pressed.connect(func(): _launch("local_2p"))
	vb.add_child(btn_local_2p)

	# Online WebSocket Box
	var online_lbl := Label.new()
	online_lbl.text = "Online Co-op (WebSocket Relay)"
	online_lbl.add_theme_font_size_override("font_size", 20)
	vb.add_child(online_lbl)

	var net_row := HBoxContainer.new()
	net_row.add_theme_constant_override("separation", 10)
	_url_input = LineEdit.new()
	_url_input.text = "ws://localhost:8765"
	_url_input.placeholder_text = "Relay WebSocket URL"
	_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_input = LineEdit.new()
	_room_input.text = "RUSH"
	_room_input.placeholder_text = "Room Code"
	_room_input.custom_minimum_size = Vector2(140, 0)
	net_row.add_child(_url_input)
	net_row.add_child(_room_input)
	vb.add_child(net_row)

	var btn_online := Button.new()
	btn_online.text = "Join / Create Online Room"
	btn_online.custom_minimum_size = Vector2(0, 54)
	btn_online.pressed.connect(func(): _launch("online_ws"))
	vb.add_child(btn_online)


func _launch(mode: String) -> void:
	audio.play_sfx("pop")
	get_tree().set_meta("rushhour_session", {
		"mode": mode,
		"level": _level_select.selected + 1,
		"ws_url": _url_input.text,
		"room_code": _room_input.text,
	})
	get_tree().change_scene_to_file("res://src/scenes/game/kitchen_scene.tscn")
