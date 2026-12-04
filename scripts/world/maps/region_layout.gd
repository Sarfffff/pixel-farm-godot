extends RefCounted
## 所有预览与正式区域共用确定性地形、人文地标、交互站点和生态资源布局；画面、占地与检查同源。

const TILE: int = 16
const TERRAIN_IDS: Array[String] = [
	"spring_grass", "grass_variant", "meadow_grass", "forest_floor",
	"bare_dirt", "fertile_dirt", "earth_path", "cobblestone",
	"sand", "sand_variant", "quarry_gravel", "slate_gravel",
	"shallow_water", "deep_water", "marsh_ground", "moist_earth"
]
const REGION_IDS: Array[String] = [
	"farm", "village", "bazaar", "countryside", "orchard_ranch", "harbor_town",
	"forest", "deep_woods", "wetland", "quarry", "highland", "beach", "meadow", "tidepool"
]
const NEIGHBORS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const RESOURCE_ROOT: String = "res://data/ground_resources/"
const PROP_ROOT: String = "res://assets/packs/world_regions_v1/props/"
const STRUCT_ROOT: String = "res://assets/packs/presentation_v3/structures/"
const OBJ_ROOT: String = "res://assets/packs/presentation_v3/objects/"


static func create(profile: Resource) -> Dictionary:
	var ground: Dictionary = {}
	var occupied: Dictionary = {}
	var solid_occupied: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = profile.seed_value
	for y: int in profile.map_size.y:
		for x: int in profile.map_size.x:
			ground[Vector2i(x, y)] = surface(profile.layout, Vector2i(x, y), profile.map_size, rng)

	var stations: Array[Dictionary] = []
	var props: Array[Dictionary] = _build_props(profile.layout, ground, occupied, solid_occupied, stations, profile.map_size)
	var resources: Array[Dictionary] = []
	var definitions: Dictionary = {}
	for id: String in profile.resource_weights:
		definitions[id] = load(RESOURCE_ROOT + id + ".tres")

	# 1) 人文规划类区域按整齐行列/对称园林落位；自然区先勾勒边缘林带
	if profile.layout == &"orchard_ranch":
		_place_orchard_grid(profile, ground, occupied, solid_occupied, resources, definitions, rng)
	elif profile.layout == &"countryside":
		_place_countryside_rows(profile, ground, occupied, solid_occupied, resources, definitions, rng)
	elif profile.layout in [&"bazaar", &"village"]:
		_place_park_border(profile, ground, occupied, solid_occupied, resources, definitions, rng)
	elif profile.layout in [&"forest", &"deep_woods", &"meadow", &"wetland"]:
		_place_perimeter_trees(profile, ground, occupied, solid_occupied, resources, definitions, rng)
		if profile.layout == &"meadow":
			for spot: Vector2i in [Vector2i(9, 11), Vector2i(11, 11), Vector2i(14, 11), Vector2i(10, 21), Vector2i(13, 22)]:
				if definitions.has("pink_flower"): _try_place_at("pink_flower", spot, profile, ground, occupied, solid_occupied, resources, definitions)
			for spot: Vector2i in [Vector2i(8, 12), Vector2i(12, 12), Vector2i(15, 10), Vector2i(11, 23), Vector2i(14, 21)]:
				if definitions.has("yellow_flower"): _try_place_at("yellow_flower", spot, profile, ground, occupied, solid_occupied, resources, definitions)

	# 2) 确保每种规划资源至少出现一次
	for id: String in definitions:
		if _count_kind(resources, id) == 0:
			_place_logical(id, profile, ground, occupied, solid_occupied, resources, definitions, rng)

	# 3) 按权重补充剩余数量，优先林下伴生与同色聚簇
	var attempts: int = 0
	while resources.size() < profile.resource_count and attempts < profile.resource_count * 50:
		attempts += 1
		var id: String = _weighted(profile.resource_weights, rng)
		_place_logical(id, profile, ground, occupied, solid_occupied, resources, definitions, rng)

	return {
		"ground": ground,
		"props": props,
		"stations": stations,
		"resources": resources,
		"occupied": occupied,
		"spawn": Vector2i(4, _road_y(profile.layout, 4, profile.map_size)),
	}


static func is_route(cell: Vector2i, size: Vector2i, kind: StringName = &"farm") -> bool:
	var horizontal: bool = absi(cell.y - _road_y(kind, cell.x, size)) <= 1
	if kind == &"beach" and cell.x > 31: horizontal = false
	if kind == &"tidepool" and cell.x > 33: horizontal = false
	if kind == &"harbor_town" and cell.x > 43: horizontal = false
	var vertical_x: int = size.x / 2
	if kind == &"forest": vertical_x += roundi(sin(float(cell.y) * 0.22) * 3.0)
	elif kind == &"deep_woods": vertical_x += roundi(sin(float(cell.y) * 0.20) * 2.0)
	elif kind == &"wetland": vertical_x = 20 + roundi(sin(float(cell.y) * 0.24) * 2.0)
	elif kind == &"harbor_town": vertical_x = 18
	return horizontal or absi(cell.x - vertical_x) <= 1


