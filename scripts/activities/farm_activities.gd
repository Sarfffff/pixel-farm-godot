extends Node
## 新活动统一接入旧交互、背包、时间、社区和存档；不另建金币或日历。

signal changed
signal panel_requested(mode: StringName)
signal reset_requested
signal notified(text: String)

const FishingSession := preload("res://scripts/activities/fishing_session.gd")
const Settings = preload("res://scripts/data/farm_activities_data.gd")
const Recipe = preload("res://scripts/data/processing_recipe_data.gd")
const Store = preload("res://scripts/inventory/stack_store.gd")
const Prop = preload("res://scripts/world/interactions/activity_prop.gd")
const Processing = preload("res://scripts/activities/processing_session.gd")
const Transfer = preload("res://scripts/inventory/storage_transfer_service.gd")
const CommunityVisuals = preload("res://scripts/presentation/community_visuals.gd")
const SETTINGS: Settings = preload("res://data/activities/farm_activities.tres")
const RECIPE: Recipe = preload("res://data/recipes/pickled_tomato.tres")
const CHEST_ART: Texture2D = preload("res://assets/packs/presentation_v3/objects/chest_closed.png")
const CHEST_OPEN_ART: Texture2D = preload("res://assets/packs/presentation_v3/objects/chest_open.png")
const MACHINE_ART: Texture2D = preload("res://assets/packs/presentation_v3/objects/preserves_idle.png")
const MACHINE_WORKING_ART: Texture2D = preload("res://assets/packs/presentation_v3/objects/preserves_working.png")
const MACHINE_READY_ART: Texture2D = preload("res://assets/packs/presentation_v3/objects/preserves_ready.png")
const ROD_ART: Texture2D = preload("res://assets/packs/expansion_v1/fishing/bamboo_rod.png")
const BOBBER_ART: Texture2D = preload("res://assets/packs/expansion_v1/fishing/bobber.png")
const SIGN_ART: Texture2D = preload("res://assets/packs/content_v1/objects/craftables/sign_board.png")
const FISH_WAIT_ART: Texture2D = preload("res://assets/packs/content_v1/characters/player/farmer_female/fishing_cast_down_a.png")
const FISH_REEL_ART: Texture2D = preload("res://assets/packs/content_v1/characters/player/farmer_female/fishing_cast_down_b.png")
const RIPPLE_FRAMES: SpriteFrames = preload("res://assets/packs/content_v1/animations/effects/animated/fishing_ripple.tres")

var settings: Settings = SETTINGS
var inventory: Inventory
var player: CharacterBody2D
var storage: Store
var _panel_ref: WeakRef
## 历史访问别名，仅用于旧交互和检查；业务不依赖界面。
var panel: Node:
	get: return _panel_ref.get_ref() if _panel_ref != null else null
var _clock_node: Node
var _energy: Node
var _save: Callable
var _harvest_count: Callable
var _storage_open: bool = false
var processing := Processing.new()
var transfer := Transfer.new()
var visuals: CommunityVisuals
var pickups: Array[Prop] = []
var depleted: Array[int] = []
var last_day: int = 1
var processing_ready_day: int:
	get: return processing.ready_day
	set(value): processing.ready_day = value
var fishing := FishingSession.new()
## 技能端口（可选）：体力价、钓鱼参数与成功鱼获凭据；组合根注入。
var labor: Node
## 本次投竿固定的咬钩窗口，避免中途改参数造成收取不一致。
var _bite_window: float = 0.0
## 旧调用入口保留为适配属性；状态只有 FishingSession 一份。
var casts_today: int:
	get: return fishing.casts_today
	set(value): fishing.casts_today = value
var pending_fish: StringName:
	get: return fishing.pending_fish
	set(value): fishing.pending_fish = value
var fishing_state: StringName:
	get: return fishing.state
	set(value): fishing.state = value
