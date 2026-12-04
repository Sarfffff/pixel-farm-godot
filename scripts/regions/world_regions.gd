extends Node
## 区域引擎适配：支持真正的按需跨场景动态加载与卸载；保留Main和核心系统，只搬迁同一个玩家。

signal region_changed(id: StringName)
signal map_requested

const Factory = preload("res://scripts/regions/region_factory.gd")
const Ledger = preload("res://scripts/regions/resource_ledger.gd")
const Harvest = preload("res://scripts/regions/harvest_service.gd")
const Interaction = preload("res://scripts/regions/region_interaction.gd")
const Portal = preload("res://scripts/regions/region_portal.gd")
const Station = preload("res://scripts/regions/region_station.gd")
const ActivityService = preload("res://scripts/regions/region_activity_service.gd")
const Layout = preload("res://scripts/world/maps/region_layout.gd")
const RULES: Resource = preload("res://data/maps/resource_rules.tres")
const ROUTES: Resource = preload("res://data/maps/region_routes.tres")

## 农舍农场东北侧开阔草坪入口（避开工作台、箱子与东边界树冠，出门立即可见）。
const HOME_GATE_POSITION := Vector2(544, 134)
const HOME_RETURN_DEFAULT := Vector2(522, 144)

var active_region: StringName = &"home"
var ledger := Ledger.new()
var harvest := Harvest.new()
var activities := ActivityService.new()
var stamina: Node
var player: CharacterBody2D
var _host: Node2D
var _farm: Node2D
var _field: Node
var _house: Node
var _camera: Camera2D
var _clock: Node
var _inventory: Inventory
var _interaction: Node
## 仅包含当前在场景树中的区域节点（始终含 "home"，以及至多 1 个按需加载的外部区域）。
var _roots: Dictionary = {}
var _profiles: Dictionary = {}
var _station_summaries: Dictionary = {}
var _sprites: Dictionary = {}
var _loot_nodes: Dictionary = {}
var _loaded_external: StringName = &""
var _home_return: Vector2 = HOME_RETURN_DEFAULT
var _busy: bool = false
var _map_button: Button
var _labor: Node


func _ready() -> void:
	add_to_group(&"world_regions")


func configure(host: Node2D, actor: CharacterBody2D, farm: Node2D, field: Node, house: Node, camera: Camera2D, clock: Node, bag: Inventory, energy: Node) -> void:
	_host = host
	player = actor
	_farm = farm
	_field = field
	_house = house
	_camera = camera
	_clock = clock
	_inventory = bag
	stamina = energy
	ledger.rules = RULES.rules
	ledger.last_day = int(clock.day)
	harvest.ledger = ledger
	harvest.inventory = bag
	harvest.spend_stamina = energy.spend
	harvest.current_day = func() -> int: return int(_clock.day)
	harvest.rejected.connect(_message)
	harvest.acted.connect(_harvest_feedback)
	activities.inventory = bag
	activities.spend_stamina = energy.spend
	activities.restore_stamina = energy.restore
	activities.current_day = func() -> int: return int(_clock.day)
	activities.advance_minutes = _advance_clock_minutes
	activities.last_day = int(clock.day)
	activities.feedback.connect(_message)

	_interaction = Interaction.new()
	_interaction.name = "RegionInteraction"
	_interaction.manager = self
	_interaction.player = actor
	add_child(_interaction)

	# 仅挂载主农场；全部 14 张外部地图按需跨场景加载，启动时只建立轻量配置与资源账本。
	_roots["home"] = farm
	for id: String in Layout.REGION_IDS:
		var profile: Resource = load("res://data/maps/" + id + ".tres")
		_profiles[id] = profile
		var summary: Dictionary = Factory.summary_from_profile(profile)
		ledger.seed_region(StringName(id), summary.entries)
		_station_summaries[id] = summary.stations
	ledger.changed.connect(_refresh_region)

	# 主农场东侧醒目出口路标
	for route: Array in ROUTES.connections.get("home", []):
		var sign := Portal.new()
		sign.name = "Route_" + String(route[1])
		sign.target = StringName(route[1])
		sign.arrival = StringName(route[2])
		sign.destination_name = region_name(StringName(route[1]))
		sign.prominent = true
		sign.position = HOME_GATE_POSITION
		sign.requested.connect(request_travel)
		_farm.get_node("World").add_child(sign)

	_build_hud_banner()
	_update_name()