static func _road_y(kind: StringName, x: int, size: Vector2i) -> int:
	if kind == &"forest": return size.y / 2 + roundi(sin(float(x) * 0.18) * 2.0)
	if kind == &"deep_woods": return size.y / 2 + roundi(sin(float(x) * 0.16) * 2.0)
	if kind == &"wetland": return size.y / 2 + roundi(sin(float(x) * 0.15))
	if kind == &"quarry": return size.y / 2 + (2 if x > 28 else 0)
	if kind == &"highland": return size.y / 2 + (-2 if x > 26 else 0)
	return size.y / 2


static func is_water(terrain: int) -> bool:
	return terrain in [12, 13]


static func surface(kind: StringName, cell: Vector2i, size: Vector2i, rng: RandomNumberGenerator) -> int:
	var x: int = cell.x
	var y: int = cell.y
	var tile: int = 0 if rng.randf() < 0.82 else 1
	match kind:
		&"farm":
			if pow(float(x - 24) / 18.0, 2) + pow(float(y - 16) / 12.0, 2) < 1.0:
				tile = 4
		&"village":
			tile = 2
			if Rect2i(14, 8, 20, 17).has_point(cell): tile = 7
			if (x in range(6, 13) or x in range(35, 42)) and (y in range(5, 12) or y in range(21, 28)): tile = 6
		&"bazaar":
			tile = 2
			if Rect2i(10, 6, 28, 20).has_point(cell): tile = 7
			if (x in range(11, 21) or x in range(27, 37)) and (y in range(9, 13) or y in range(19, 23)): tile = 6
		&"countryside":
			tile = 2 if (x + y) % 7 == 0 else 0
			if Rect2i(6, 4, 14, 9).has_point(cell) or Rect2i(27, 4, 8, 9).has_point(cell): tile = 5
			elif Rect2i(6, 20, 14, 8).has_point(cell): tile = 4
			elif Rect2i(27, 20, 8, 8).has_point(cell): tile = 5
			if absi(x - 38) <= 1 and y >= 2 and y <= 29: tile = 12
		&"orchard_ranch":
			tile = 0 if y < 16 else 2
			if y in range(4, 13) and x in range(6, 42) and x % 4 == 0 and y % 4 == 0:
				tile = 5
		&"harbor_town":
			tile = 2
			if x < 24:
				tile = 7 if Rect2i(4, 5, 19, 22).has_point(cell) else 2
			elif x < 34:
				tile = 8 if rng.randf() < 0.85 else 9
			else:
				tile = 12 if x < 39 else 13
		&"forest":
			tile = 0 if sin(float(x) * 0.18) + cos(float(y) * 0.27) > 1.3 else 3
		&"deep_woods":
			tile = 3
			var clearing: float = pow(float(x - 24) / 8.5, 2) + pow(float(y - 16) / 6.0, 2)
			if clearing < 1.0: tile = 2 if clearing > 0.45 else 5
			elif absi(x - 39) <= 1 and y in range(4, 28) and sin(float(y) * 0.35) > -0.7:
				tile = 12
		&"wetland":
			tile = 2 if x < 15 and sin(float(x) * 0.24) + cos(float(y) * 0.27) > 1.35 else 14
			var river: float = 34.0 + sin(float(y) * 0.28) * 3.0
			if absf(float(x) - river) < 4.0: tile = 12 if absf(float(x) - river) > 2.0 else 13
		&"quarry":
			tile = 10
			if (x - 12) * (x - 12) + (y - 10) * (y - 10) < 52 or (x - 37) * (x - 37) + (y - 25) * (y - 25) < 62: tile = 11
		&"highland":
			tile = 10
			if (x - 11) * (x - 11) + (y - 8) * (y - 8) < 44 or (x - 36) * (x - 36) + (y - 9) * (y - 9) < 48 or (x - 27) * (x - 27) + (y - 24) * (y - 24) < 56:
				tile = 11
		&"beach":
			tile = 8 if rng.randf() < 0.82 else 9
			var coast: float = 36.0 + sin(float(y) * 0.23) * 2.5
			if float(x) > coast: tile = 12 if float(x) < coast + 3.0 else 13
		&"meadow":
			tile = 2 if rng.randf() < 0.78 else 0
			if y < 6 or y > 26: tile = 0
		&"tidepool":
			tile = 8 if rng.randf() < 0.82 else 9
			if x in range(18, 33):
				tile = 14 if (x + y) % 3 != 0 else 15
			var tide: float = 33.0 + sin(float(y) * 0.26) * 2.5
			if float(x) > tide: tile = 12 if float(x) < tide + 3.5 else 13

	if is_route(cell, size, kind):
		if kind in [&"village", &"bazaar"]: return 7
		if kind == &"harbor_town": return 7 if x < 34 else 6
		if kind == &"beach": return 6
		if is_water(tile): return 7
		return 6
	return tile


