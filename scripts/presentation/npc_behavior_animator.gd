class_name NpcBehaviorAnimator
extends RefCounted
## 村民专属动画控制器：
## - 100% 锐利像素（零旋转锯齿），按职业区分步态弹性、像素级自然眨眼与专属待机动作/微光粒子
## - 严格遵守表现层边界：不改寻路目标、不破坏 hframes/vframes、对话期间不乱转朝向

const MotionRig := preload("res://scripts/presentation/character_motion_rig.gd")
const ParticleFx := preload("res://scripts/presentation/world_particle_fx.gd")
const BLINK_DIR := "res://assets/textures/characters/npcs_v1/"

var npc_id: StringName = &""
var _owner: Sprite2D
var _rig := MotionRig.new()
var _idle_clock: float = 0.0
var _next_emote: float = 2.0
var _next_step_dust: float = 0.0
var _nod_pending: float = 0.0
var _rng := RandomNumberGenerator.new()
var _in_range_last: bool = false


func bind(owner: Sprite2D, id: StringName) -> void:
	_owner = owner
	npc_id = id
	_rng.seed = hash(String(id)) + 77
	_rig.bind(owner, 14.0, _rng.randf_range(0.0, TAU))
	var blink_path: String = BLINK_DIR + String(id) + "_blink.png"
	if ResourceLoader.exists(blink_path):
		_rig.bind_blink(load(blink_path) as Texture2D, owner.offset)
	match npc_id:
		&"carpenter":
			_rig.breath_speed = 2.0
			_rig.breath_amp = 0.016
			_rig.walk_bob_height = 0.90
		&"gardener":
			_rig.breath_speed = 2.9
			_rig.breath_amp = 0.022
			_rig.walk_bob_height = 1.05
		&"fisherman":
			_rig.breath_speed = 1.6
			_rig.breath_amp = 0.020
			_rig.walk_bob_height = 0.65
		&"shopkeeper":
			_rig.breath_speed = 2.2
			_rig.breath_amp = 0.018
			_rig.walk_bob_height = 0.0
	_next_emote = _rng.randf_range(1.6, 3.2)


func trigger_greeting() -> void:
	_rig.trigger_squash(0.085)


func reset_visual() -> void:
	if is_instance_valid(_owner):
		_owner.scale = Vector2.ONE
		_owner.rotation = 0.0


func tick_walker(delta: float, velocity: Vector2, walking: bool, interrupted: bool, set_facing_cb: Callable) -> void:
	if not is_instance_valid(_owner):
		return
	var saved_pos: Vector2 = _owner.position
	_rig.base_position = saved_pos
	var facing_row: int = _owner.frame_coords.y
	# 映射 3 列步态到落地(0)/过渡(1)：col 0 站姿为过渡抬升，col 1/2 跨步为落地
	var sync_frame: int = 1 if _owner.frame_coords.x == 0 else 0

	if interrupted:
		# 对话中仍保持柔和自然眨眼与轻微呼吸，绝不转头或移动
		_rig.update(delta, Vector2.ZERO, false, 24.0, 0, facing_row)
		_owner.position = saved_pos
		return

	_rig.update(delta, velocity if walking else Vector2.ZERO, false, 24.0, sync_frame, facing_row)
	_owner.position = saved_pos

	if walking:
		_idle_clock = 0.0
		_nod_pending = 0.0
		_next_step_dust -= delta
		if _next_step_dust <= 0.0:
			_next_step_dust = 0.40 if npc_id == &"gardener" else 0.56
			var fx := _find_fx()
			if fx != null:
				if npc_id == &"gardener" and _rng.randf() < 0.60:
					var petal: Color = Color(0.98, 0.92, 0.78, 0.88) if _rng.randf() > 0.4 else Color(0.70, 0.86, 0.54, 0.85)
					fx.emit_npc_accent(_owner.global_position, petal, -10.0, 0.60)
				else:
					fx.emit_footstep(_owner.global_position, velocity)
		return

	# 木匠第二拍确认点头
	if _nod_pending > 0.0:
		_nod_pending -= delta
		if _nod_pending <= 0.0:
			_rig.trigger_squash(0.055)

	_idle_clock += delta
	_next_emote -= delta
	if _next_emote > 0.0:
		return

	var fx := _find_fx()
	match npc_id:
		&"carpenter":
			# 木匠：环顾桥面与木工建筑，双拍自信点头 + 暖金工匠灵感星点
			var dirs: Array[int] = [0, 2, 3]
			if set_facing_cb.is_valid():
				set_facing_cb.call(dirs[_rng.randi_range(0, dirs.size() - 1)])
			_rig.trigger_squash(0.06)
			_nod_pending = 0.22
			if fx != null:
				fx.emit_npc_accent(_owner.global_position, Color(0.96, 0.85, 0.50, 0.92), -16.0, 0.58)
			_next_emote = _rng.randf_range(2.4, 4.0)
		&"gardener":
			# 园艺师：微笑打理田边花草，轻快小弹跳 + 花瓣与嫩叶微光
			var dirs: Array[int] = [0, 2, 3]
			if set_facing_cb.is_valid():
				set_facing_cb.call(dirs[_rng.randi_range(0, dirs.size() - 1)])
			_rig.trigger_squash(-0.045)
			if fx != null:
				var col: Color = Color(0.68, 0.86, 0.54, 0.92) if _rng.randf() > 0.45 else Color(0.99, 0.93, 0.80, 0.94)
				fx.emit_npc_accent(_owner.global_position, col, -13.0, 0.72)
			_next_emote = _rng.randf_range(1.8, 3.2)
		&"fisherman":
			# 渔夫：平静望向南面池塘，舒缓深呼吸 + 柔和湖光微尘
			if set_facing_cb.is_valid():
				set_facing_cb.call(0)
			if fx != null:
				fx.emit_npc_accent(_owner.global_position, Color(0.66, 0.88, 0.95, 0.86), -10.0, 0.78)
			_next_emote = _rng.randf_range(2.8, 4.4)
		_:
			_next_emote = 3.0


func tick_shopkeeper(delta: float, player_in_range: bool) -> void:
	if not is_instance_valid(_owner):
		return
	# 店主严格保持 frame == 0 朝下，柔和呼吸 + 自然眨眼 + 迎宾弹跳与金光
	if player_in_range and not _in_range_last:
		trigger_greeting()
		var fx := _find_fx()
		if fx != null:
			fx.emit_npc_accent(_owner.global_position, Color(0.98, 0.89, 0.58, 0.90), -15.0, 0.55)
	_in_range_last = player_in_range
	var saved_pos: Vector2 = _owner.position
	_rig.base_position = saved_pos
	_rig.update(delta, Vector2.ZERO, false, 1.0, 0, 0)
	_owner.position = saved_pos


func _find_fx() -> ParticleFx:
	if not is_instance_valid(_owner) or _owner.get_tree() == null:
		return null
	return _owner.get_tree().get_first_node_in_group(&"world_particle_fx") as ParticleFx