func _build_hud_banner() -> void:
	var ui: Node = _host.get_node_or_null("UI")
	if ui == null:
		return
	_map_button = Button.new()
	_map_button.name = "WorldMapButton"
	_map_button.position = Vector2(180, 5)
	_map_button.custom_minimum_size = Vector2(170, 18)
	_map_button.focus_mode = Control.FOCUS_NONE
	_map_button.add_theme_font_size_override("font_size", 7)
	_map_button.add_theme_color_override("font_color", Color("ffe7a8"))
	_map_button.add_theme_color_override("font_hover_color", Color("ffffff"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.18, 0.14, 0.10, 0.86)
	normal.border_color = Color("d8b464")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.set_content_margin_all(3)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.28, 0.21, 0.14, 0.94)
	hover.border_color = Color("ffe082")
	_map_button.add_theme_stylebox_override("normal", normal)
	_map_button.add_theme_stylebox_override("hover", hover)
	_map_button.add_theme_stylebox_override("pressed", hover)
	_map_button.pressed.connect(func() -> void: map_requested.emit())
	ui.add_child(_map_button)


## 组合根注入经济与界面端口：区域特色玩法不反向查找 UI 或经济节点。
func configure_services(economy: Economy, open_shop_cb: Callable, open_orders_cb: Callable) -> void:
	if economy != null:
		activities.earn_coins = economy.earn
	activities.open_shop = open_shop_cb
	activities.open_orders = open_orders_cb


func _advance_clock_minutes(delta: int) -> void:
	if _clock == null or delta <= 0:
		return
	_clock.minutes = mini(int(_clock.minutes) + delta, int(_clock.CLOSE_MINUTES) - 10)
	_clock.time_changed.emit(_clock.day, _clock.minutes)


func _on_station_activated(station_id: String, kind: StringName, region_id: StringName, extra: Dictionary) -> void:
	var ok: bool = activities.activate(station_id, kind, region_id, extra)
	if ok:
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"harvest")


## 组合根注入技能端口：区域采集的体力价与劳动凭据统一走同一服务。
func configure_labor(port: Node) -> void:
	_labor = port
	if port == null:
		harvest.cost_of = Callable()
		harvest.record_labor = Callable()
		activities.cost_of = Callable()
		activities.record_labor = Callable()
		return
	harvest.cost_of = func(rule_tool: StringName, _used: StringName, base: int) -> int:
		return int(port.stamina_cost(_skill_action(rule_tool), base))
	harvest.record_labor = port.record
	activities.cost_of = func(action: StringName, _used: StringName, base: int) -> int:
		return int(port.stamina_cost(action, base))
	activities.record_labor = port.record


func harvest_cost(rule: Dictionary, tool: StringName) -> int:
	return harvest.stamina_cost(rule, tool)


func _skill_action(rule_tool: StringName) -> StringName:
	match String(rule_tool):
		"axe": return &"axe"
		"stone_pickaxe": return &"stone_pickaxe"
	return &"forage"


func region_name(id: StringName) -> String:
	if id == &"home": return "农舍农场"
	if id == &"farm": return "农场荒地"
	var profile: Resource = _profiles.get(String(id))
	return profile.display_name if profile != null else String(id)


func known_region(id: StringName) -> bool:
	return id == &"home" or _profiles.has(String(id))


func loaded_region_count() -> int:
	return 1 if _loaded_external != &"" else 0