static func _build_props(kind: StringName, ground: Dictionary, occupied: Dictionary, solid_occupied: Dictionary, stations: Array[Dictionary], size: Vector2i) -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	match kind:
		&"farm":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wagon.png", Vector2i(13, 12), Vector2i(3, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "scarecrow.png", Vector2i(31, 11), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "hay_bale.png", Vector2i(17, 13), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "hay_bale.png", Vector2i(18, 13), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_pile.png", Vector2i(11, 20), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "shipping_bin.png", Vector2i(19, 19), Vector2i(2, 1), true, 1.0, false, false, &"shipping_bin", "荒地出货箱")
		&"village":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fountain.png", Vector2i(27, 9), Vector2i(3, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "notice_board.png", Vector2i(20, 9), Vector2i(2, 1), true, 1.0, false, false, &"bazaar_orders", "村庄委托板")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "market_stall_green.png", Vector2i(15, 11), Vector2i(3, 2), true, 1.0, false, false, &"bazaar_shop", "村庄货摊")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "shipping_bin.png", Vector2i(16, 20), Vector2i(2, 1), true, 1.0, false, false, &"shipping_bin", "村庄出货箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "well.png", Vector2i(30, 20), Vector2i(2, 2), true)
			for p: Vector2i in [Vector2i(19, 13), Vector2i(28, 13), Vector2i(19, 19), Vector2i(28, 19)]:
				_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", p, Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "bench.png", Vector2i(27, 12), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "flower_box.png", Vector2i(15, 9), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "flower_box.png", Vector2i(31, 9), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "banner_post.png", Vector2i(21, 13), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "banner_post.png", Vector2i(27, 19), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "barrel_cluster.png", Vector2i(20, 21), Vector2i(2, 1), true)
		&"bazaar":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, STRUCT_ROOT + "general_store.png", Vector2i(11, 5), Vector2i(4, 3), true, 0.78)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, STRUCT_ROOT + "community_center.png", Vector2i(33, 5), Vector2i(4, 3), true, 0.78)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fountain.png", Vector2i(27, 7), Vector2i(3, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "notice_board.png", Vector2i(19, 6), Vector2i(2, 1), true, 1.0, false, false, &"bazaar_orders", "集市委托栏")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "market_stall_red.png", Vector2i(11, 10), Vector2i(3, 2), true, 1.0, false, false, &"bazaar_shop", "杂货货摊")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "market_stall_green.png", Vector2i(16, 10), Vector2i(3, 2), true, 1.0, false, false, &"bazaar_shop", "鲜果菜摊")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "market_stall_blue.png", Vector2i(31, 10), Vector2i(3, 2), true, 1.0, false, false, &"bazaar_shop", "海产货摊")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "market_stall_blue.png", Vector2i(11, 20), Vector2i(3, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "market_stall_red.png", Vector2i(16, 20), Vector2i(3, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "market_stall_green.png", Vector2i(28, 20), Vector2i(3, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "shipping_bin.png", Vector2i(20, 23), Vector2i(2, 1), true, 1.0, false, false, &"shipping_bin", "集市出货箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "well.png", Vector2i(34, 20), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wagon.png", Vector2i(28, 23), Vector2i(3, 2), true)
			for lp: Vector2i in [Vector2i(10, 14), Vector2i(21, 14), Vector2i(27, 14), Vector2i(37, 14), Vector2i(10, 18), Vector2i(21, 18), Vector2i(27, 18), Vector2i(37, 18)]:
				_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", lp, Vector2i.ONE, true)
			for bp: Vector2i in [Vector2i(20, 11), Vector2i(27, 11), Vector2i(13, 24), Vector2i(33, 24)]:
				_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "bench.png", bp, Vector2i(2, 1), true)
			for fb: Vector2i in [Vector2i(15, 7), Vector2i(31, 7), Vector2i(11, 24), Vector2i(35, 24)]:
				_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "flower_box.png", fb, Vector2i(2, 1), true)
			for bn: Vector2i in [Vector2i(22, 13), Vector2i(26, 13), Vector2i(22, 19), Vector2i(26, 19)]:
				_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "banner_post.png", bn, Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "barrel_cluster.png", Vector2i(35, 11), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "barrel_cluster.png", Vector2i(19, 20), Vector2i(2, 1), true)
		&"countryside":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, STRUCT_ROOT + "farmhouse.png", Vector2i(7, 19), Vector2i(4, 3), true, 0.78)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "windmill.png", Vector2i(28, 19), Vector2i(4, 3), true, 0.85)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "well.png", Vector2i(13, 20), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wagon.png", Vector2i(16, 23), Vector2i(3, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "shipping_bin.png", Vector2i(17, 19), Vector2i(2, 1), true, 1.0, false, false, &"shipping_bin", "农庄出货箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, OBJ_ROOT + "preserves_idle.png", Vector2i(11, 22), Vector2i.ONE, true, 0.85)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_pile.png", Vector2i(7, 24), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "hay_bale.png", Vector2i(11, 25), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "hay_bale.png", Vector2i(12, 25), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "barrel_cluster.png", Vector2i(14, 25), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "scarecrow.png", Vector2i(12, 7), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "scarecrow.png", Vector2i(30, 7), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(35, 14), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(40, 14), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "bench.png", Vector2i(20, 14), Vector2i(2, 1), true)
			_add_fence_box(props, occupied, solid_occupied, stations, size, kind, Rect2i(5, 3, 16, 11))
			_add_fence_box(props, occupied, solid_occupied, stations, size, kind, Rect2i(26, 3, 10, 11))
		&"orchard_ranch":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, STRUCT_ROOT + "chicken_coop.png", Vector2i(7, 20), Vector2i(3, 2), true, 0.8)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "windmill.png", Vector2i(37, 20), Vector2i(4, 3), true, 0.85)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "water_trough.png", Vector2i(12, 21), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "water_trough.png", Vector2i(28, 21), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "hay_bale.png", Vector2i(16, 21), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "hay_bale.png", Vector2i(17, 21), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "hay_bale.png", Vector2i(16, 22), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_pile.png", Vector2i(7, 25), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "well.png", Vector2i(32, 21), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wagon.png", Vector2i(7, 13), Vector2i(3, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "beehive.png", Vector2i(14, 13), Vector2i.ONE, true, 1.0, false, false, &"beehive", "果园蜂箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "beehive.png", Vector2i(33, 13), Vector2i.ONE, true, 1.0, false, false, &"beehive", "林缘蜂箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "shipping_bin.png", Vector2i(20, 13), Vector2i(2, 1), true, 1.0, false, false, &"shipping_bin", "果园出货箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(22, 14), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(26, 14), Vector2i.ONE, true)
			_add_fence_box(props, occupied, solid_occupied, stations, size, kind, Rect2i(5, 19, 17, 10))
			_add_fence_box(props, occupied, solid_occupied, stations, size, kind, Rect2i(26, 19, 17, 10))
		&"harbor_town":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lighthouse.png", Vector2i(27, 4), Vector2i(3, 3), true, 0.85)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, STRUCT_ROOT + "general_store.png", Vector2i(6, 6), Vector2i(4, 3), true, 0.78)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "market_stall_blue.png", Vector2i(12, 10), Vector2i(3, 2), true, 1.0, false, false, &"bazaar_shop", "渔港海产摊")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "notice_board.png", Vector2i(12, 7), Vector2i(2, 1), true, 1.0, false, false, &"bazaar_orders", "码头告示板")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "shipping_bin.png", Vector2i(20, 12), Vector2i(2, 1), true, 1.0, false, false, &"shipping_bin", "码头出货箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "net_rack.png", Vector2i(25, 11), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "net_rack.png", Vector2i(25, 20), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "barrel_cluster.png", Vector2i(6, 12), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "barrel_cluster.png", Vector2i(20, 20), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "bench.png", Vector2i(11, 20), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "flower_box.png", Vector2i(7, 20), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(16, 14), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(22, 14), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(33, 14), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "banner_post.png", Vector2i(33, 18), Vector2i.ONE, true)
			for py: int in range(15, 18):
				for px: int in range(34, 44):
					_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wooden_dock.png", Vector2i(px, py), Vector2i.ONE, false, 1.0, true, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "dock_post.png", Vector2i(35, 14), Vector2i.ONE, true, 1.0, false, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "dock_post.png", Vector2i(42, 14), Vector2i.ONE, true, 1.0, false, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fishing_sign.png", Vector2i(41, 18), Vector2i.ONE, true, 1.0, false, true, &"fishing_spot", "栈桥海钓点")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fishing_boat.png", Vector2i(37, 10), Vector2i(3, 2), false, 1.0, false, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fishing_boat.png", Vector2i(37, 21), Vector2i(3, 2), false, 1.0, false, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "tide_rock.png", Vector2i(30, 8), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "tide_rock.png", Vector2i(29, 25), Vector2i(2, 2), true)
		&"forest":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "campfire.png", Vector2i(18, 12), Vector2i(2, 1), true, 1.0, false, false, &"campfire", "林间营火")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_pile.png", Vector2i(15, 12), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "bench.png", Vector2i(18, 10), Vector2i(2, 1), true)
		&"deep_woods":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "forest_shrine.png", Vector2i(30, 10), Vector2i(2, 2), true, 1.0, false, false, &"forest_shrine", "古林神龛")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "campfire.png", Vector2i(18, 12), Vector2i(2, 1), true, 1.0, false, false, &"campfire", "古林营火")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_pile.png", Vector2i(15, 12), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(29, 12), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(33, 12), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "bench.png", Vector2i(18, 19), Vector2i(2, 1), true)
		&"wetland":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fishing_sign.png", Vector2i(29, 13), Vector2i.ONE, true, 1.0, false, false, &"fishing_spot", "河岸垂钓点")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "campfire.png", Vector2i(15, 12), Vector2i(2, 1), true, 1.0, false, false, &"campfire", "河畔营火")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "net_rack.png", Vector2i(26, 19), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fishing_boat.png", Vector2i(33, 9), Vector2i(3, 2), false, 1.0, false, true)
		&"quarry":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "ore_furnace.png", Vector2i(19, 11), Vector2i(2, 2), true, 1.0, false, false, &"ore_furnace", "矿区熔炉")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "mine_cart.png", Vector2i(15, 11), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "mine_cart.png", Vector2i(31, 21), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "campfire.png", Vector2i(20, 20), Vector2i(2, 1), true, 1.0, false, false, &"campfire", "矿工营火")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "barrel_cluster.png", Vector2i(17, 20), Vector2i(2, 1), true)
		&"highland":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "ore_furnace.png", Vector2i(19, 11), Vector2i(2, 2), true, 1.0, false, false, &"ore_furnace", "高地熔炉")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "ore_furnace.png", Vector2i(31, 18), Vector2i(2, 2), true, 1.0, false, false, &"ore_furnace", "东坡熔炉")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "mine_cart.png", Vector2i(14, 11), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "mine_cart.png", Vector2i(34, 11), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "campfire.png", Vector2i(18, 20), Vector2i(2, 1), true, 1.0, false, false, &"campfire", "高地营火")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_pile.png", Vector2i(15, 20), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "barrel_cluster.png", Vector2i(28, 19), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(22, 14), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(26, 12), Vector2i.ONE, true)
		&"beach":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fishing_sign.png", Vector2i(32, 13), Vector2i.ONE, true, 1.0, false, false, &"fishing_spot", "海滩钓点")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "campfire.png", Vector2i(17, 12), Vector2i(2, 1), true, 1.0, false, false, &"campfire", "沙滩营火")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "net_rack.png", Vector2i(19, 20), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fishing_boat.png", Vector2i(38, 11), Vector2i(3, 2), false, 1.0, false, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "tide_rock.png", Vector2i(31, 23), Vector2i(2, 2), true)
		&"meadow":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "beehive.png", Vector2i(10, 9), Vector2i.ONE, true, 1.0, false, false, &"beehive", "花海蜂箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "beehive.png", Vector2i(13, 9), Vector2i.ONE, true, 1.0, false, false, &"beehive", "北坡蜂箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "beehive.png", Vector2i(34, 21), Vector2i.ONE, true, 1.0, false, false, &"beehive", "南甸蜂箱")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "picnic_blanket.png", Vector2i(31, 9), Vector2i(3, 2), false, 1.0, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "well.png", Vector2i(28, 11), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "bench.png", Vector2i(19, 13), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "bench.png", Vector2i(27, 19), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "flower_box.png", Vector2i(20, 19), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(22, 14), Vector2i.ONE, true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "lamp_post.png", Vector2i(26, 18), Vector2i.ONE, true)
		&"tidepool":
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fishing_sign.png", Vector2i(31, 13), Vector2i.ONE, true, 1.0, false, false, &"fishing_spot", "潮汐湾钓点")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "campfire.png", Vector2i(14, 19), Vector2i(2, 1), true, 1.0, false, false, &"campfire", "礁滩营火")
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "fishing_boat.png", Vector2i(9, 8), Vector2i(3, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "net_rack.png", Vector2i(12, 23), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "barrel_cluster.png", Vector2i(17, 19), Vector2i(2, 1), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "tide_rock.png", Vector2i(26, 7), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "tide_rock.png", Vector2i(29, 22), Vector2i(2, 2), true)
			_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "tide_rock.png", Vector2i(23, 26), Vector2i(2, 2), true)
	var _unused = ground
	return props


