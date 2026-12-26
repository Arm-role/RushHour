class_name ItemData
extends Resource

## Replaces Unity ScriptableObjects under Assets/Data/Scriptable/FoodData & ToolData.

enum Category {
	FOOD_RAW,
	FOOD_COOKED,
	TOOL,
	WARE,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var category: Category = Category.FOOD_RAW
@export var icon: Texture2D
@export var required_tool_id: StringName = &"" # e.g. &"cut_board", &"pan"
@export var process_duration: float = 2.0
@export var result_item_id: StringName = &""