var message: String = ""
var last_caught_fish: StringName = &""
var _rod: Sprite2D
var _fisher_pose: Sprite2D
var _bobber: Sprite2D
var _ripple: AnimatedSprite2D
var _line: Line2D
var _machine_status: Label
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _cast_tween: Tween
var _chest: Prop
var _machine: Prop
var _bite_marker: Label
var _visual_age: float = 0.0


func _ready() -> void:
	add_to_group(&"farm_activities")
	_rng.randomize()
	storage = Store.new(settings.storage_capacity)


## 技能只作为可选端口注入；未注入时钓鱼与采集沿用配置原价。
func configure_labor(port: Node) -> void:
	labor = port


func configure(bag: Inventory, actor: CharacterBody2D, clock: Node, energy: Node, save: Callable, harvest_count: Callable, world: Node2D, community_visuals: CommunityVisuals) -> void:
	inventory = bag
	player = actor
	_clock_node = clock
	_energy = energy
	_save = save
	_harvest_count = harvest_count
	visuals = community_visuals
	transfer.bag = bag
	transfer.storage = storage
	_chest = _prop(world, &"storage", -1, settings.chest_position, CHEST_ART, true)
	var machine: Prop = _prop(world, &"processing", -1, settings.machine_position, MACHINE_ART, true)
	_machine = machine
	_chest.offset = Vector2(0, -16)
	_machine.offset = Vector2(0, -16)
	_machine_status = Label.new()
	_machine_status.position = Vector2(-13, -35)
	_machine_status.add_theme_font_size_override("font_size", 6)
	_machine_status.add_theme_color_override("font_color", Color("f7eac6"))
	_machine_status.add_theme_color_override("font_outline_color", Color("4a3529"))
	_machine_status.add_theme_constant_override("outline_size", 2)
	machine.add_child(_machine_status)
	var marker: Prop = _prop(world, &"fishing", -1, settings.fishing_position, SIGN_ART, false)
	marker.radius = 22.0
	marker.offset.x = 22
	var symbol: Sprite2D = Sprite2D.new()
	symbol.texture = ROD_ART
	symbol.position = Vector2(22, -12)
	symbol.scale = Vector2.ONE * 0.45
	marker.add_child(symbol)
	for index: int in settings.forage_positions.size():
		var item: ItemData = inventory.definition(settings.forage_items[index])
		if item != null:
			pickups.append(_prop(world, &"forage", index, settings.forage_positions[index], item.icon, false))
	_rod = Sprite2D.new()
	_rod.texture = ROD_ART
	_rod.position = Vector2(5, -9)
	_rod.scale = Vector2.ONE * 0.65
	_rod.modulate.a = 0.0
	_rod.z_index = 1
	player.add_child(_rod)
	_fisher_pose = Sprite2D.new()
	_fisher_pose.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fisher_pose.texture = FISH_WAIT_ART
	_fisher_pose.offset = Vector2(0, -14)
	_fisher_pose.visible = false
	player.add_child(_fisher_pose)
	_bobber = Sprite2D.new()
	_bobber.texture = BOBBER_ART
	_bobber.position = settings.fishing_target
	_bobber.scale = Vector2.ONE * 0.3
	# 浮标本来就浮在水面上，标一下组，别被"道具脚下不能有水深"这类检查误判。
	_bobber.add_to_group(&"water_visual")
	world.add_child(_bobber)
	_ripple = AnimatedSprite2D.new()
	_ripple.sprite_frames = RIPPLE_FRAMES
	_ripple.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ripple.position = settings.fishing_target
	_ripple.scale = Vector2.ONE * 0.75
	_ripple.add_to_group(&"water_visual")
	world.add_child(_ripple)
	_bite_marker = Label.new()
	_bite_marker.text = "!"
	_bite_marker.z_index = 2
	_bite_marker.add_theme_font_size_override("font_size", 12)
	_bite_marker.add_theme_color_override("font_color", Color("fff1a8"))
	_bite_marker.add_theme_color_override("font_outline_color", Color("8a2c2c"))
	_bite_marker.add_theme_constant_override("outline_size", 2)
	_bite_marker.add_to_group(&"water_visual")
	world.add_child(_bite_marker)
	_line = Line2D.new()
	_line.width = 1.0
	_line.default_color = Color("eee3c2")
	_line.add_to_group(&"water_visual")
	world.add_child(_line)
	_set_fishing_visual(false)
	if clock != null:
		last_day = int(clock.day)
		clock.day_started.connect(on_day_started)
	_refresh_world()