static func _add_fence_box(props: Array[Dictionary], occupied: Dictionary, solid_occupied: Dictionary, stations: Array[Dictionary], size: Vector2i, kind: StringName, rect: Rect2i) -> void:
	for x: int in range(rect.position.x, rect.end.x):
		if absi(x - rect.position.x - rect.size.x / 2) <= 1: continue
		_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_fence_h.png", Vector2i(x, rect.position.y), Vector2i.ONE, true)
		_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_fence_h.png", Vector2i(x, rect.end.y - 1), Vector2i.ONE, true)
	for y: int in range(rect.position.y + 1, rect.end.y - 1):
		if absi(y - rect.position.y - rect.size.y / 2) <= 1: continue
		_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_fence_v.png", Vector2i(rect.position.x, y), Vector2i.ONE, true)
		_add_prop(props, occupied, solid_occupied, stations, size, kind, PROP_ROOT + "wood_fence_v.png", Vector2i(rect.end.x - 1, y), Vector2i.ONE, true)


static func _add_prop(props: Array[Dictionary], occupied: Dictionary, solid_occupied: Dictionary, stations: Array[Dictionary], size: Vector2i, kind: StringName, texture_path: String, cell: Vector2i, footprint: Vector2i, blocks: bool, scale_val: float = 1.0, z_below: bool = false, allow_water: bool = false, station_kind: StringName = &"", station_title: String = "") -> void:
	if cell.x < 1 or cell.y < 1 or cell.x + footprint.x >= size.x or cell.y + footprint.y >= size.y:
		return
	if blocks and not allow_water:
		for y: int in range(cell.y, cell.y + footprint.y):
			for x: int in range(cell.x, cell.x + footprint.x):
				var test := Vector2i(x, y)
				if is_route(test, size, kind) or occupied.has(test):
					return
	for y: int in range(cell.y, cell.y + footprint.y):
		for x: int in range(cell.x, cell.x + footprint.x):
			var c := Vector2i(x, y)
			if blocks:
				occupied[c] = true
				solid_occupied[c] = true
			elif not z_below:
				occupied[c] = true
	props.append({
		"texture": texture_path,
		"cell": cell,
		"footprint": footprint,
		"blocks": blocks,
		"scale": scale_val,
		"z_below": z_below,
	})
	if station_kind != &"":
		stations.append({
			"id": "%s_%s_%d_%d" % [kind, station_kind, cell.x, cell.y],
			"kind": String(station_kind),
			"title": station_title,
			"cell": cell,
			"footprint": footprint,
		})


