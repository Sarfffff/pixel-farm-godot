class_name FarmNav
extends Node2D
## 农场网格寻路：把水面、道具碰撞与地图边界转成 AStarGrid2D 的不可走格。
##
## 为什么用格子 A* 而不是 NavigationRegion2D：
## 本项目所有坐标都以 16px 格子为基准，道具碰撞是固定的小矩形/圆；
## 直接按格标记既不需要烘焙导航网格，也能在无窗口自检里跑通。
##
## 用法：
##   var nav := get_tree().get_first_node_in_group(&"nav") as FarmNav
##   var path: Array[Vector2i] = nav.find_path_cells(from_world, to_world)

const CELL: int = 16
## 与 tools/build/build_farm_map.gd 的 MAP_W / MAP_H 保持一致
const MAP_W: int = 40
const MAP_H: int = 30
## 道具碰撞格的外扩：让 NPC 不贴着墙根走，避免视觉上卡进树冠/墙里
const CLEARANCE: float = 2.0
const BARRIER_PAD: float = 2.0

var _astar := AStar2D.new()
var _solid: PackedByteArray = PackedByteArray()
var _barriers: Array[Rect2] = []
var _rebuild_pending: bool = false


func _ready() -> void:
	add_to_group(&"nav")
	# 等所有道具 _ready 完再扫碰撞，否则 Body 还没建好。
	request_rebuild()
	get_tree().node_added.connect(_on_obstacle_node_changed)
	get_tree().node_removed.connect(_on_obstacle_node_changed)


func _on_obstacle_node_changed(node: Node) -> void:
	if node is StaticBody2D or node is CollisionShape2D:
		request_rebuild()


func request_rebuild() -> void:
	if _rebuild_pending:
		return
	_rebuild_pending = true
	build.call_deferred()


func build() -> void:
	_rebuild_pending = false
	_solid = PackedByteArray()
	_solid.resize(MAP_W * MAP_H)
	_solid.fill(0)
	_barriers.clear()

	_mark_border()
	_mark_water()
	_mark_props()
	_collect_barriers()
	_build_graph()


func find_path_cells(from_world: Vector2, to_world: Vector2) -> Array[Vector2i]:
	var from_cell := world_to_cell(from_world)
	var to_cell := world_to_cell(to_world)
	if not is_walkable(from_cell) or not is_walkable(to_cell):
		return []
	var raw: PackedInt64Array = _astar.get_id_path(_cell_id(from_cell), _cell_id(to_cell))
	var path: Array[Vector2i] = []
	for id: int in raw:
		path.append(Vector2i(id % MAP_W, id / MAP_W))
	return path


func find_path(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for cell: Vector2i in find_path_cells(from_world, to_world):
		points.append(cell_to_world(cell))
	return points


func world_to_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.y / CELL))


func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell) * CELL + Vector2(CELL, CELL) * 0.5


func is_walkable(cell: Vector2i) -> bool:
	if not _in_bounds(cell):
		return false
	return _solid[_cell_id(cell)] == 0


## 目标格不可走时，向外螺旋找最近的可走格（用于"走到某人身边"这种柔性目标）。
func nearest_walkable(cell: Vector2i, max_radius: int = 6) -> Vector2i:
	if is_walkable(cell):
		return cell
	for radius in range(1, max_radius + 1):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if absi(dx) != radius and absi(dy) != radius:
					continue
				var candidate := cell + Vector2i(dx, dy)
				if is_walkable(candidate):
					return candidate
	return Vector2i(-1, -1)


## 在指定格周围随机挑一个可走格，给 NPC 的闲逛日程用。
func random_walkable_near(center: Vector2i, radius: int, rng: RandomNumberGenerator) -> Vector2i:
	for _attempt in 24:
		var offset := Vector2i(
			rng.randi_range(-radius, radius),
			rng.randi_range(-radius, radius)
		)
		var candidate := center + offset
		if is_walkable(candidate):
			return candidate
	return nearest_walkable(center)


func blocked_count() -> int:
	var total := 0
	for flag: int in _solid:
		if flag != 0:
			total += 1
	return total


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < MAP_W and cell.y < MAP_H


func _cell_id(cell: Vector2i) -> int:
	return cell.y * MAP_W + cell.x


func _set_solid(cell: Vector2i) -> void:
	if _in_bounds(cell):
		_solid[_cell_id(cell)] = 1


func _mark_border() -> void:
	for x in MAP_W:
		_set_solid(Vector2i(x, 0))
		_set_solid(Vector2i(x, MAP_H - 1))
	for y in MAP_H:
		_set_solid(Vector2i(0, y))
		_set_solid(Vector2i(MAP_W - 1, y))


func _mark_water() -> void:
	var farm := get_parent()
	var water := farm.get_node_or_null("WaterCollision") as TileMapLayer
	if water == null:
		push_warning("[farm_nav] 缺少 WaterCollision，水面不会被当作障碍")
		return
	for cell: Vector2i in water.get_used_cells():
		_set_solid(cell)