## 只读世界地图目录，供 WorldMapPresenter 整理展示快照。
func region_catalog() -> Array[Dictionary]:
	var list: Array[Dictionary] = [{
		"id": &"home",
		"name": "农舍农场",
		"purpose": "种植耕地、鸡舍、农舍睡觉与初始杂货店",
		"stations": ["耕地种植", "农舍休息", "杂货店", "社区中心"],
		"neighbors": _neighbor_names("home"),
	}]
	for id: String in Layout.REGION_IDS:
		var profile: Resource = _profiles[id]
		var st_titles: Array[String] = []
		for st: Dictionary in _station_summaries.get(id, []):
			var t: String = String(st.title)
			if not st_titles.has(t): st_titles.append(t)
		list.append({
			"id": StringName(id),
			"name": region_name(StringName(id)),
			"purpose": profile.purpose,
			"stations": st_titles,
			"neighbors": _neighbor_names(id),
		})
	return list


func route_connections() -> Dictionary:
	return ROUTES.connections


func _neighbor_names(id: String) -> Array[String]:
	var dir_cn := {"north": "北", "south": "南", "east": "东", "west": "西"}
	var out: Array[String] = []
	for route: Array in ROUTES.connections.get(id, []):
		out.append("%s→%s" % [String(dir_cn.get(String(route[0]), String(route[0]))), region_name(StringName(route[1]))])
	return out


func region_origin() -> Vector2:
	return (_roots[String(active_region)] as Node2D).global_position


