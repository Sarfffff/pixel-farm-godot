extends RefCounted
## 消费已有原生地图蓝图，仅移除预览控制器；支持按需跨场景加载与轻量布局索引。

const Layout = preload("res://scripts/world/maps/region_layout.gd")


static func scene_path(id: StringName) -> String:
	return "res://scenes/maps/" + String(id) + "_preview.tscn"


static func instantiate_region(id: StringName, packed: PackedScene = null) -> Node2D:
	var scene_res: PackedScene = packed if packed != null else (load(scene_path(id)) as PackedScene)
	var region: Node2D = scene_res.instantiate() as Node2D
	region.set_script(null)
	for path: String in ["World/PreviewPlayer", "Camera"]:
		var preview: Node = region.get_node_or_null(path)
		if preview != null:
			preview.get_parent().remove_child(preview)
			preview.free()
	region.set_meta(&"region_id", id)
	return region


static func entries(region: Node2D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for child: Node in region.get_node("World").get_children():
		if not child.has_meta(&"resource_definition"): continue
		var definition: Resource = child.get_meta(&"resource_definition")
		var cell: Vector2i = child.get_meta(&"cell")
		var drop_cell: Vector2i = cell + Vector2i((definition.footprint.x - 1) / 2, definition.footprint.y - 1)
		result.append({"id": String(child.get_meta(&"stable_id")), "kind": String(definition.id), "cell": cell, "drop_cell": drop_cell})
	return result


## 不实例化 .tscn 即可从确定性蓝图生成资源账本与站点清单，用于启动时轻量初始化。
static func summary_from_profile(profile: Resource) -> Dictionary:
	var layout: Dictionary = Layout.create(profile)
	var result: Array[Dictionary] = []
	for item: Dictionary in layout.resources:
		var definition: Resource = item.definition
		var cell: Vector2i = item.cell
		var drop_cell: Vector2i = cell + Vector2i((definition.footprint.x - 1) / 2, definition.footprint.y - 1)
		result.append({"id": String(item.id), "kind": String(item.kind), "cell": cell, "drop_cell": drop_cell})
	return {"entries": result, "stations": layout.get("stations", [])}
