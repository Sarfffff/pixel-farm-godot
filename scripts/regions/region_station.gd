extends Node2D
## 区域特色交互点：挂载在集市货摊、出货箱、钓点、营火、熔炉、蜂箱、古林神龛等设施上。

signal activated(station_id: String, kind: StringName, region_id: StringName, extra: Dictionary)

var station_id: String = ""
var kind: StringName = &""
var region_id: StringName = &""
var title: String = ""
var extra: Dictionary = {}
var hint_provider: Callable
var interact_radius: float = 28.0


func _ready() -> void:
	add_to_group(&"interactable")
	var label := Label.new()
	label.text = title
	label.position = Vector2(-28, -32)
	label.size.x = 56
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 6)
	label.add_theme_color_override("font_color", Color("ffe7a8"))
	label.add_theme_color_override("font_outline_color", Color("423428"))
	label.add_theme_constant_override("outline_size", 2)
	add_child(label)


func player_in_range(player: Node2D) -> bool:
	return is_visible_in_tree() and player.global_position.distance_to(global_position) <= interact_radius


func hint() -> String:
	if hint_provider.is_valid():
		return String(hint_provider.call(station_id, kind, title))
	return "[F] " + title


func interact(_cell: Vector2i) -> void:
	activated.emit(station_id, kind, region_id, extra)