## 扫 World 与崖壁下所有静态碰撞体（道具、建筑、树干、路灯、崖壁）占用的格子。
func _mark_props() -> void:
	var farm := get_parent()
	var world := farm.get_node_or_null("World")
	if world != null:
		for child: Node in world.find_children("*", "StaticBody2D", true, false):
			_mark_body(child as StaticBody2D)
	var cliff := farm.get_node_or_null("CliffCollision") as StaticBody2D
	if cliff != null:
		_mark_body(cliff)


func _mark_body(body: StaticBody2D) -> void:
	if body == null or body.is_queued_for_deletion() or body.collision_layer == 0:
		return
	for shape_node: Node in body.get_children():
		var shape := shape_node as CollisionShape2D
		if shape == null or shape.disabled or shape.shape == null:
			continue
		_mark_rect(shape_rect(shape))


## 桥栏等薄墙落在两格交界处，按线段阻断而非占满整格，避免封死桥面又杜绝 NPC 翻越护栏。
func _collect_barriers() -> void:
	var farm := get_parent()
	var rails := farm.get_node_or_null("BridgeRails") as StaticBody2D
	if rails == null or rails.is_queued_for_deletion() or rails.collision_layer == 0:
		return
	for shape_node: Node in rails.get_children():
		var shape := shape_node as CollisionShape2D
		if shape == null or shape.disabled or shape.shape == null:
			continue
		_barriers.append(shape_rect(shape).grow(BARRIER_PAD))


func _build_graph() -> void:
	_astar = AStar2D.new()
	for y: int in MAP_H:
		for x: int in MAP_W:
			var cell := Vector2i(x, y)
			if is_walkable(cell):
				_astar.add_point(_cell_id(cell), cell_to_world(cell))
	for y: int in MAP_H:
		for x: int in MAP_W:
			var a := Vector2i(x, y)
			if not is_walkable(a):
				continue
			var id_a: int = _cell_id(a)
			var right := Vector2i(x + 1, y)
			if is_walkable(right) and not _edge_blocked(a, right):
				_astar.connect_points(id_a, _cell_id(right), true)
			var down := Vector2i(x, y + 1)
			if is_walkable(down) and not _edge_blocked(a, down):
				_astar.connect_points(id_a, _cell_id(down), true)
			var down_right := Vector2i(x + 1, y + 1)
			if is_walkable(down_right) and is_walkable(right) and is_walkable(down):
				if not _edge_blocked(a, right) and not _edge_blocked(a, down) and not _edge_blocked(right, down_right) and not _edge_blocked(down, down_right) and not _edge_blocked(a, down_right):
					_astar.connect_points(id_a, _cell_id(down_right), true)
			var down_left := Vector2i(x - 1, y + 1)
			var left := Vector2i(x - 1, y)
			if is_walkable(down_left) and is_walkable(left) and is_walkable(down):
				if not _edge_blocked(a, left) and not _edge_blocked(a, down) and not _edge_blocked(left, down_left) and not _edge_blocked(down, down_left) and not _edge_blocked(a, down_left):
					_astar.connect_points(id_a, _cell_id(down_left), true)


func _edge_blocked(a: Vector2i, b: Vector2i) -> bool:
	if _barriers.is_empty():
		return false
	var p1: Vector2 = cell_to_world(a)
	var p2: Vector2 = cell_to_world(b)
	for rect: Rect2 in _barriers:
		if _segment_hits_rect(p1, p2, rect):
			return true
	return false


static func _segment_hits_rect(p1: Vector2, p2: Vector2, rect: Rect2) -> bool:
	if rect.has_point(p1) or rect.has_point(p2):
		return true
	var d: Vector2 = p2 - p1
	var t_min: float = 0.0
	var t_max: float = 1.0
	for axis: int in 2:
		var origin: float = p1.x if axis == 0 else p1.y
		var delta: float = d.x if axis == 0 else d.y
		var lo: float = rect.position.x if axis == 0 else rect.position.y
		var hi: float = rect.end.x if axis == 0 else rect.end.y
		if is_zero_approx(delta):
			if origin < lo or origin > hi:
				return false
		else:
			var t1: float = (lo - origin) / delta
			var t2: float = (hi - origin) / delta
			if t1 > t2:
				var tmp: float = t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return false
	return true


func _mark_rect(rect: Rect2) -> void:
	var padded := rect.grow(CLEARANCE)
	var min_cell := world_to_cell(padded.position)
	var max_cell := world_to_cell(padded.end)
	for y in range(min_cell.y, max_cell.y + 1):
		for x in range(min_cell.x, max_cell.x + 1):
			var cell := Vector2i(x, y)
			if not _in_bounds(cell):
				continue
			if padded.has_point(cell_to_world(cell)):
				_set_solid(cell)


## 把碰撞形状换成世界坐标矩形；只处理矩形与圆，其他形状按包围盒兜底。
static func shape_rect(shape: CollisionShape2D) -> Rect2:
	var resource := shape.shape
	if resource is RectangleShape2D:
		var size: Vector2 = (resource as RectangleShape2D).size
		return Rect2(shape.global_position - size * 0.5, size)
	if resource is CircleShape2D:
		var radius: float = (resource as CircleShape2D).radius
		return Rect2(shape.global_position - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	return Rect2(shape.global_position - Vector2(8, 8), Vector2(16, 16))
