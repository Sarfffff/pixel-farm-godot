extends Node2D
## 显式 [F] 交互跨区传送路标：自带路灯、飘浮指示标与深色底牌，确保在地图中清晰可见。

signal requested(target: StringName, arrival: StringName)

var target: StringName
var arrival: StringName
var destination_name: String
var prominent: bool = false
var _beacon: Label
var _time: float = 0.0


func _ready() -> void:
	add_to_group(&"interactable")
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/packs/content_v1/objects/craftables/sign_board.png")
	sprite.offset = Vector2(0, -14)
	var body := StaticBody2D.new()
	body.name = "FootCollision"
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 6)
	shape.shape = rect
	shape.position = Vector2(0, -2)
	body.add_child(shape)
	sprite.add_child(body)
	add_child(sprite)

	# 入口旁加装温暖路灯，显著提高视觉辨识度
	var lamp_tex: Texture2D = load("res://assets/packs/world_regions_v1/props/lamp_post.png")
	if lamp_tex != null:
		var lamp := Sprite2D.new()
		lamp.texture = lamp_tex
		lamp.position = Vector2(14, 0)
		lamp.offset = Vector2(0, -18)
		add_child(lamp)
	if prominent:
		var banner_tex: Texture2D = load("res://assets/packs/world_regions_v1/props/banner_post.png")
		if banner_tex != null:
			var banner := Sprite2D.new()
			banner.texture = banner_tex
			banner.position = Vector2(-15, 0)
			banner.offset = Vector2(0, -20)
			add_child(banner)

	# 深色胶囊铭牌，保证在草地/树影前依然一眼可见
	var panel := PanelContainer.new()
	panel.position = Vector2(-42, -46 if prominent else -38)
	panel.custom_minimum_size = Vector2(84, 14)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.14, 0.10, 0.88)
	style.border_color = Color("f0c869" if prominent else "d8bc82")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(2)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var label := Label.new()
	label.text = ("→ " if prominent else "") + destination_name + " [F]"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 7)
	label.add_theme_color_override("font_color", Color("ffe7a8" if prominent else "f0dfb5"))
	label.add_theme_color_override("font_outline_color", Color("2b2218"))
	label.add_theme_constant_override("outline_size", 1)
	panel.add_child(label)

	_beacon = Label.new()
	_beacon.text = "▼"
	_beacon.position = Vector2(-6, -58 if prominent else -50)
	_beacon.size.x = 12
	_beacon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_beacon.add_theme_font_size_override("font_size", 8)
	_beacon.add_theme_color_override("font_color", Color("ffd45e"))
	_beacon.add_theme_color_override("font_outline_color", Color("3a2b1c"))
	_beacon.add_theme_constant_override("outline_size", 2)
	add_child(_beacon)


func _process(delta: float) -> void:
	if _beacon == null:
		return
	_time += delta * 4.0
	var base_y: float = -58.0 if prominent else -50.0
	_beacon.position.y = base_y + sin(_time) * 2.5


func player_in_range(player: Node2D) -> bool:
	return is_visible_in_tree() and player.global_position.distance_to(global_position) <= 30.0


func hint() -> String:
	return "[F] 前往 " + destination_name


func interact(_cell: Vector2i) -> void:
	requested.emit(target, arrival)
