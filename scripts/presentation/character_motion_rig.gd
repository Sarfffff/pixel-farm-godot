class_name CharacterMotionRig
extends RefCounted
## 角色二次动态表现器：
## - 彻底杜绝低像素旋转锯齿（日常待机/行走保持 0° 锐利像素描边）
## - 步态起伏与真实动画帧严格同步（落地跨步扎实、收腿过渡轻抬，绝不脱节）
## - 脚底锚定柔和呼吸 + 停步/急转/命中瞬态弹性 + 像素级自然眨眼覆盖层
## 纯表现层组件，不修改宿主逻辑坐标或碰撞体。

var sprite: Node2D
var base_position: Vector2 = Vector2.ZERO
var foot_height: float = 14.0
var breath_speed: float = 2.4
var breath_amp: float = 0.018
var walk_bob_height: float = 0.85

var _time: float = 0.0
var _was_moving: bool = false
var _squash: float = 0.0
var _lunge: Vector2 = Vector2.ZERO
var _bob: float = 0.0

var _blink_overlay: Sprite2D
var _blink_timer: float = 0.0
var _blink_next: float = 3.0
var _blink_rng := RandomNumberGenerator.new()


func bind(target_sprite: Node2D, anchor_foot_height: float = 14.0, phase_offset: float = 0.0) -> void:
	sprite = target_sprite
	if sprite != null:
		base_position = sprite.position
	foot_height = anchor_foot_height
	_time = phase_offset
	_blink_rng.seed = hash(str(target_sprite.get_path()) if (target_sprite != null and target_sprite.is_inside_tree()) else str(phase_offset)) + 19
	_blink_next = _blink_rng.randf_range(2.2, 4.0)


func bind_blink(blink_texture: Texture2D, overlay_offset: Vector2 = Vector2.ZERO) -> void:
	if not is_instance_valid(sprite) or blink_texture == null:
		return
	if is_instance_valid(_blink_overlay):
		_blink_overlay.queue_free()
	var overlay := Sprite2D.new()
	overlay.name = "BlinkOverlay"
	overlay.texture = blink_texture
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.hframes = 1
	overlay.vframes = 4
	overlay.offset = overlay_offset
	overlay.visible = false
	sprite.add_child(overlay)
	_blink_overlay = overlay


func trigger_squash(amount: float = 0.07) -> void:
	_squash = clampf(_squash + amount, -0.11, 0.13)


func trigger_lunge(direction: Vector2, distance: float = 2.2) -> void:
	_lunge = direction.normalized() * distance if direction.length_squared() > 0.01 else Vector2.ZERO


func reset() -> void:
	_squash = 0.0
	_lunge = Vector2.ZERO
	_bob = 0.0
	if is_instance_valid(_blink_overlay):
		_blink_overlay.visible = false
	if is_instance_valid(sprite):
		sprite.position = base_position
		sprite.scale = Vector2.ONE
		sprite.rotation = 0.0


func update(delta: float, velocity: Vector2, is_acting: bool, move_speed: float = 72.0, walk_frame: int = -1, facing_row: int = 0) -> void:
	if not is_instance_valid(sprite):
		return
	var dt: float = maxf(delta, 0.0)
	_time += dt
	var speed: float = velocity.length()
	var moving: bool = not is_acting and speed > 2.5

	if _was_moving and not moving and not is_acting:
		trigger_squash(0.055)
	elif not _was_moving and moving and not is_acting:
		# 起步瞬间轻微蹬地拉伸
		trigger_squash(-0.04)
	_was_moving = moving

	_squash = lerpf(_squash, 0.0, 1.0 - exp(-dt * 18.0))
	_lunge = _lunge.lerp(Vector2.ZERO, 1.0 - exp(-dt * 20.0))

	var target_bob: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0

	if is_acting:
		target_bob = 0.0
	elif moving:
		# 与真实行走帧严格同步：过渡帧（1/3）轻微上浮，跨步落地帧（0/2）稳踏地面
		var is_passing: bool = (walk_frame == 1 or walk_frame == 3) if walk_frame >= 0 else (sin(_time * 12.0) > 0.0)
		target_bob = -walk_bob_height if is_passing else 0.0
		sy = 1.02 if is_passing else 0.985
		sx = 0.988 if is_passing else 1.015
	else:
		var breath: float = sin(_time * breath_speed)
		sy = 1.0 + breath * breath_amp
		sx = 1.0 - breath * (breath_amp * 0.6)

	_bob = lerpf(_bob, target_bob, 1.0 - exp(-dt * 22.0))

	sx += _squash
	sy -= _squash
	sprite.scale = Vector2(sx, sy)
	# 保持 0 旋转，杜绝低分辨率像素描边锯齿与抖动
	sprite.rotation = 0.0
	var foot_comp_y: float = (1.0 - sy) * foot_height
	sprite.position = base_position + Vector2(0.0, foot_comp_y + _bob) + _lunge

	_update_blink(dt, not moving and not is_acting, facing_row)


func _update_blink(dt: float, can_blink: bool, facing_row: int) -> void:
	if not is_instance_valid(_blink_overlay):
		return
	# 背对镜头（up == 1）或正在移动/挥动工具时不显示眨眼层
	if not can_blink or facing_row == 1:
		_blink_overlay.visible = false
		_blink_timer = 0.0
		return
	_blink_overlay.frame = clampi(facing_row, 0, 3)
	if _blink_timer > 0.0:
		_blink_timer -= dt
		_blink_overlay.visible = _blink_timer > 0.0
		return
	_blink_next -= dt
	if _blink_next <= 0.0:
		_blink_timer = 0.14
		_blink_next = _blink_rng.randf_range(2.6, 4.8)
		_blink_overlay.visible = true
	else:
		_blink_overlay.visible = false