## 异步跨场景加载切换：淡出期间通过 ResourceLoader 线程预加载目标 .tscn，到达后卸载旧区域场景。
func request_travel(target: StringName, arrival: StringName = &"west") -> void:
	if _busy or player.input_locked or player.is_acting or _house.is_inside() or not known_region(target):
		return
	if target == active_region:
		return
	_busy = true
	player.set_input_locked(true)
	var preloaded: PackedScene = null
	var scene_file: String = ""
	if target != &"home" and _loaded_external != target:
		scene_file = Factory.scene_path(target)
		ResourceLoader.load_threaded_request(scene_file)
	var fade: Node = _host.get_node_or_null("ScreenFade")
	if fade != null:
		await fade.fade_out(0.18)
	if not scene_file.is_empty():
		while ResourceLoader.load_threaded_get_status(scene_file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		preloaded = ResourceLoader.load_threaded_get(scene_file) as PackedScene
	travel_to(target, arrival, preloaded)
	if fade != null:
		await fade.fade_in(0.22)
	player.set_input_locked(false)
	_busy = false


## 同步跨场景切换：按需加载目标 .tscn 并卸载旧外部场景。
func travel_to(target: StringName, arrival: StringName = &"west", preloaded: PackedScene = null) -> bool:
	if not known_region(target) or _house.is_inside():
		return false
	if active_region == &"home" and target != &"home":
		_home_return = player.global_position
	if target != &"home":
		_ensure_region_loaded(target, preloaded)
	var point: Vector2 = _home_return if target == &"home" else _gate_position(String(target), arrival) + _inward(arrival) * 24.0
	_switch_to(target, point)
	return true


func recover_home() -> void:
	if active_region == &"home":
		return
	var door := _host.get_node("Farm/World/CottageDoor") as Node2D
	_switch_to(&"home", door.global_position + Vector2(0, 16))


func _ensure_region_loaded(target: StringName, preloaded: PackedScene = null) -> void:
	var id: String = String(target)
	if _roots.has(id):
		return
	var root: Node2D = Factory.instantiate_region(target, preloaded)
	root.name = "Region_" + id
	root.position = Vector2(3000, 0)
	root.visible = false
	root.process_mode = Node.PROCESS_MODE_DISABLED
	_host.add_child(root)
	_roots[id] = root
	_sprites[id] = {}
	for node: Node in root.get_node("World").get_children():
		if node.has_meta(&"stable_id"):
			_sprites[id][String(node.get_meta(&"stable_id"))] = node
	var loot := Node2D.new()
	loot.name = "GroundDrops"
	loot.y_sort_enabled = true
	root.get_node("World").add_child(loot)
	_loot_nodes[id] = loot
	for st: Dictionary in root.get_meta(&"stations", []):
		var station := Station.new()
		station.name = "Station_" + String(st.id)
		station.station_id = String(st.id)
		station.kind = StringName(st.kind)
		station.region_id = target
		station.title = String(st.title)
		station.hint_provider = activities.hint_for
		var fp: Vector2i = st.get("footprint", Vector2i.ONE)
		station.position = Vector2(st.cell * 16) + Vector2(fp.x * 8, fp.y * 16)
		station.activated.connect(_on_station_activated)
		root.get_node("World").add_child(station)
	for route: Array in ROUTES.connections.get(id, []):
		var sign := Portal.new()
		sign.name = "Route_" + String(route[1])
		sign.target = StringName(route[1])
		sign.arrival = StringName(route[2])
		sign.destination_name = region_name(StringName(route[1]))
		sign.position = _gate_position(id, StringName(route[0]))
		sign.requested.connect(request_travel)
		root.get_node("World").add_child(sign)
	_refresh_region(target)


func _unload_external_except(keep: StringName) -> void:
	if _loaded_external == &"" or _loaded_external == keep:
		return
	var old_id: String = String(_loaded_external)
	_loaded_external = &""
	var old_root: Node = _roots.get(old_id)
	_roots.erase(old_id)
	_sprites.erase(old_id)
	_loot_nodes.erase(old_id)
	if is_instance_valid(old_root):
		if old_root.get_parent() != null:
			old_root.get_parent().remove_child(old_root)
		old_root.queue_free()


func _switch_to(target: StringName, local_position: Vector2) -> void:
	player.cancel_action()
	_interaction.clear_lock()
	if target != &"home":
		_ensure_region_loaded(target)
	var dest_root := _roots[String(target)] as Node2D
	dest_root.visible = true
	dest_root.process_mode = Node.PROCESS_MODE_INHERIT
	player.reparent(dest_root.get_node("World"), false)
	player.global_position = local_position if target == &"home" else dest_root.global_position + local_position
	player.visible = true
	player.interaction = _field if target == &"home" else _interaction

	# 隐藏非活跃场景并释放不再使用的外部 .tscn 节点
	_farm.visible = target == &"home"
	_farm.process_mode = Node.PROCESS_MODE_INHERIT if target == &"home" else Node.PROCESS_MODE_DISABLED
	_unload_external_except(target)
	_loaded_external = &"" if target == &"home" else target
	active_region = target

	_camera.global_position = player.global_position
	_camera.set_world_bounds(Rect2(Vector2.ZERO, Vector2(640, 480)) if target == &"home" else Rect2(dest_root.global_position, Vector2(_profiles[String(target)].map_size * 16)))
	_camera.reset_smoothing()
	_update_name()
	region_changed.emit(target)


func home_save_position() -> Vector2:
	return _house.save_position() if active_region == &"home" else _home_return


func begin_day(day: int) -> void:
	ledger.begin_day(day, _can_regrow)
	activities.begin_day(day)


func _can_regrow(region: StringName, id: String) -> bool:
	if region != active_region:
		return true
	var area_sprites: Dictionary = _sprites.get(String(region), {})
	var node: Sprite2D = area_sprites.get(id)
	return node != null and player.global_position.distance_to(node.global_position) > 36.0


func resource_at(cell: Vector2i) -> String:
	if active_region == &"home":
		return ""
	var area_sprites: Dictionary = _sprites.get(String(active_region), {})
	for id: String in area_sprites:
		var state: Dictionary = ledger.object(active_region, id)
		if state.is_empty() or int(state.hits) <= 0:
			continue
		var node: Sprite2D = area_sprites[id]
		var definition: Resource = node.get_meta(&"resource_definition")
		var start := Vector2i(int(state.cell[0]), int(state.cell[1]))
		if Rect2i(start, definition.footprint).has_point(cell) and player.global_position.distance_to(node.global_position) <= 48.0:
			return id
	return ""


func nearby_drop() -> String:
	if active_region == &"home":
		return ""
	var closest: String = ""
	var distance: float = 27.0
	for id: String in ledger.regions[String(active_region)].drops:
		var drop: Dictionary = ledger.regions[String(active_region)].drops[id]
		var point: Vector2 = region_origin() + Vector2(int(drop.cell[0]) * 16 + 8, int(drop.cell[1]) * 16 + 14)
		var delta: float = player.global_position.distance_to(point)
		if delta < distance:
			distance = delta
			closest = id
	return closest


func _refresh_region(region: StringName) -> void:
	var key: String = String(region)
	if not _sprites.has(key) or not _loot_nodes.has(key):
		return
	for id: String in _sprites[key]:
		var node := _sprites[key][id] as Sprite2D
		var alive: bool = int(ledger.object(region, id).hits) > 0
		node.visible = alive
		var body: Node = node.get_node_or_null("FootCollision")
		if body != null:
			for shape: Node in body.get_children():
				shape.set_deferred("disabled", not alive)
	var layer: Node2D = _loot_nodes[key]
	for child: Node in layer.get_children():
		layer.remove_child(child)
		child.queue_free()
	for id: String in ledger.regions[key].drops:
		var drop: Dictionary = ledger.regions[key].drops[id]
		var definition: ItemData = _inventory.definition(StringName(drop.item))
		if definition == null:
			continue
		var sprite := Sprite2D.new()
		sprite.name = "Drop"
		sprite.texture = definition.icon
		sprite.scale = Vector2.ONE * (16.0 / maxf(definition.icon.get_width(), definition.icon.get_height()))
		sprite.position = Vector2(int(drop.cell[0]) * 16 + 8, int(drop.cell[1]) * 16 + 14)
		sprite.offset = Vector2(0, -definition.icon.get_height() / 2.0)
		sprite.set_meta(&"drop_id", id)
		layer.add_child(sprite)


func begin_tool_action(tool: StringName, cell: Vector2i) -> void:
	if active_region == &"home": _field.begin_tool_action(tool, cell)
	else: _interaction.lock_target(tool, cell)


func commit_tool_action(tool: StringName, cell: Vector2i) -> void:
	if active_region == &"home": _field.commit_tool_action(tool, cell)
	else: _interaction.commit(tool, cell)


func _harvest_feedback(region: StringName, id: String, finished: bool) -> void:
	var state: Dictionary = ledger.object(region, id)
	var tool: String = String(ledger.rules[state.kind].tool)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"chop" if tool == "axe" else (&"mine" if tool == "stone_pickaxe" else &"harvest"))
	if finished:
		_message("资源已掉落 · 靠近按 [F] 拾取")