static func _place_orchard_grid(profile: Resource, ground: Dictionary, occupied: Dictionary, solid_occupied: Dictionary, entries: Array[Dictionary], definitions: Dictionary, rng: RandomNumberGenerator) -> void:
	# 北半区规整果树阵 + 三色浆果行列
	for y: int in [3, 7, 11]:
		for x: int in range(5, 43, 4):
			if entries.size() >= profile.resource_count - 18: break
			var kind: String = "oak_tree" if (x + y) % 8 == 0 else ("raspberry_bush" if x % 8 == 1 else ("gooseberry_bush" if y == 7 else "berry_bush"))
			if definitions.has(kind):
				_try_place_at(kind, Vector2i(x, y), profile, ground, occupied, solid_occupied, entries, definitions)
	# 南半区围栏牧场成片丰茂牧草
	for _i: int in 40:
		if entries.size() >= profile.resource_count: return
		var rx: int = rng.randi_range(6, 41)
		var ry: int = rng.randi_range(20, 27)
		if definitions.has("pasture_grass"):
			_try_place_at("pasture_grass", Vector2i(rx, ry), profile, ground, occupied, solid_occupied, entries, definitions)


static func _place_countryside_rows(profile: Resource, ground: Dictionary, occupied: Dictionary, solid_occupied: Dictionary, entries: Array[Dictionary], definitions: Dictionary, _rng: RandomNumberGenerator) -> void:
	# 北侧与南侧农田内按密行种植根菜与牧草
	for y: int in [5, 7, 9, 11]:
		for x: int in range(7, 19, 2):
			if definitions.has("wild_root"):
				_try_place_at("wild_root", Vector2i(x, y), profile, ground, occupied, solid_occupied, entries, definitions)
		for x: int in range(28, 35, 2):
			if definitions.has("pasture_grass"):
				_try_place_at("pasture_grass", Vector2i(x, y), profile, ground, occupied, solid_occupied, entries, definitions)


