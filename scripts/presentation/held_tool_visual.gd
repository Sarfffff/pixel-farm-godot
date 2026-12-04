class_name HeldToolVisual
extends RefCounted
## 玩家手持工具/种子袋表现层挂件：
## - 使用与 farmer_female 同画风、同色板、同像素比例的专用手持图集（held_tools_v1.png），
##   彻底避免直接把超大 16x16 UI 图标贴在角色躯干上
## - 长柄农具采用自然垂握前倾姿势，水壶与种子袋由手部提握垂挂在腰腿侧，绝不遮挡面部
## - 朝上背对镜头自动置后（show_behind_parent），劳作挥动与钓鱼期间自动隐藏
## - 纯表现层组件，不修改宿主动画状态、逻辑坐标或背包数据

const SHEET: Texture2D = preload("res://assets/textures/characters/held_tools_v1.png")
const FRAME_COUNT: int = 9

const FRAME_BY_ID: Dictionary[StringName, int] = {
	&"hoe": 0,
	&"axe": 1,
	&"stone_pickaxe": 2,
	&"watering_can": 3,
	&"copper_watering_can": 4,
	&"seeds": 5,
	&"carrot_seeds": 5,
	&"turnip_seeds": 6,
	&"wheat_seeds": 7,
	&"tomato_seeds": 8,
}

## 按握持样式分组的四方向手部锚点（相对于 Player/Sprite 中心，像素单位）：
## - handle: 长柄农具（锄头/斧头/石镐），手指握住柄端自然斜向下前垂握
## - can: 紧凑水壶/铜水壶，提手贴合垂下的手掌、壶身自然悬在腿侧
## - seed: 小巧束口种子袋，捏住袋口垂于腰腿侧
const ANCHORS: Dictionary[StringName, Dictionary] = {
	&"handle": {
		&"down": Vector2(10.0, 9.0),
		&"up": Vector2(9.0, 8.0),
		&"left": Vector2(-6.0, 9.0),
		&"right": Vector2(6.0, 9.0),
	},
	&"can": {
		&"down": Vector2(9.0, 9.0),
		&"up": Vector2(8.0, 8.0),
		&"left": Vector2(-6.0, 9.0),
		&"right": Vector2(6.0, 9.0),
	},
	&"seed": {
		&"down": Vector2(8.0, 8.0),
		&"up": Vector2(7.0, 7.0),
		&"left": Vector2(-5.0, 8.0),
		&"right": Vector2(5.0, 8.0),
	},
}

var _host_sprite: Node2D
var _sprite: Sprite2D
var _held_id: StringName = &""
var _frame_index: int = -1
var _style: StringName = &"handle"
var _swing_offset: Vector2 = Vector2.ZERO
var _equip_pop: float = 0.0


func bind(host_sprite: Node2D) -> void:
	_host_sprite = host_sprite
	if not is_instance_valid(_host_sprite):
		return
	if is_instance_valid(_sprite):
		_sprite.queue_free()
	var node := Sprite2D.new()
	node.name = "HeldTool"
	node.texture = SHEET
	node.hframes = FRAME_COUNT
	node.vframes = 1
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.centered = true
	node.visible = false
	_host_sprite.add_child(node)
	_sprite = node


func set_held_id(held_id: StringName, trigger_pop: bool = true) -> void:
	if not is_instance_valid(_sprite):
		return
	var next_frame: int = int(FRAME_BY_ID.get(held_id, -1))
	var changed: bool = held_id != _held_id or next_frame != _frame_index
	_held_id = held_id if next_frame >= 0 else &""
	_frame_index = next_frame
	_style = _resolve_style(_held_id)
	if next_frame >= 0:
		_sprite.frame = next_frame
		if changed and trigger_pop:
			_equip_pop = 1.0


func held_id() -> StringName:
	return _held_id


func update(delta: float, facing: StringName, is_acting: bool, is_moving: bool, walk_frame: int) -> void:
	if not is_instance_valid(_sprite):
		return
	var dt: float = maxf(delta, 0.0)
	_equip_pop = maxf(0.0, _equip_pop - dt * 9.0)

	if is_acting or _frame_index < 0:
		_sprite.visible = false
		_swing_offset = Vector2.ZERO
		return

	_sprite.visible = true
	var dir: StringName = facing if facing in [&"down", &"up", &"left", &"right"] else &"down"
	var group: Dictionary = ANCHORS.get(_style, ANCHORS[&"seed"])
	var base_pos: Vector2 = group.get(dir, Vector2(8.0, 8.0))

	# 与脚步帧同步的自然轻摆，幅度克制以贴合垂臂手心
	var target_swing: Vector2 = Vector2.ZERO
	if is_moving:
		if dir == &"left" or dir == &"right":
			match walk_frame:
				0: target_swing = Vector2(-0.6, 0.0)
				1: target_swing = Vector2(0.0, -0.4)
				2: target_swing = Vector2(0.6, 0.0)
				3: target_swing = Vector2(0.0, -0.4)
		else:
			match walk_frame:
				0: target_swing = Vector2(0.0, 0.4)
				2: target_swing = Vector2(0.0, -0.4)
				_: target_swing = Vector2.ZERO
	_swing_offset = _swing_offset.lerp(target_swing, 1.0 - exp(-dt * 22.0))

	# 切换工具时轻微提手反馈，保持 1:1 像素不失真
	var pop_lift: float = -1.2 * sin(_equip_pop * PI) if _equip_pop > 0.0 else 0.0

	_sprite.flip_h = (dir == &"left")
	_sprite.show_behind_parent = (dir == &"up")
	_sprite.scale = Vector2.ONE
	_sprite.rotation = 0.0
	_sprite.position = base_pos + _swing_offset + Vector2(0.0, pop_lift)


func reset() -> void:
	_swing_offset = Vector2.ZERO
	_equip_pop = 0.0
	if is_instance_valid(_sprite):
		_sprite.scale = Vector2.ONE
		_sprite.rotation = 0.0


func sprite() -> Sprite2D:
	return _sprite


func _resolve_style(id: StringName) -> StringName:
	if id in [&"hoe", &"axe", &"stone_pickaxe"]:
		return &"handle"
	if id in [&"watering_can", &"copper_watering_can"]:
		return &"can"
	return &"seed"
