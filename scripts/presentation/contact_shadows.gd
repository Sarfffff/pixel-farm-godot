extends Node2D
## 地面接触影用整数像素绘制，角色与道具仍按原来的 Y 排序。

var world: Node2D


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if world == null: return
	for child: Node in world.get_children():
		if not child is Node2D or child == self or not (child as Node2D).is_visible_in_tree(): continue
		var width: float = 9.0
		if child.name in [&"Cottage0", &"GeneralStore1", &"CommunityBuilding"]: width = 45.0
		elif child.name == &"ChickenCoop": width = 30.0
		elif child is Sprite2D and (child as Sprite2D).texture != null:
			if child.is_in_group(&"npc") or child.name in [&"Gardener", &"Carpenter", &"Fisherman", &"Shopkeeper"]:
				width = 10.0
			else:
				width = minf(22.0, (child as Sprite2D).get_rect().size.x * 0.55)
		elif not child is CharacterBody2D and not child.is_in_group(&"berry_bush"): continue
		elif child.is_in_group(&"chicken"):
			width = 8.0
		var p: Vector2 = (child as Node2D).position
		# 角色迈步腾空微伸展时，脚底阴影同步微收，增强离地踏步质感
		var live_sy: float = clampf((child as Node2D).scale.y, 0.94, 1.06)
		if child is CharacterBody2D:
			var sp := child.get_node_or_null("Sprite") as Node2D
			if sp != null:
				live_sy = clampf(sp.scale.y, 0.94, 1.06)
		var dyn_w: float = width * (2.0 - live_sy)
		draw_rect(Rect2(p + Vector2(-dyn_w / 2.0, -1), Vector2(dyn_w, 3)), Color(0.24, 0.30, 0.21, 0.12))