func _prop(world: Node2D, kind: StringName, key: int, position: Vector2, texture: Texture2D, solid: bool) -> Prop:
	var prop: Prop = Prop.new()
	prop.name = String(kind).to_pascal_case() + str(key)
	prop.kind = kind
	prop.key = key
	prop.manager = self
	prop.position = position
	prop.texture = texture
	prop.offset = Vector2(0, -12 if solid or kind == &"fishing" else -5)
	world.add_child(prop)
	if solid:
		prop.add_body(Vector2(16, 8))
	return prop


func _process(delta: float) -> void:
	tick_fishing(delta)
	_visual_age += delta
	if is_instance_valid(_machine):
		_machine.offset.y = -16 + (int(_visual_age * 3) % 2 if processing_ready_day > today() else 0)
	if is_instance_valid(_bite_marker):
		var bounce: float = absf(sin(fishing.bite_elapsed * 10.0)) * 3.0 if fishing_state == &"bite" else 0.0
		_bite_marker.position = _bobber.position + Vector2(-3, -18.0 - bounce)
		_bite_marker.visible = fishing_state == &"bite"
	if _line.visible:
		_line.points = PackedVector2Array([player.global_position + Vector2(11, -23), _bobber.position])


func activity_hint(kind: StringName, key: int = -1) -> String:
	match kind:
		&"storage": return "[F] 农场木箱 · 存取物品"
		&"processing":
			if processing_ready_day == 0:
				return "[F] 腌制台 · 番茄 ×3 → 腌菜 ×1 / 过夜完成"
			return "[F] 领取番茄腌菜" if processing_ready_day <= today() else "腌制中 · 第 %d 天可领取" % processing_ready_day
		&"forage":
			if key >= 0 and key < settings.forage_items.size():
				return "[F] 采集%s · 体力 1" % inventory.definition(settings.forage_items[key]).display_name
		&"fishing":
			return "[F] 领取寄存鱼获" if pending_fish != &"" else "[F] 池塘钓鱼 · 竹鱼竿 / 每天三次"
	return ""


func interact_activity(kind: StringName, key: int = -1) -> void:
	match kind:
		&"storage":
			message = ""
			panel_requested.emit(&"storage")
		&"processing": use_processing()
		&"forage": collect_forage(key)
		&"fishing":
			if pending_fish == &"" and inventory.count_of(&"bamboo_rod") < 1:
				_notify("先去商店买竹鱼竿 · 80 金币")
				return
			message = ""
			last_caught_fish = &""
			panel_requested.emit(&"fishing")
			if pending_fish == &"" and fishing_state == &"idle":
				start_fishing()


func deposit(id: StringName, amount: int) -> int:
	var item: ItemData = inventory.definition(id)
	if item == null or amount <= 0:
		return 0
	if item.category == &"tool":
		_notify("工具随身保管，不放入木箱")
		return 0
	var moved: int = mini(mini(amount, inventory.count_of(id)), storage.capacity_for(id, item.max_stack))
	if moved <= 0:
		_notify("木箱已满 · 物品仍在背包")
		return 0
	moved = transfer.deposit(id, moved)
	if moved == 0: return 0
	_notify("存入%s ×%d" % [item.display_name, moved])
	_persist()
	return moved


func withdraw(id: StringName, amount: int) -> int:
	var item: ItemData = inventory.definition(id)
	if item == null or amount <= 0:
		return 0
	var moved: int = mini(mini(amount, storage.count_of(id)), _bag_capacity(id, item.max_stack))
	if moved <= 0:
		_notify("背包已满 · 物品仍在木箱")
		return 0
	moved = transfer.withdraw(id, moved)
	if moved == 0: return 0
	_notify("取出%s ×%d" % [item.display_name, moved])
	_persist()
	return moved


