class_name DragManager2D
extends Node

## Mirrors Unity FixCodeLayer DragManager.cs 6-state machine:
## IDLE -> GRABBED -> MOVE -> HOLD / RELEASE -> DROPPED
## Supports 4-tier priority picking (Layer -> Tag -> z_index),
## MoveTowards physics drag, 0.5s HoldOrder detection, and drop target resolution.

enum DragState { IDLE, GRABBED, MOVE, HOLD, RELEASE, DROPPED }

signal hold_triggered(entity: Dictionary)
signal drop_resolved(source: Dictionary, target: Dictionary)
signal station_clicked(pos: Vector2)
signal drag_state_changed(state_name: String)

const LAYER_PRIORITY := {
	&"Dragable": 100,
	&"Interactable": 50,
}

const TAG_PRIORITY := {
	&"Food": 100,
	&"Ware": 95,
	&"Order": 92,
	&"Tool": 90,
	&"Counter": 80,
	&"Trash": 60,
	&"ArrowLeft": 50,
	&"ArrowRight": 40,
}

@export var drag_speed: float = 2200.0
@export var hold_threshold: float = 0.5
@export var hold_move_tolerance: float = 24.0

var current_state: DragState = DragState.IDLE
var dragged_entity: Dictionary = {}
var hover_target: Dictionary = {}
var start_pos: Vector2 = Vector2.ZERO
var current_pos: Vector2 = Vector2.ZERO
var hold_timer: float = 0.0
var has_moved_too_much: bool = false
var is_pointer_down: bool = false
var _just_down: bool = false
var _just_up: bool = false
var _sort_counter: int = 10


func handle_input_event(event: InputEvent, world_pos: Vector2) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		current_pos = world_pos
		if event.pressed:
			is_pointer_down = true
			_just_down = true
		else:
			is_pointer_down = false
			_just_up = true
	elif event is InputEventMouseMotion:
		current_pos = world_pos


func step(delta: float, all_entities: Array[Dictionary]) -> void:
	var dist := current_pos.distance_to(start_pos)
	match current_state:
		DragState.IDLE:
			hover_target = {}
			if _just_down:
				var hits := _get_colliders_at_point(current_pos, all_entities)
				if hits.is_empty() or hits[0].get("layer", &"") != &"Dragable":
					station_clicked.emit(current_pos)
				else:
					dragged_entity = hits[0]
					start_pos = current_pos
					hold_timer = 0.0
					has_moved_too_much = false
					_sort_counter += 1
					dragged_entity["sort_order"] = _sort_counter + 1000
					_set_state(DragState.GRABBED)
		DragState.GRABBED:
			if _just_up or not is_pointer_down:
				_set_state(DragState.RELEASE)
			else:
				_set_state(DragState.MOVE)
		DragState.MOVE:
			if _just_up or not is_pointer_down:
				_set_state(DragState.RELEASE)
			else:
				var prev: Vector2 = dragged_entity.get("pos", current_pos)
				var next_pos := prev.move_toward(current_pos, drag_speed * delta)
				dragged_entity["pos"] = next_pos
				dragged_entity["vel"] = (next_pos - prev) / maxf(0.008, delta) * 0.35
				hover_target = _find_best_drop_target(dragged_entity, current_pos, all_entities)

				if not has_moved_too_much and dist > hold_move_tolerance:
					has_moved_too_much = true
				if not has_moved_too_much:
					hold_timer += delta
					if hold_timer >= hold_threshold:
						_set_state(DragState.HOLD)
						hold_triggered.emit(dragged_entity)
		DragState.HOLD:
			if _just_up or not is_pointer_down:
				_set_state(DragState.RELEASE)
			elif dist > hold_move_tolerance:
				has_moved_too_much = true
				_set_state(DragState.MOVE)
		DragState.RELEASE:
			if not dragged_entity.is_empty():
				_sort_counter += 1
				dragged_entity["sort_order"] = _sort_counter
				var vel: Vector2 = dragged_entity.get("vel", Vector2.ZERO)
				if vel.length() > 480.0:
					dragged_entity["vel"] = vel.normalized() * 480.0
				var target := _find_best_drop_target(dragged_entity, current_pos, all_entities)
				if not target.is_empty():
					_set_state(DragState.DROPPED)
					drop_resolved.emit(dragged_entity, target)
			dragged_entity = {}
			hover_target = {}
			_set_state(DragState.IDLE)

	_just_down = false
	_just_up = false


func _set_state(new_state: DragState) -> void:
	current_state = new_state
	drag_state_changed.emit(DragState.keys()[new_state])


func _hit_test(ent: Dictionary, pos: Vector2) -> bool:
	var epos: Vector2 = ent.get("pos", Vector2.ZERO)
	if ent.has("radius"):
		return pos.distance_to(epos) <= float(ent["radius"]) + 6.0
	var size: Vector2 = ent.get("size", Vector2(100, 100))
	return absf(pos.x - epos.x) <= size.x * 0.5 and absf(pos.y - epos.y) <= size.y * 0.5


func _get_colliders_at_point(pos: Vector2, all_entities: Array[Dictionary]) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	for ent in all_entities:
		if _hit_test(ent, pos):
			hits.append(ent)
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var lp_a: int = LAYER_PRIORITY.get(a.get("layer", &""), 0)
		var lp_b: int = LAYER_PRIORITY.get(b.get("layer", &""), 0)
		if lp_a != lp_b:
			return lp_a > lp_b
		var tp_a: int = TAG_PRIORITY.get(a.get("tag", &""), 0)
		var tp_b: int = TAG_PRIORITY.get(b.get("tag", &""), 0)
		if tp_a != tp_b:
			return tp_a > tp_b
		return int(a.get("sort_order", 0)) > int(b.get("sort_order", 0))
	)
	return hits


func _find_best_drop_target(source: Dictionary, pos: Vector2, all_entities: Array[Dictionary]) -> Dictionary:
	for hit in _get_colliders_at_point(pos, all_entities):
		if hit != source:
			return hit
	return {}