func _message(text: String) -> void:
	_host.get_node("UI/Toast").show_message(text)


func _update_name() -> void:
	if _map_button != null:
		_map_button.text = "当前：%s  |  [M] 世界地图" % region_name(active_region)


func _gate_position(id: String, side: StringName) -> Vector2:
	var profile: Resource = _profiles[id]
	var size: Vector2i = profile.map_size
	if side in [&"west", &"east"]:
		var x: int = 2 if side == &"west" else size.x - 3
		var y: int = Layout._road_y(profile.layout, x, size)
		return Vector2(x * 16 + 8, y * 16 + 8)
	var y: int = 2 if side == &"north" else size.y - 3
	var candidates: Array[int] = []
	for x: int in range(size.x / 2 - 7, size.x / 2 + 8):
		if Layout.is_route(Vector2i(x, y), size, profile.layout): candidates.append(x)
	var x: int = candidates[candidates.size() / 2] if not candidates.is_empty() else size.x / 2
	return Vector2(x * 16 + 8, y * 16 + 8)


func _inward(side: StringName) -> Vector2:
	match side:
		&"east": return Vector2.LEFT
		&"north": return Vector2.DOWN
		&"south": return Vector2.UP
	return Vector2.RIGHT


func to_dict() -> Dictionary:
	var point: Vector2 = _house.save_position() if active_region == &"home" else player.global_position - region_origin()
	return {"schema": 1, "current": String(active_region), "position": [point.x, point.y], "home_return": [_home_return.x, _home_return.y], "resources": ledger.to_dict(), "activities": activities.to_dict()}