func _bag_capacity(id: StringName, maximum: int) -> int:
	var result: int = 0
	for index: int in inventory.slot_count():
		var slot: Dictionary = inventory.item_at(index)
		if slot.is_empty():
			result += maximum
		elif StringName(slot[&"id"]) == id:
			result += maxi(0, maximum - int(slot[&"count"]))
	return result


func collect_forage(index: int) -> bool:
	if index < 0 or index >= settings.forage_items.size() or depleted.has(index):
		return false
	var id: StringName = settings.forage_items[index]
	if not inventory.has_space_for(id, 1):
		_notify("背包已满 · 采集物留在原地")
		return false
	if not _spend(&"forage", 1):
		return false
	inventory.add_item(id, 1)
	depleted.append(index)
	_refresh_world()
	_notify("采到%s" % inventory.definition(id).display_name)
	if labor != null:
		labor.record(&"forage", "forage:home:activity:%d:%d" % [index, today()])
	_persist()
	return true


func use_processing() -> bool:
	if processing_ready_day > 0:
		if processing_ready_day > today():
			_notify("腌制中 · 第 %d 天可领取" % processing_ready_day)
			return false
		if not inventory.has_space_for(RECIPE.product, RECIPE.product_count):
			_notify("背包已满 · 腌菜保留在加工台")
			return false
		if not processing.collect(today(), inventory, RECIPE): return false
		_notify("领取%s ×%d" % [RECIPE.display_name, RECIPE.product_count])
	else:
		if not processing.start(today(), inventory, RECIPE):
			_notify("需要番茄 ×%d · 收获后再来腌制" % RECIPE.ingredient_count)
			return false
		_notify("已投入番茄 · 第 %d 天腌制完成" % processing_ready_day)
	_refresh_world()
	_persist()
	return true


func fishing_action() -> bool:
	if pending_fish != &"":
		return claim_fish()
	if fishing_state == &"bite":
		fishing.reel()
		_set_fishing_visual(false)
		_persist()
		return claim_fish()
	if fishing_state == &"waiting":
		message = "浮漂还没动静，再等等…"
		changed.emit()
		return false
	return start_fishing()


func start_fishing() -> bool:
	if fishing_state in [&"waiting", &"bite"] or pending_fish != &"":
		return false
	if inventory.count_of(&"bamboo_rod") < 1:
		_notify("先去商店买竹鱼竿 · 80 金币")
		return false
	if casts_today >= settings.fishing_limit:
		_notify("今天已投竿三次 · 明天再来")
		return false
	var candidate: StringName = settings.fish_items[_rng.randi_range(0, settings.fish_items.size() - 1)]
	if not inventory.has_space_for(candidate, 1):
		_notify("背包已满 · 先腾出一个鱼获位置")
		return false
	if not _spend(&"fishing", settings.fishing_cost):
		return false
	# 每次投竿只取一次技能参数，浮漂等待与咬钩窗口在本次投竿内固定。
	var params: Dictionary = _fishing_parameters()
	_bite_window = float(params.bite_window)
	fishing.start(candidate, _rng.randf_range(float(params.wait_min), float(params.wait_max)))
	message = ""
	last_caught_fish = &""
	if player.has_method(&"face_direction"):
		player.call(&"face_direction", &"down")
	else:
		player.set("_facing", &"down")
	_set_fishing_visual(true)
	if _cast_tween != null and _cast_tween.is_valid(): _cast_tween.kill()
	_cast_tween = create_tween()
	_rod.rotation = -0.7
	_cast_tween.tween_property(_rod, "rotation", 0.2, 0.3)
	_bobber.position = player.global_position + Vector2(5, -10)
	_cast_tween.parallel().tween_property(_bobber, "position", settings.fishing_target, 0.35)
	_cast_tween.tween_callback(_play_ripple)
	changed.emit()
	_persist()
	return true


