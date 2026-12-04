extends RefCounted
## 农田空间探测与目标解析：封装格坐标、邻居优先级、地表/贴图/碰撞阻挡、树桩查找与浇水范围。
## 只读查询，不修改耕地、作物或库存状态；离树时调用 release() 释放节点引用。

const TILE_SIZE: int = 16
## 道具贴图判定内缩量，避免贴图边缘刚好压在格线上时把相邻格也算成遮挡。
const PROP_INSET: float = 2.0
## 格内判定框：比整格收 1px，避免相邻格的分界处来回摆动。
const CELL_INSET: float = 1.0
const VisibleSpriteBounds := preload("res://scripts/presentation/visible_sprite_bounds.gd")

var _soil: TileMapLayer
var _world: Node2D
var _blocking_layers: Array[TileMapLayer] = []
var _query_shape: RectangleShape2D


func configure(soil: TileMapLayer, world: Node2D, blocking_layers: Array[TileMapLayer]) -> void:
	_soil = soil
	_world = world
	_blocking_layers = blocking_layers
	_query_shape = RectangleShape2D.new()
	_query_shape.size = Vector2(14, 14)


func release() -> void:
	_soil = null
	_world = null
	_blocking_layers.clear()
	_query_shape = null


## 脚底所在格（向上 1px，避免站在格线时朝上和朝下出现相差一格的错觉）。
func base_cell(player: CharacterBody2D) -> Vector2i:
	return _soil.local_to_map(_soil.to_local(player.global_position - Vector2(0, 1)))


func target_cell(player: CharacterBody2D) -> Vector2i:
	return base_cell(player) + player.facing_vector()


## 面前 → 斜前 → 左右 → 斜后 → 身后：越顺手的越先选。
func neighbor_order(player: CharacterBody2D) -> Array[Vector2i]:
	var facing: Vector2i = player.facing_vector()
	var side_a := Vector2i(facing.y, -facing.x)
	var side_b := Vector2i(-facing.y, facing.x)
	return [
		facing,
		facing + side_a,
		facing + side_b,
		side_a,
		side_b,
		facing - side_a,
		facing - side_b,
		-facing,
	]


## 工具真正作用的格子：面前一格可用就用它，否则在身边一圈里挑最顺手的一格。
## 只对锄地、水壶与交互生效——播种必须站在目标格前，避免把种子撒错格。
func resolve_target(tool: StringName, player: CharacterBody2D, can_use_for: Callable) -> Vector2i:
	var front: Vector2i = target_cell(player)
	if not _is_area_tool(tool) or bool(can_use_for.call(tool, front)):
		return front
	var base: Vector2i = base_cell(player)
	for offset: Vector2i in neighbor_order(player):
		var candidate: Vector2i = base + offset
		if bool(can_use_for.call(tool, candidate)):
			return candidate
	return front


func _is_area_tool(tool: StringName) -> bool:
	return tool == &"hoe" or tool == &"watering_can" or tool == &"interact"


## 不可开垦的三类原因，顺序即提示优先级：
## ground=该格已铺路面/桥面/水面，prop=道具贴图盖住了这一格，body=物理障碍。
func block_reason(cell: Vector2i, player: CharacterBody2D) -> StringName:
	if _soil == null or not _soil.is_inside_tree():
		return &""
	for patch: Node2D in _soil.get_tree().get_nodes_in_group(&"forage_patch"):
		if _soil.local_to_map(_soil.to_local(patch.global_position)) == cell:
			return &"prop"
	if has_ground_overlay(cell):
		return &"ground"
	if has_prop_overlay(cell):
		return &"prop"
	if has_body(cell, player):
		return &"body"
	return &""


## 路面、桥面、坡地与水面都是既有场地，不允许在上面翻地。
func has_ground_overlay(cell: Vector2i) -> bool:
	for layer: TileMapLayer in _blocking_layers:
		if layer != null and layer.get_cell_source_id(cell) != -1:
			return true
	return false


