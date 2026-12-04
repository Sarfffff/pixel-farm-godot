class_name VillageNpc
extends Sprite2D
## 会走路的村民：按日程在格坐标之间寻路，走到玩家身边按 F 多句对话。
##
## 贴图是 3 列 × 4 行：列为站姿/左脚/右脚，行为下/上/左/右。
## 移动不走物理：沿 A* 路径逐点靠拢，避免静态碰撞体被"拖着走"造成推挤。
## NPC 不挡玩家（没有碰撞体），这是刻意的：小体量农场里被 NPC 堵路比穿过去更烦。
##
## 依赖 Farm/Nav（scripts/world/navigation/nav_grid.gd）提供的网格寻路。

const INTERACT_RADIUS: float = 26.0
## 帧序：0 下 / 1 上 / 2 左 / 3 右
const FRAME_DOWN: int = 0
const FRAME_UP: int = 1
const FRAME_LEFT: int = 2
const FRAME_RIGHT: int = 3
## 距离路点小于这个值就认为到了
const ARRIVE_EPSILON: float = 2.0
## 按实际位移推进步态，慢走不会原地快速踏步；每四拍完成一次左右脚循环。
const WALK_STEP_DISTANCE: float = 5.5
const WALK_COLUMNS: Array[int] = [1, 0, 2, 0]
const NpcAnimator := preload("res://scripts/presentation/npc_behavior_animator.gd")

@export var display_name: String = "村民"
## 好感度用的唯一 id（留空则不参与好感系统）
@export var npc_id: StringName = &""
## 这位村民喜欢的物品：送礼时额外加成
@export var liked_items: Array[StringName] = []
@export var dialogue: DialogueData
## 巡逻路线（格坐标），按顺序循环；留空则在 home_cell 附近随机踱步
@export var routine: Array[Vector2i] = []
@export var home_cell: Vector2i = Vector2i(20, 14)
@export var wander_radius: int = 3
@export var move_speed: float = 24.0
@export var wait_seconds: float = 3.0
## true = 站着不动只说话（店主这类固定摊位）
@export var stationary: bool = false

var _nav: FarmNav
var _path: PackedVector2Array = PackedVector2Array()
var _path_index: int = 0
var _wait_left: float = 0.0
var _route_index: int = -1
var _rng := RandomNumberGenerator.new()
var _facing: int = FRAME_DOWN
var _walk_distance: float = 0.0
var _walking: bool = false
var _last_velocity: Vector2 = Vector2.ZERO
var _animator := NpcAnimator.new()
var quest_options: Callable
var quest_response: Callable


func _ready() -> void:
	add_to_group(&"interactable")
	# 会走动的角色：耕地的"贴图遮挡"判定要放过它们，否则 NPC 站过来就把地锁死了。
	add_to_group(&"world_actor")
	frame = FRAME_DOWN
	_rng.seed = hash(display_name) if not display_name.is_empty() else 1
	var profile_id: StringName = npc_id if npc_id != &"" else StringName(scene_file_path.get_file().get_basename())
	_animator.bind(self, profile_id)
	# 导航节点在 Farm 上，用 call_deferred 避免 _ready 顺序问题。
	_bind_nav.call_deferred()


func _process(delta: float) -> void:
	if stationary:
		return
	_animator.tick_walker(delta, _last_velocity, _walking, _is_interrupted(), _set_idle_facing)


func _set_idle_facing(dir_row: int) -> void:
	if _walking or _is_interrupted():
		return
	_facing = clampi(dir_row, FRAME_DOWN, FRAME_RIGHT)
	frame_coords = Vector2i(0, _facing)


func _bind_nav() -> void:
	_nav = get_tree().get_first_node_in_group(&"nav") as FarmNav
	if _nav == null and not stationary:
		push_warning("[npc] %s 找不到 FarmNav，将原地待命" % display_name)


func _physics_process(delta: float) -> void:
	if stationary or _nav == null:
		_stop_walking()
		return
	if _is_interrupted():
		_stop_walking()
		return
	if _wait_left > 0.0:
		_wait_left -= delta
		_stop_walking()
		return
	if _path.is_empty():
		_plan_next_target()
		_stop_walking()
		return
	_follow_path(delta)


## 对话/面板打开或暂停时 NPC 站住，避免玩家在读字时被推来推去。
func _is_interrupted() -> bool:
	if get_tree().paused:
		return true
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null and "input_locked" in player and bool(player.input_locked):
		return true
	return false


func _plan_next_target() -> void:
	if routine.is_empty():
		var wander := _nav.random_walkable_near(home_cell, wander_radius, _rng)
		if wander.x < 0:
			_wait_left = wait_seconds
			return
		_repath_to(wander)
		return
	_route_index = (_route_index + 1) % routine.size()
	_repath_to(routine[_route_index])


func _repath_to(cell: Vector2i) -> void:
	var target_cell: Vector2i = _nav.nearest_walkable(cell)
	if target_cell.x < 0:
		_wait_left = wait_seconds
		return
	var cells := _nav.find_path_cells(global_position, _nav.cell_to_world(target_cell))
	if cells.is_empty():
		# 走不过去（被道具围住）：罚站一会儿再重试，不会每帧反复寻路。
		_wait_left = wait_seconds
		return
	_path.clear()
	# 跳过起点格，避免原地抖动。
	for index in range(1, cells.size()):
		_path.append(_nav.cell_to_world(cells[index]))
	_path_index = 0