static func _place_park_border(profile: Resource, ground: Dictionary, occupied: Dictionary, solid_occupied: Dictionary, entries: Array[Dictionary], definitions: Dictionary, _rng: RandomNumberGenerator) -> void:
	# 集市与村庄四周环绕整齐行道白桦树与密集花带
	var tree_spots: Array[Vector2i] = [
		Vector2i(4, 3), Vector2i(4, 9), Vector2i(4, 21), Vector2i(4, 26),
		Vector2i(42, 3), Vector2i(42, 9), Vector2i(42, 21), Vector2i(42, 26),
		Vector2i(14, 2), Vector2i(31, 2), Vector2i(14, 27), Vector2i(31, 27),
	]
	for spot: Vector2i in tree_spots:
		if entries.size() >= profile.resource_count - 12: break
		if definitions.has("birch_tree"):
			_try_place_at("birch_tree", spot, profile, ground, occupied, solid_occupied, entries, definitions)
	for x: int in [7, 8, 9, 38, 39, 40]:
		for y: int in [6, 8, 22, 24]:
			if entries.size() >= profile.resource_count: return
			var flower: String = "pink_flower" if (x + y) % 2 == 0 else "yellow_flower"
			if definitions.has(flower):
				_try_place_at(flower, Vector2i(x, y), profile, ground, occupied, solid_occupied, entries, definitions)