func from_dict(data: Dictionary) -> void:
	if data.has("schema") and ((not data.schema is int and not data.schema is float) or float(data.schema) != 1.0): data = {}
	var home: Vector2 = _point([player.global_position.x, player.global_position.y], _home_return, Vector2(640, 480))
	if _house.is_inside():
		_house.exit_house()
	ledger.from_dict(data.get("resources", {}) if data.get("resources", {}) is Dictionary else {}, int(_clock.day))
	activities.from_dict(data.get("activities", {}) if data.get("activities", {}) is Dictionary else {}, int(_clock.day))
	var target: StringName = &"home"
	if data.get("current") is String and known_region(StringName(data.current)):
		target = StringName(data.current)
	_home_return = _point(data.get("home_return"), HOME_RETURN_DEFAULT, Vector2(640, 480))
	var point: Vector2 = _point(data.get("position"), home if target == &"home" else _gate_position(String(target), &"west") + Vector2(24, 0), Vector2(640, 480) if target == &"home" else Vector2(_profiles[String(target)].map_size * 16))
	if target != &"home":
		_ensure_region_loaded(target)
		_refresh_region(target)
		var cell := Vector2i((point / 16).floor())
		var ground: TileMapLayer = _roots[String(target)].get_node("Ground")
		var base: int = ground.get_cell_atlas_coords(cell).y * 4 + ground.get_cell_atlas_coords(cell).x
		if ground.get_cell_source_id(cell) == 1: base = (ground.get_cell_atlas_coords(cell).y * 64 + ground.get_cell_atlas_coords(cell).x) / 256
		if Layout.is_water(base): point = _gate_position(String(target), &"west") + Vector2(24, 0)
		for id: String in _sprites[String(target)]:
			var node := _sprites[String(target)][id] as Sprite2D
			var definition: Resource = node.get_meta(&"resource_definition")
			if not definition.blocks_movement or int(ledger.object(target, id).hits) <= 0: continue
			var obstacle := Rect2(node.position - Vector2(definition.footprint.x * 7, 8), Vector2(definition.footprint.x * 14, 12))
			if obstacle.grow(4).has_point(point): point = _gate_position(String(target), &"west") + Vector2(24, 0)
	_switch_to(target, point)


func _point(value: Variant, fallback: Vector2, bounds: Vector2) -> Vector2:
	if not value is Array or value.size() != 2: return fallback
	if (not value[0] is int and not value[0] is float) or (not value[1] is int and not value[1] is float): return fallback
	if not is_finite(float(value[0])) or not is_finite(float(value[1])): return fallback
	var point := Vector2(float(value[0]), float(value[1]))
	if point.x < 0 or point.y < 0 or point.x > bounds.x or point.y > bounds.y: return fallback
	return point.clamp(Vector2(8, 8), bounds - Vector2(8, 8))


func _exit_tree() -> void:
	if ledger.changed.is_connected(_refresh_region): ledger.changed.disconnect(_refresh_region)
	if activities.feedback.is_connected(_message): activities.feedback.disconnect(_message)
	harvest.clear()
	if is_instance_valid(_interaction): _interaction.manager = null