func _follow_path(delta: float) -> void:
	# 同一帧跳过已抵达路点，转弯时不插入一帧站姿。
	while _path_index < _path.size() and global_position.distance_to(_path[_path_index]) <= ARRIVE_EPSILON:
		_path_index += 1
	if _path_index >= _path.size():
		_path.clear()
		_wait_left = wait_seconds
		_stop_walking()
		return
	var to_target: Vector2 = _path[_path_index] - global_position
	var distance: float = minf(maxf(move_speed, 0.0) * delta, to_target.length())
	if distance <= 0.0:
		_stop_walking()
		return
	_update_facing(to_target)
	var step_dir: Vector2 = to_target.normalized()
	_last_velocity = step_dir * maxf(move_speed, 0.0)
	global_position += step_dir * distance
	_walking = true
	_walk_distance = fposmod(_walk_distance + distance, WALK_STEP_DISTANCE * WALK_COLUMNS.size())
	frame_coords = Vector2i(WALK_COLUMNS[int(_walk_distance / WALK_STEP_DISTANCE)], _facing)


func _update_facing(direction: Vector2) -> void:
	var ax: float = absf(direction.x)
	var ay: float = absf(direction.y)
	# 对角移动时增加 1.5px 迟滞，防止贴近路点时左右/上下朝向单帧闪烁。
	if _walking and absf(ax - ay) < 1.5:
		if _facing in [FRAME_LEFT, FRAME_RIGHT] and ax > 0.01:
			_facing = FRAME_RIGHT if direction.x > 0.0 else FRAME_LEFT
			return
		if _facing in [FRAME_UP, FRAME_DOWN] and ay > 0.01:
			_facing = FRAME_DOWN if direction.y > 0.0 else FRAME_UP
			return
	if ax >= ay:
		_facing = FRAME_RIGHT if direction.x > 0.0 else FRAME_LEFT
	else:
		_facing = FRAME_DOWN if direction.y > 0.0 else FRAME_UP


func _stop_walking() -> void:
	_walking = false
	_last_velocity = Vector2.ZERO
	_walk_distance = 0.0
	frame_coords = Vector2i(0, _facing)


## 当前是否在沿路径移动（自检与调试用）。
func is_walking() -> bool:
	return _walking


func face_direction(direction: StringName) -> void:
	match direction:
		&"down": _facing = FRAME_DOWN
		&"up": _facing = FRAME_UP
		&"left": _facing = FRAME_LEFT
		&"right": _facing = FRAME_RIGHT
		_: return
	_stop_walking()


func player_in_range(player: Node2D) -> bool:
	return player.global_position.distance_to(global_position) <= INTERACT_RADIUS


func hint() -> String:
	return "按 F 和%s聊聊" % display_name


func interact(_cell: Vector2i) -> void:
	var panel := get_tree().current_scene.get_node_or_null("UI/DialoguePanel")
	if panel == null:
		return
	if not stationary:
		var player := get_tree().get_first_node_in_group(&"player") as Node2D
		if player != null:
			_walking = false
			_update_facing(player.global_position - global_position)
			_stop_walking()
	_animator.trigger_greeting()
	_record_talk()
	var options: Array = []
	if dialogue != null:
		options = dialogue.options.duplicate(true)
	var gift_id: StringName = _giftable_item()
	if gift_id != &"":
		options.append({&"id": &"gift", &"text": "送点东西（%s）" % _item_name(gift_id)})
	if quest_options.is_valid():
		options.append_array(quest_options.call())
	if not options.is_empty():
		options.append({&"id": &"leave", &"text": "再见"})

	if dialogue != null and not dialogue.lines.is_empty():
		panel.call(&"open_lines", display_name, dialogue.lines, self, options)
		return
	panel.call(&"open_with", display_name, "今天天气不错。", options, self)


## 选项回调：默认只结束对话；需要开店/给任务的 NPC 重写它。
func on_dialogue_option(id: StringName) -> String:
	if id == &"gift":
		return _give_gift()
	return ""


func configure_quest_dialogue(options: Callable, response: Callable) -> void:
	quest_options = options
	quest_response = response


func on_dialogue_response(id: StringName) -> Dictionary:
	return quest_response.call(id) if quest_response.is_valid() else {}


## 今天第一次聊天加好感（每人每天一次，跨天由 Friendship 清空）。
func _record_talk() -> void:
	if npc_id == &"":
		return
	var friendship := get_tree().get_first_node_in_group(&"friendship")
	if friendship != null and friendship.has_method(&"talked"):
		friendship.call(&"talked", npc_id)


## 手上拿着的东西：工具与空手不算礼物。
func _giftable_item() -> StringName:
	var inventory := get_tree().get_first_node_in_group(&"inventory")
	if inventory == null or not inventory.has_method(&"active_item"):
		return &""
	var item_id: StringName = StringName(inventory.call(&"active_item"))
	if item_id == &"" or Inventory.TOOL_IDS.has(item_id):
		return &""
	return item_id


func _item_name(item_id: StringName) -> String:
	var inventory := get_tree().get_first_node_in_group(&"inventory")
	if inventory != null and inventory.has_method(&"item_name"):
		return String(inventory.call(&"item_name", item_id))
	return String(item_id)


## 送礼：扣 1 个手持物品，按喜好加好感，返回一句反应。
func _give_gift() -> String:
	var inventory := get_tree().get_first_node_in_group(&"inventory")
	var item_id: StringName = _giftable_item()
	if inventory == null or item_id == &"":
		return "你手上没拿东西呀。"
	if not bool(inventory.call(&"remove_item", item_id, 1)):
		return "……东西没送出去。"
	var liked: bool = liked_items.has(item_id)
	var friendship := get_tree().get_first_node_in_group(&"friendship")
	if friendship != null and friendship.has_method(&"gift"):
		friendship.call(&"gift", npc_id, liked)
	if liked:
		return "「%s」？这是我最喜欢的，太谢谢你了！" % _item_name(item_id)
	return "「%s」啊，我收下啦。" % _item_name(item_id)
