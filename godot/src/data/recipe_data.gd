class_name RecipeData
extends Resource

## Replaces Unity Menus (1Item, 2Item, More 2Item).

@export var id: StringName = &""
@export var display_name: String = ""
@export var required_item_ids: Array[StringName] = []
@export var reward_score: int = 100
@export var time_limit: float = 45.0
@export var icon: Texture2D


func matches(plate_item_ids: Array[StringName]) -> bool:
	if plate_item_ids.size() != required_item_ids.size():
		return false
	var expected := required_item_ids.duplicate()
	var actual := plate_item_ids.duplicate()
	expected.sort()
	actual.sort()
	return expected == actual