## 树冠、屋檐等画在上方的像素压住该格时也不允许开垦，避免树下穿模翻地。
func has_prop_overlay(cell: Vector2i) -> bool:
	if _world == null or _soil == null:
		return false
	var cell_rect := Rect2(
		_soil.to_global(_soil.map_to_local(cell)) - Vector2(8.0 - CELL_INSET, 8.0 - CELL_INSET),
		Vector2(TILE_SIZE - CELL_INSET * 2.0, TILE_SIZE - CELL_INSET * 2.0)
	)
	for child: Node in _world.get_children():
		var sprite := child as Sprite2D
		# 作物生长在耕地上方，不属于阻挡开垦的道具。
		if sprite == null or sprite is Crop or sprite.get_meta(&"felled", false):
			continue
		# 会走动的角色（NPC），站过来一会儿就会走开，不该把这块地永久锁死。
		if sprite.is_in_group(&"world_actor") or sprite.has_method(&"player_in_range"):
			continue
		if _sprite_rect(sprite).intersects(cell_rect):
			return true
	return false


## 道具贴图的全局矩形（考虑 offset、region 与变换），四周内缩避免贴边误判。
func _sprite_rect(sprite: Sprite2D) -> Rect2:
	var rect: Rect2 = VisibleSpriteBounds.local_rect(sprite)
	if rect.size.x > PROP_INSET * 2.0 and rect.size.y > PROP_INSET * 2.0:
		rect = rect.grow(-PROP_INSET)
	var top_left: Vector2 = sprite.to_global(rect.position)
	var bottom_right: Vector2 = sprite.to_global(rect.end)
	return Rect2(top_left, bottom_right - top_left).abs()


## 建筑、石头、树干与树桩靠真实碰撞体拦截。
func has_body(cell: Vector2i, player: CharacterBody2D) -> bool:
	if _soil == null or not _soil.is_inside_tree():
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _query_shape
	query.transform = Transform2D(0.0, _soil.to_global(_soil.map_to_local(cell)))
	query.collision_mask = 1
	query.collide_with_areas = false
	if player != null:
		query.exclude = [player.get_rid()]
	return not _soil.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## 目标格上的树干（还没倒下的树）。
func tree_at(cell: Vector2i) -> Sprite2D:
	return _choppable_at(cell, false)


## 目标格上的树桩（已倒下、还没连根清掉）。
func stump_at(cell: Vector2i) -> Sprite2D:
	return _choppable_at(cell, true)


## 斧头目标：优先砍树干，没有树干时退到清树桩。
func axe_target(cell: Vector2i) -> Sprite2D:
	var trunk: Sprite2D = _choppable_at(cell, false)
	return trunk if trunk != null else _choppable_at(cell, true)


func _choppable_at(cell: Vector2i, want_stump: bool) -> Sprite2D:
	if _soil == null or not _soil.is_inside_tree():
		return null
	# 树根落在格线时，接受接触该目标格的树干，避免一侧永远无法命中。
	var center: Vector2 = _soil.to_global(_soil.map_to_local(cell))
	var nearest: Sprite2D
	var nearest_distance: float = INF
	for candidate: Node in _soil.get_tree().get_nodes_in_group(&"choppable"):
		var tree := candidate as Sprite2D
		if tree == null or tree.is_felled != want_stump or tree.get_meta(&"cleared", false):
			continue
		var trunk: Vector2 = tree.global_position - Vector2(0, 3)
		var difference: Vector2 = (trunk - center).abs()
		var distance: float = trunk.distance_squared_to(center)
		if difference.x <= 12 and difference.y <= 12 and distance < nearest_distance:
			nearest = tree
			nearest_distance = distance
	return nearest


## 铜水壶围绕目标格，沿朝向的垂直方向覆盖三格，只消耗一次体力。
func watering_cells(cell: Vector2i, player: CharacterBody2D, upgrades: Node) -> Array[Vector2i]:
	var result: Array[Vector2i] = [cell]
	if upgrades != null and upgrades.watering_level > 0 and player != null:
		var facing: Vector2i = player.facing_vector()
		var side := Vector2i(facing.y, -facing.x)
		for distance in range(1, int(upgrades.WATERING.width) / 2 + 1):
			result.append(cell + side * distance)
			result.append(cell - side * distance)
	return result
