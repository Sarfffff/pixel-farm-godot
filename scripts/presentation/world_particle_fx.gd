class_name WorldParticleFx
extends Node2D
## 轻量化像素粒子层：统一绘制脚步尘埃、锄地土块、浇水水花、伐木木屑、挖矿火花及村民个性微尘。
## 纯表现层组件，不持有或修改任何玩法状态，离树时自动清空。

const MAX_PARTICLES: int = 96

var _particles: Array[Dictionary] = []


func _ready() -> void:
	z_index = 12
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _exit_tree() -> void:
	_particles.clear()


func emit_footstep(world_pos: Vector2, move_dir: Vector2) -> void:
	var back: Vector2 = -move_dir.normalized() if move_dir.length_squared() > 0.01 else Vector2.ZERO
	for i: int in 2:
		var spread := Vector2(randf_range(-3.0, 3.0), randf_range(-1.5, 1.0))
		_spawn(
			world_pos + Vector2(randf_range(-2.5, 2.5), -1.0),
			back * randf_range(8.0, 16.0) + spread + Vector2(0.0, randf_range(-10.0, -4.0)),
			18.0,
			randf_range(0.20, 0.32),
			Color(0.86, 0.80, 0.67, 0.72),
			2.0 if i == 0 else 1.5
		)


func emit_tool_impact(tool: StringName, world_pos: Vector2, facing: Vector2) -> void:
	match tool:
		&"hoe", &"seeds":
			for _i: int in 6:
				_spawn(
					world_pos + Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 2.0)),
					Vector2(randf_range(-24.0, 24.0), randf_range(-42.0, -18.0)) + facing * 10.0,
					120.0,
					randf_range(0.26, 0.42),
					Color(0.56, 0.39, 0.25, 0.95) if randf() > 0.35 else Color(0.75, 0.58, 0.40, 0.92),
					2.0
				)
		&"watering_can":
			for _i: int in 8:
				_spawn(
					world_pos + Vector2(randf_range(-5.0, 5.0), randf_range(-4.0, 1.0)),
					Vector2(randf_range(-22.0, 22.0), randf_range(-34.0, -14.0)) + facing * 8.0,
					95.0,
					randf_range(0.24, 0.40),
					Color(0.55, 0.84, 0.95, 0.92) if randf() > 0.3 else Color(0.88, 0.97, 1.0, 0.95),
					2.0
				)
		&"axe":
			for _i: int in 7:
				_spawn(
					world_pos + Vector2(randf_range(-4.0, 4.0), randf_range(-6.0, -1.0)),
					Vector2(randf_range(-30.0, 30.0), randf_range(-46.0, -20.0)),
					125.0,
					randf_range(0.28, 0.46),
					Color(0.80, 0.61, 0.41, 0.95) if randf() > 0.4 else Color(0.55, 0.39, 0.26, 0.95),
					2.0
				)
		&"stone_pickaxe":
			for _i: int in 8:
				var spark: bool = randf() > 0.45
				_spawn(
					world_pos + Vector2(randf_range(-3.0, 3.0), randf_range(-5.0, 0.0)),
					Vector2(randf_range(-34.0, 34.0), randf_range(-52.0, -18.0)),
					130.0 if not spark else 60.0,
					randf_range(0.20, 0.38),
					Color(1.0, 0.95, 0.72, 1.0) if spark else Color(0.72, 0.75, 0.78, 0.95),
					2.0 if not spark else 1.5
				)


func emit_npc_accent(world_pos: Vector2, color: Color, upward: float = -14.0, life: float = 0.65) -> void:
	_spawn(
		world_pos + Vector2(randf_range(-5.0, 5.0), randf_range(-16.0, -8.0)),
		Vector2(randf_range(-7.0, 7.0), upward),
		-4.0,
		life,
		color,
		2.0
	)


func _spawn(world_pos: Vector2, vel: Vector2, gravity: float, life: float, color: Color, px_size: float) -> void:
	if _particles.size() >= MAX_PARTICLES:
		_particles.pop_front()
	_particles.append({
		"pos": to_local(world_pos),
		"vel": vel,
		"grav": gravity,
		"age": 0.0,
		"life": life,
		"color": color,
		"size": px_size,
	})
	queue_redraw()


func _process(delta: float) -> void:
	if _particles.is_empty():
		return
	var keep: Array[Dictionary] = []
	for p: Dictionary in _particles:
		var age: float = float(p["age"]) + delta
		var life: float = float(p["life"])
		if age >= life:
			continue
		var vel: Vector2 = p["vel"] as Vector2
		vel.y += float(p["grav"]) * delta
		p["vel"] = vel
		p["pos"] = (p["pos"] as Vector2) + vel * delta
		p["age"] = age
		keep.append(p)
	_particles = keep
	queue_redraw()


func _draw() -> void:
	for p: Dictionary in _particles:
		var t: float = clampf(float(p["age"]) / maxf(float(p["life"]), 0.001), 0.0, 1.0)
		var col: Color = p["color"] as Color
		col.a *= (1.0 - t)
		var s: float = float(p["size"])
		var pos: Vector2 = p["pos"] as Vector2
		draw_rect(Rect2(pos - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), col)