func tick_fishing(delta: float) -> void:
	var previous: StringName = fishing_state
	if fishing.tick(delta, _active_bite_window()):
		cancel_fishing()
		_notify("鱼溜走了 · 咬钩时按 F 或空格收杆")
	elif fishing_state == &"bite":
		if previous != &"bite":
			_play_ripple()
		_bobber.position.y = settings.fishing_target.y + (2.5 if int(fishing.bite_elapsed * 10) % 2 == 0 else -0.5)
		if is_instance_valid(_ripple) and not _ripple.is_playing():
			_play_ripple()
		if is_instance_valid(_fisher_pose):
			_fisher_pose.texture = FISH_REEL_ART
			_fisher_pose.position.y = -1.0 if int(fishing.bite_elapsed * 10) % 2 == 0 else 0.0
	elif fishing_state == &"waiting":
		_bobber.position.y = settings.fishing_target.y + sin(_visual_age * 3.2) * 0.7
		if is_instance_valid(_ripple) and not _ripple.is_playing() and fmod(_visual_age, 1.6) < delta:
			_play_ripple()
		if is_instance_valid(_fisher_pose):
			_fisher_pose.texture = FISH_WAIT_ART
			_fisher_pose.position.y = sin(_visual_age * 2.5) * 0.4
	if previous != fishing_state:
		changed.emit()
	if is_instance_valid(_bite_marker): _bite_marker.visible = fishing_state == &"bite"


func claim_fish() -> bool:
	if pending_fish == &"":
		return false
	if not inventory.has_space_for(pending_fish, 1):
		_notify("背包已满 · 鱼获寄存在钓点，腾出空间后领取")
		return false
	var id: StringName = fishing.claim()
	last_caught_fish = id
	inventory.add_item(id, 1)
	_notify("钓到%s！可去商店出售" % inventory.definition(id).display_name)
	# 鱼已入包、寄存已清空后才上报；同一天同一投竿序号只计一次。
	if labor != null:
		labor.record(&"catch_fish", "fish:%d:%d" % [today(), casts_today])
	_persist()
	return true


func cancel_fishing() -> void:
	if _cast_tween != null and _cast_tween.is_valid(): _cast_tween.kill()
	_bite_window = 0.0
	fishing.cancel()
	_set_fishing_visual(false)
	changed.emit()


func fishing_text() -> String:
	if fishing_state == &"waiting": return "浮漂入水了，耐心等鱼咬钩…"
	if fishing_state == &"bite": return "鱼咬钩了！现在收杆！"
	if pending_fish != &"": return "鱼获已寄存 · 腾出背包空间后领取"
	return message if not message.is_empty() else "池塘里有鲫鱼和鲤鱼。准备好就投竿吧。"


func fishing_progress() -> float:
	return fishing.progress(_active_bite_window())


func _set_fishing_visual(shown: bool) -> void:
	if is_instance_valid(_rod): _rod.visible = shown
	if is_instance_valid(_fisher_pose):
		_fisher_pose.visible = shown
		if shown:
			_fisher_pose.texture = FISH_WAIT_ART
			_fisher_pose.position = Vector2.ZERO
	if is_instance_valid(player):
		var base_sprite := player.get_node_or_null("Sprite") as CanvasItem
		if base_sprite != null:
			base_sprite.visible = not shown
	if is_instance_valid(_bobber): _bobber.visible = shown
	if is_instance_valid(_ripple):
		_ripple.visible = shown
		if not shown: _ripple.stop()
	if is_instance_valid(_line): _line.visible = shown
	if is_instance_valid(_bite_marker): _bite_marker.visible = shown and fishing_state == &"bite"


func _play_ripple() -> void:
	if is_instance_valid(_ripple) and _ripple.visible:
		_ripple.position = Vector2(settings.fishing_target.x, _bobber.position.y)
		_ripple.frame = 0
		_ripple.play(&"play")


