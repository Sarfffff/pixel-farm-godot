extends RefCounted
## 主农场设备摆放引擎适配：封装地图坐标、地表/门口/静态碰撞查询、目录发现与交互分派。
## 不保存设备状态或背包事实；组合根离树时调用 release() 清空节点引用。

const DEVICE_DIR: String = "res://data/devices"
const DOOR_NAMES: Array[String] = ["CottageDoor", "ShopDoor"]

var _farm: Node2D
var _regions: Node
var _placement: RefCounted


func configure(farm: Node2D, regions: Node, placement: RefCounted) -> void:
	_farm = farm
	_regions = regions
	_placement = placement


func release() -> void:
	_farm = null
	_regions = null
	_placement = null


static func load_catalog(directory: String = DEVICE_DIR) -> Array:
	var catalog: Array = []
	for file: String in ResourceLoader.list_directory(directory):
		if not file.ends_with(".tres"):
			continue
		var definition: Resource = load(directory.path_join(file))
		if definition != null:
			catalog.append(definition)
	return catalog


## 主农场地表/道路/耕地/门口/人物/静态物件；restoring 时不看临时人物。
func query(space_id: StringName, cells: Array[Vector2i], ignore_id: String, restoring: bool) -> Dictionary:
	if space_id != &"home":
		return {"ok": false, "reason": "目前只能在主农场摆放"}
	if not is_instance_valid(_farm):
		return {"ok": false, "reason": "主农场未就绪"}
	var ground: TileMapLayer = _farm.get_node("Ground") as TileMapLayer
	var water: TileMapLayer = _farm.get_node("Water") as TileMapLayer
	var bridges: TileMapLayer = _farm.get_node("Bridges") as TileMapLayer
	var paths: TileMapLayer = _farm.get_node("Paths") as TileMapLayer
	var field: Node = _farm.get_node("Tiller")
	var player_cell: Vector2i = Vector2i(-9999, -9999)
	if is_instance_valid(_regions) and is_instance_valid(_regions.player):
		player_cell = map_cell(_regions.player.global_position)
	for cell: Vector2i in cells:
		if ground.get_cell_source_id(cell) == -1:
			return {"ok": false, "reason": "这里没有可利用的地面"}
		if water.get_cell_source_id(cell) != -1:
			return {"ok": false, "reason": "不能放在水面上"}
		if bridges.get_cell_source_id(cell) != -1:
			return {"ok": false, "reason": "桥面要保持通行"}
		if paths.get_cell_source_id(cell) != -1:
			return {"ok": false, "reason": "道路要保持通行"}
		if field.has_tilled_soil(cell) or field.has_watered_crop(cell):
			return {"ok": false, "reason": "这里是耕地"}
		if not restoring and cell == player_cell:
			return {"ok": false, "reason": "你正站在这里"}
		if near_door(cell):
			return {"ok": false, "reason": "门口和出入口要留空"}
		if static_at(cell, ignore_id):
			return {"ok": false, "reason": "这里被建筑或物件占用"}
	return {"ok": true, "reason": ""}


func placement_allowed(item_id: StringName) -> bool:
	return _placement != null and _placement.type_for_item(item_id) != &""


func static_at(cell: Vector2i, ignore_id: String) -> bool:
	if not is_instance_valid(_farm):
		return false
	var point: Vector2 = cell_to_world(cell)
	var params := PhysicsPointQueryParameters2D.new()
	params.position = point
	params.collision_mask = 1
	params.collide_with_bodies = true
	params.collide_with_areas = false
	for hit: Dictionary in _farm.get_world_2d().direct_space_state.intersect_point(params, 8):
		var collider := hit.get("collider") as Node
		if collider == null:
			continue
		# 移动时忽略目标设备自身的旧碰撞。
		var parent: Node = collider.get_parent()
		if not ignore_id.is_empty() and (String(collider.name) == ignore_id or (parent != null and String(parent.name) == ignore_id)):
			continue
		return true
	return false


func near_door(cell: Vector2i) -> bool:
	if not is_instance_valid(_farm):
		return false
	for door_name: String in DOOR_NAMES:
		var door: Node2D = _farm.get_node_or_null("World/" + door_name) as Node2D
		if door == null:
			continue
		var door_cell: Vector2i = map_cell(door.global_position)
		if absi(cell.x - door_cell.x) <= 1 and absi(cell.y - door_cell.y) <= 2:
			return true
	return false


func cell_to_world(cell: Vector2i) -> Vector2:
	return _farm.to_global((_farm.get_node("Ground") as TileMapLayer).map_to_local(cell))


func map_cell(point: Vector2) -> Vector2i:
	return (_farm.get_node("Ground") as TileMapLayer).local_to_map(_farm.to_local(point))


func route_interaction(id: String, storage_presenter: Node, placement_presenter: Node) -> void:
	if _placement == null:
		return
	var record: Dictionary = _placement.instance(id)
	if record.is_empty():
		return
	var definition: Resource = _placement.definition(StringName(record.type_id))
	if definition != null and int(definition.storage_capacity) > 0:
		storage_presenter.open_storage(id)
	else:
		placement_presenter.open_move(id)


## G：快捷位上拿着可放置设备时才进入摆放，沿用现有键位分工，不占用 Q/E。
func begin_placement_from_hotbar(bag: Inventory, placement_presenter: Node, toast: Node) -> void:
	if _placement == null or not is_instance_valid(placement_presenter) or bag == null:
		return
	if bag.hotbar.size() != Inventory.HOTBAR_SIZE:
		return
	var item: StringName = bag.hotbar[bag.active_slot]
	var type_id: StringName = _placement.type_for_item(item)
	if type_id == &"":
		if is_instance_valid(toast):
			toast.show_message("把储物箱或木围栏放到快捷位，再按 G 摆放")
		return
	placement_presenter.open_place(type_id, map_cell(_regions.player.global_position) + _regions.player.facing_vector())