static func _place_perimeter_trees(profile: Resource, ground: Dictionary, occupied: Dictionary, solid_occupied: Dictionary, entries: Array[Dictionary], definitions: Dictionary, rng: RandomNumberGenerator) -> void:
	# 自然区外围勾勒浓密树林边框，消除空旷感
	var tree_kinds: Array[String] = []
	for tk: String in ["oak_tree", "pine_tree", "birch_tree", "willow_tree"]:
		if definitions.has(tk): tree_kinds.append(tk)
	if tree_kinds.is_empty(): return
	var spots: Array[Vector2i] = []
	for x: int in range(3, 44, 5):
		spots.append(Vector2i(x, 2))
		spots.append(Vector2i(x, 28))
	for y: int in range(6, 26, 5):
		spots.append(Vector2i(2, y))
		spots.append(Vector2i(43, y))
	var cap: int = mini(14, profile.resource_count / 4)
	var placed: int = 0
	for spot: Vector2i in spots:
		if placed >= cap: break
		var tk: String = tree_kinds[rng.randi_range(0, tree_kinds.size() - 1)]
		if _try_place_at(tk, spot, profile, ground, occupied, solid_occupied, entries, definitions):
			placed += 1


static func _place_logical(id: String, profile: Resource, ground: Dictionary, occupied: Dictionary, solid_occupied: Dictionary, entries: Array[Dictionary], definitions: Dictionary, rng: RandomNumberGenerator) -> void:
	var definition: Resource = definitions[id]
	if definition == null: return
	for attempt: int in 90:
		var cell := _pick_candidate_cell(id, profile, ground, entries, rng, attempt)
		if _try_place_at(id, cell, profile, ground, occupied, solid_occupied, entries, definitions):
			return


static func _pick_candidate_cell(id: String, profile: Resource, _ground: Dictionary, entries: Array[Dictionary], rng: RandomNumberGenerator, attempt: int) -> Vector2i:
	var w: int = profile.map_size.x - 4
	var h: int = profile.map_size.y - 4
	if attempt < 55 and id in ["red_mushroom", "brown_mushroom", "fern", "stump"]:
		var trees: Array[Vector2i] = []
		for e: Dictionary in entries:
			if e.kind in ["oak_tree", "pine_tree", "birch_tree", "willow_tree"]:
				trees.append(e.cell)
		if not trees.is_empty():
			var tree: Vector2i = trees[rng.randi_range(0, trees.size() - 1)]
			return Vector2i(clampi(tree.x + rng.randi_range(-3, 4), 2, w), clampi(tree.y + rng.randi_range(-2, 4), 2, h))

	if attempt < 50 and id in ["pink_flower", "yellow_flower", "pasture_grass", "copper_node", "iron_node", "coal_node", "reeds", "shell"]:
		var peers: Array[Vector2i] = []
		for e: Dictionary in entries:
			if e.kind == id: peers.append(e.cell)
		if not peers.is_empty():
			var anchor: Vector2i = peers[rng.randi_range(0, peers.size() - 1)]
			return Vector2i(clampi(anchor.x + rng.randi_range(-2, 2), 2, w), clampi(anchor.y + rng.randi_range(-2, 2), 2, h))

	if attempt < 50:
		var ax: int = 12 if rng.randf() < 0.5 else 36
		var ay: int = 8 if rng.randf() < 0.5 else 24
		return Vector2i(clampi(roundi(rng.randfn(ax, 5.5)), 2, w), clampi(roundi(rng.randfn(ay, 3.5)), 2, h))
	return Vector2i(rng.randi_range(2, w), rng.randi_range(2, h))