func on_day_started(day: int) -> void:
	if day <= last_day:
		return
	last_day = day
	casts_today = 0
	for index: int in mini(settings.forage_respawn_per_day, depleted.size()):
		depleted.pop_front()
	cancel_fishing()
	_refresh_world()
	changed.emit()


func _refresh_world() -> void:
	for pickup: Prop in pickups:
		pickup.visible = not depleted.has(pickup.key)
	if is_instance_valid(_machine_status):
		_machine_status.text = "可领取" if processing_ready_day > 0 and processing_ready_day <= today() else "腌制中" if processing_ready_day > 0 else "腌制台"
	if is_instance_valid(_chest):
		_chest.texture = CHEST_OPEN_ART if _storage_open else CHEST_ART
	if is_instance_valid(_machine):
		_machine.texture = MACHINE_ART if processing_ready_day == 0 else MACHINE_READY_ART if processing_ready_day <= today() else MACHINE_WORKING_ART


func _clock() -> Node:
	return _clock_node


func today() -> int:
	var clock: Node = _clock()
	return int(clock.day) if clock != null else 1


func tomorrow_text() -> String:
	var parts: Array[String] = []
	if processing_ready_day > 0 and processing_ready_day <= today() + 1:
		parts.append("腌菜可领取")
	var ready: int = int(_harvest_count.call()) if _harvest_count.is_valid() else 0
	if ready > 0:
		parts.append("预计 %d 株成熟" % ready)
	if not depleted.is_empty():
		parts.append("采集物补长 %d 处" % mini(depleted.size(), settings.forage_respawn_per_day))
	parts.append("钓鱼次数恢复")
	return "明日：" + " · ".join(parts)


## 技能减免后的实际价；未注入劳动端口时保持配置原价。
func _spend(action: StringName, amount: int) -> bool:
	var cost: int = int(labor.stamina_cost(action, amount)) if labor != null else amount
	if _energy != null and not _energy.spend(cost):
		_notify("体力不够 · 回屋睡一觉")
		return false
	return true


func _fishing_parameters() -> Dictionary:
	if labor != null:
		return labor.fishing_parameters(settings.fish_wait_min, settings.fish_wait_max, settings.fish_bite_window)
	return {"wait_min": settings.fish_wait_min, "wait_max": settings.fish_wait_max, "bite_window": settings.fish_bite_window}


func _active_bite_window() -> float:
	return _bite_window if _bite_window > 0.0 else settings.fish_bite_window


func _notify(text: String) -> void:
	message = text
	notified.emit(text)
	changed.emit()


func _persist() -> void:
	if _save.is_valid(): _save.call()


func attach_panel(view: Node) -> void:
	_panel_ref = weakref(view)


func set_storage_open(open: bool) -> void:
	_storage_open = open
	_refresh_world()


func to_dict() -> Dictionary:
	return {"slots": storage.slots.duplicate(true), "depleted": depleted.duplicate(), "last_day": last_day,
		"processing_ready_day": processing_ready_day, "casts_today": casts_today, "pending_fish": String(pending_fish)}


func from_dict(data: Dictionary) -> void:
	reset_requested.emit()
	_storage_open = false
	storage.restore(data.get("slots", []), inventory)
	depleted.clear()
	for value: Variant in data.get("depleted", []):
		var index: int = int(value)
		if index >= 0 and index < settings.forage_items.size() and not depleted.has(index): depleted.append(index)
	last_day = clampi(int(data.get("last_day", today())), 1, today())
	processing_ready_day = maxi(0, int(data.get("processing_ready_day", 0)))
	casts_today = clampi(int(data.get("casts_today", 0)), 0, settings.fishing_limit)
	pending_fish = StringName(data.get("pending_fish", ""))
	if not settings.fish_items.has(pending_fish): pending_fish = &""
	cancel_fishing()
	_refresh_world()
	visuals.refresh()
	changed.emit()
