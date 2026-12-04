extends RefCounted
## 剧情与章节场景适配：向事件/过场/任务日志提供只读世界事实、角色查找、朝向与委托人线索。
## 不维护第二份任务或好感状态；组合根离树时调用 release() 清空引用。

const QUEST_STATUS_NAMES: Array[StringName] = [&"locked", &"available", &"active", &"completed"]

var _systems: Node
var _regions: Node
var _quests: RefCounted


func configure(systems: Node, regions: Node, quests: RefCounted) -> void:
	_systems = systems
	_regions = regions
	_quests = quests


func release() -> void:
	_systems = null
	_regions = null
	_quests = null


func chapter_stage() -> int:
	if _quests == null:
		return 0
	if _quests.status_of(&"ch1_06_lamps") == 3:
		return 3
	if _quests.status_of(&"ch1_05_flowerbed") == 3:
		return 2
	return 1 if _quests.status_of(&"ch1_01_gate") == 3 else 0


func story_fact(kind: StringName, key: StringName) -> Variant:
	if not is_instance_valid(_systems):
		return null
	match kind:
		&"day":
			return _systems.get_node("Time").day
		&"minute":
			return _systems.get_node("Time").minutes % 1440
		&"location":
			return &"interior" if _systems.get_node("HouseManager").is_inside() else _regions.active_region
		&"weather":
			return _systems.get_node("Weather").current
		&"relationship":
			return _systems.get_node("Friendship").points_of(key)
		&"quest":
			if _quests == null:
				return null
			return QUEST_STATUS_NAMES[_quests.status_of(key)]
	return null


func story_actor(id: StringName) -> Node2D:
	if id == &"player":
		return _regions.player if is_instance_valid(_regions) else null
	if not is_instance_valid(_systems) or not _systems.is_inside_tree():
		return null
	for actor: Node in _systems.get_tree().get_nodes_in_group(&"interactable"):
		if actor.has_method(&"configure_quest_dialogue") and actor.get(&"npc_id") == id:
			return actor as Node2D
	return null


func face_story_actor(id: StringName, direction: StringName) -> void:
	var actor: Node2D = story_actor(id)
	if is_instance_valid(actor) and actor.has_method(&"face_direction"):
		actor.face_direction(direction)


func quest_giver_location(giver: StringName) -> String:
	match giver:
		&"shopkeeper":
			return "农场北侧杂货铺柜台（交易09:00–17:00）"
		&"carpenter":
			return "农场西侧，农舍南方附近"
		&"fisherman":
			return "农场东南池塘附近"
		&"gardener":
			return "农场中央田地附近"
	return "农场内寻找委托人"
