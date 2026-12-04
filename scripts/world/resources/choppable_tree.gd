extends Sprite2D
signal obstacle_changed
## 命中摇晃、木屑、最终倒下。倒下的树桩保留脚底碰撞，还能再用斧头清掉。

@export var hits_required: int = 3
## 树桩需要几下斧头才能连根清掉。
@export var stump_hits_required: int = 1
@export var persistent_id: StringName = &""

var hits_remaining: int
var is_felled: bool = false
var stump_hits_remaining: int
var _motion: Tween
var _falling: bool = false


func _ready() -> void:
	hits_remaining = hits_required
	stump_hits_remaining = stump_hits_required
	add_to_group(&"choppable")


func blocked_reason() -> String:
	if _falling:
		return "树正在倒下 · 稍等片刻"
	if is_queued_for_deletion() or get_meta(&"cleared", false):
		return ""
	var remaining: int = stump_hits_remaining if is_felled else hits_remaining
	if remaining == 1:
		var bag := get_tree().get_first_node_in_group(&"inventory") as Inventory
		var amount: int = 1 if is_felled else hits_required
		if bag == null or not bag.has_space_for(&"wood", amount):
			return "背包空间不足 · 腾出空间再砍最后一下"
	return ""


func can_chop() -> bool:
	return not is_queued_for_deletion() and not get_meta(&"cleared", false) and (stump_hits_remaining if is_felled else hits_remaining) > 0 and blocked_reason().is_empty()


func chop(direction: Vector2i) -> bool:
	if not can_chop():
		return false
	if is_felled:
		_chop_stump(direction)
		return true
	hits_remaining -= 1
	if _motion != null and _motion.is_valid():
		_motion.kill()
	var side: float = -1.0 if direction.x < 0 else 1.0
	_motion = create_tween()
	if hits_remaining > 0:
		_motion.tween_property(self, "rotation", side * 0.10, 0.05)
		_motion.tween_property(self, "rotation", -side * 0.06, 0.07)
		_motion.tween_property(self, "rotation", 0.0, 0.10)
	else:
		is_felled = true
		_falling = true
		# 状态和收益同帧提交；动画期间保存也不会丢失或重复发木材。
		_drop_wood(hits_required)
		# Y 排序节点不移动；绕脚底转动树冠。
		_motion.tween_property(self, "rotation", -side * 0.08, 0.08)
		_motion.tween_property(self, "rotation", side * 1.45, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_motion.tween_callback(_leave_stump)
	return true


## 砍树桩：先晃两下，最后一击连根拔起。
func _chop_stump(direction: Vector2i) -> void:
	if stump_hits_remaining <= 0 or get_meta(&"cleared", false):
		return
	stump_hits_remaining -= 1
	if _motion != null and _motion.is_valid():
		_motion.kill()
	var side: float = -1.0 if direction.x < 0 else 1.0
	_motion = create_tween()
	if stump_hits_remaining > 0:
		_motion.tween_property(self, "offset:x", side * 1.0, 0.05)
		_motion.tween_property(self, "offset:x", 0.0, 0.08)
	else:
		_commit_stump_clear()
		_motion.tween_property(self, "scale", Vector2(1.15, 0.85), 0.08)
		_motion.tween_property(self, "modulate:a", 0.0, 0.14)
		_motion.tween_callback(_clear_stump)


func _leave_stump() -> void:
	_falling = false
	rotation = 0.0
	# 使用同一图集中的原生 32×32 树桩，1:1 像素不模糊。
	region_rect = Rect2(0 if hits_required == 2 else 32, 64, 32, 32)
	offset = Vector2(0, -15)
	var body := get_node_or_null("Body") as StaticBody2D
	if body != null:
		body.collision_layer = 1
		var collision := body.get_node("Trunk") as CollisionShape2D
		var shape := RectangleShape2D.new()
		shape.size = Vector2(8 if hits_required == 2 else 10, 6)
		collision.shape = shape
		collision.position = Vector2(0, -3)
	set_meta(&"felled", true)
	_obstacle_changed()


## 树桩被清掉：撤掉碰撞、掉落一根木材，脚下恢复成可开垦的草地。
func _clear_stump() -> void:
	if not get_meta(&"cleared", false):
		if not can_chop():
			return
		_commit_stump_clear()
	queue_free()


func _commit_stump_clear() -> void:
	set_meta(&"cleared", true)
	stump_hits_remaining = 0
	var body := get_node_or_null("Body") as StaticBody2D
	if body != null:
		body.collision_layer = 0
		body.collision_mask = 0
		body.queue_free()
	_drop_wood(1)
	_obstacle_changed()


func persistence_id() -> StringName:
	return persistent_id if persistent_id != &"" else StringName("farm/tree/%d/%d" % [roundi(position.x), roundi(position.y)])


func to_dict() -> Dictionary:
	return {&"hits": hits_remaining, &"felled": is_felled, &"stump_hits": stump_hits_remaining, &"cleared": bool(get_meta(&"cleared", false))}


func from_dict(state: Dictionary) -> void:
	if _motion != null and _motion.is_valid():
		_motion.kill()
	hits_remaining = clampi(int(state.get("hits", hits_required)), 0, hits_required)
	stump_hits_remaining = clampi(int(state.get("stump_hits", stump_hits_required)), 0, stump_hits_required)
	is_felled = bool(state.get("felled", false))
	if is_felled:
		_leave_stump()
	_obstacle_changed()


func _obstacle_changed() -> void:
	obstacle_changed.emit()


## 调用前已校验整批容量，没有跨帧等待。
func _drop_wood(count: int) -> void:
	var inventory := get_tree().get_first_node_in_group(&"inventory") as Inventory
	if inventory == null:
		return
	inventory.add_item(&"wood", count)