static func _try_place_at(id: String, cell: Vector2i, profile: Resource, ground: Dictionary, occupied: Dictionary, solid_occupied: Dictionary, entries: Array[Dictionary], definitions: Dictionary) -> bool:
	var definition: Resource = definitions[id]
	if definition == null: return false
	var footprint: Vector2i = definition.footprint
	if cell.x < 2 or cell.y < 2 or cell.x + footprint.x >= profile.map_size.x - 1 or cell.y + footprint.y >= profile.map_size.y - 1:
		return false
	var base_tile: int = int(ground.get(cell, 13))
	if not _terrain_allows(profile.id, id, cell, base_tile, ground):
		return false

	# 自身占位必须空闲、非水体、非主路
	for y: int in range(cell.y, cell.y + footprint.y):
		for x: int in range(cell.x, cell.x + footprint.x):
			var test := Vector2i(x, y)
			if is_route(test, profile.map_size, profile.layout) or is_water(int(ground.get(test, 13))) or occupied.has(test):
				return false
	# 实心物体周围 1 格不能贴着其他实心物体或主路（确保永远不封死通道且每个资源可接近）
	if definition.blocks_movement:
		for y: int in range(cell.y - 1, cell.y + footprint.y + 1):
			for x: int in range(cell.x - 1, cell.x + footprint.x + 1):
				var around := Vector2i(x, y)
				if is_route(around, profile.map_size, profile.layout) or is_water(int(ground.get(around, 13))) or solid_occupied.has(around):
					return false
	for y: int in range(cell.y, cell.y + footprint.y):
		for x: int in range(cell.x, cell.x + footprint.x):
			var c := Vector2i(x, y)
			occupied[c] = true
			if definition.blocks_movement:
				solid_occupied[c] = true
	entries.append({
		"id": "%s_%s_%d_%d" % [profile.id, id, cell.x, cell.y],
		"kind": id,
		"cell": cell,
		"definition": definition,
	})
	return true


static func _terrain_allows(region_id: StringName, id: String, cell: Vector2i, tile: int, ground: Dictionary) -> bool:
	if region_id in [&"bazaar", &"village", &"harbor_town"] and tile == 7:
		return false
	match id:
		"red_mushroom", "brown_mushroom", "fern":
			if not (tile in [3, 14, 5]): return false
		"copper_node", "iron_node", "coal_node":
			if tile != 11: return false
		"boulder", "field_rock":
			if not (tile in [10, 11, 4]): return false
		"pasture_grass", "pink_flower", "yellow_flower":
			if not (tile in [0, 1, 2]): return false
		"reeds", "willow_tree", "river_pebbles":
			if not _near_water(cell, ground, 5): return false
		"shell":
			if not (tile in [8, 9]) or not _near_water(cell, ground, 7): return false
		"wild_root":
			if not (tile in [2, 3, 5, 14]): return false
	if region_id == &"countryside" and id in ["twig", "branch_pile", "small_stone"] and tile == 5:
		return false
	if region_id == &"orchard_ranch" and id == "pasture_grass" and cell.y < 18:
		return false
	return true


static func _near_water(cell: Vector2i, ground: Dictionary, radius: int) -> bool:
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if is_water(int(ground.get(cell + Vector2i(dx, dy), 0))):
				return true
	return false


static func _count_kind(entries: Array[Dictionary], id: String) -> int:
	var count: int = 0
	for e: Dictionary in entries:
		if e.kind == id: count += 1
	return count


static func transition(ground: Dictionary, cell: Vector2i) -> Vector2i:
	var base: int = ground[cell]
	var counts: Dictionary = {}
	for direction: Vector2i in NEIGHBORS:
		var other: int = int(ground.get(cell + direction, base))
		if _family(base) != _family(other): counts[other] = int(counts.get(other, 0)) + 1
	if counts.is_empty(): return Vector2i(-1, 0)
	var neighbor: int = int(counts.keys()[0])
	for key: int in counts:
		if int(counts[key]) > int(counts[neighbor]): neighbor = key
	var mask: int = 0
	for index: int in NEIGHBORS.size():
		if _family(int(ground.get(cell + NEIGHBORS[index], base))) == _family(neighbor): mask |= 1 << index
	return Vector2i((base * 16 + neighbor) * 16 + mask, mask)


static func _family(tile: int) -> int:
	if tile in [0, 1, 2]: return 0
	if tile in [4, 5, 15]: return 4
	if tile in [8, 9]: return 8
	if tile in [12, 13]: return 12
	return tile


static func _weighted(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total: int = 0
	for value: Variant in weights.values(): total += int(value)
	var roll: int = rng.randi_range(1, maxi(1, total))
	for id: String in weights:
		roll -= int(weights[id])
		if roll <= 0: return id
	return String(weights.keys()[0])
