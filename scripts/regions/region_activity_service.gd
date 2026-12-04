extends RefCounted
## 区域专属玩法应用服务：纯领域逻辑与事务校验，不查 SceneTree 或 UI。
## 支持：集市商铺、订单公告、快捷出货、水域垂钓、营火休整、矿区熔炉、蜂箱采蜜、古林神龛。

signal feedback(text: String)
signal changed

var inventory: Inventory
var spend_stamina: Callable
var restore_stamina: Callable
var earn_coins: Callable
var advance_minutes: Callable
var current_day: Callable
var open_shop: Callable
var open_orders: Callable
var record_labor: Callable
var cost_of: Callable

var last_day: int = 1
## 每个站点当日已使用次数：{ station_id: int }
var daily_uses: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 20261203


func begin_day(day: int) -> void:
	if day <= last_day:
		return
	last_day = day
	daily_uses.clear()
	changed.emit()


func uses_today(station_id: String) -> int:
	return int(daily_uses.get(station_id, 0))


func hint_for(station_id: String, kind: StringName, title: String) -> String:
	match kind:
		&"bazaar_shop":
			return "[F] 打开%s" % title
		&"bazaar_orders":
			return "[F] 查看%s" % title
		&"shipping_bin":
			return "[F] %s · 快速出货" % title
		&"fishing_spot":
			var left: int = maxi(0, 6 - uses_today(station_id))
			return "[F] %s (剩余%d次)" % [title, left]
		&"campfire":
			return "[F] %s (今日已歇脚)" % title if uses_today(station_id) >= 1 else "[F] %s · 歇脚回30体力" % title
		&"ore_furnace":
			return "[F] %s · 冶炼铜/铁矿换金币" % title
		&"beehive":
			return "[F] %s (今日已采蜜)" % title if uses_today(station_id) >= 1 else "[F] %s · 采收花蜜" % title
		&"forest_shrine":
			return "[F] %s (今日已祈福)" % title if uses_today(station_id) >= 1 else "[F] %s · 献林产祈福" % title
	return "[F] 交互 %s" % title


func activate(station_id: String, kind: StringName, region_id: StringName, _meta: Dictionary = {}) -> bool:
	if current_day.is_valid():
		var today: int = int(current_day.call())
		if today > last_day:
			begin_day(today)
	match kind:
		&"bazaar_shop":
			if open_shop.is_valid():
				open_shop.call()
				return true
			feedback.emit("集市货摊暂未开门")
			return false
		&"bazaar_orders":
			if open_orders.is_valid():
				open_orders.call()
				return true
			feedback.emit("公告栏暂无新委托")
			return false
		&"shipping_bin":
			return _ship_item()
		&"fishing_spot":
			return _fish_at(station_id, region_id)
		&"campfire":
			return _rest_campfire(station_id)
		&"ore_furnace":
			return _smelt_ore()
		&"beehive":
			return _harvest_beehive(station_id)
		&"forest_shrine":
			return _pray_shrine(station_id)
	return false


func _ship_item() -> bool:
	if inventory == null or not earn_coins.is_valid():
		return false
	var target_id: StringName = inventory.hotbar[inventory.active_slot] if inventory.active_slot >= 0 and inventory.active_slot < inventory.hotbar.size() else &""
	var definition: ItemData = inventory.definition(target_id) if target_id != &"" else null
	if definition == null or definition.sell_price <= 0 or target_id in Inventory.TOOL_IDS or inventory.count_of(target_id) <= 0:
		# 手持工具或空手时，自动寻找背包第一格可出售产物
		target_id = &""
		for index: int in inventory.slot_count():
			var slot: Dictionary = inventory.item_at(index)
			if slot.is_empty(): continue
			var candidate: StringName = slot[&"id"] as StringName
			if candidate in Inventory.TOOL_IDS: continue
			var item_def: ItemData = inventory.definition(candidate)
			if item_def != null and item_def.sell_price > 0:
				target_id = candidate
				definition = item_def
				break
	if target_id == &"" or definition == null:
		feedback.emit("出货箱：背包里没有可出售的作物或采集品")
		return false
	var qty: int = inventory.count_of(target_id)
	var revenue: int = qty * definition.sell_price
	if not inventory.remove_item(target_id, qty):
		return false
	earn_coins.call(revenue)
	feedback.emit("出货 %s ×%d，获得 %d 金币" % [definition.display_name, qty, revenue])
	changed.emit()
	return true


func _fish_at(station_id: String, region_id: StringName) -> bool:
	if inventory == null or not spend_stamina.is_valid():
		return false
	var used: int = uses_today(station_id)
	if used >= 6:
		feedback.emit("这片水域的鱼群受惊了，明天再来垂钓吧")
		return false
	var cost: int = 5
	if cost_of.is_valid():
		cost = int(cost_of.call(&"fishing", &"bamboo_rod", cost))
	var pool: Array[StringName] = [&"crucian_carp", &"common_carp", &"crucian_carp", &"fiber"]
	if region_id in [&"harbor_town", &"beach", &"tidepool"]:
		pool = [&"common_carp", &"shell", &"common_carp", &"crucian_carp", &"copper_ore"]
	var catch_id: StringName = pool[_rng.randi_range(0, pool.size() - 1)]
	if not _can_fit(catch_id, 1):
		feedback.emit("背包已满，先清理空位再垂钓")
		return false
	if not bool(spend_stamina.call(cost)):
		feedback.emit("体力不足，无法继续垂钓")
		return false
	inventory.add_item(catch_id, 1)
	daily_uses[station_id] = used + 1
	if advance_minutes.is_valid():
		advance_minutes.call(15)
	if record_labor.is_valid():
		record_labor.call(&"fishing", "region_fish:%s:%d:%d" % [station_id, last_day, used + 1])
	var item_def: ItemData = inventory.definition(catch_id)
	var label: String = item_def.display_name if item_def != null else String(catch_id)
	feedback.emit("垂钓成功！获得 %s ×1（剩余%d次）" % [label, 6 - (used + 1)])
	changed.emit()
	return true


func _rest_campfire(station_id: String) -> bool:
	if uses_today(station_id) >= 1:
		feedback.emit("今天已经在这处营火歇过脚了")
		return false
	var recovered: int = int(restore_stamina.call(30)) if restore_stamina.is_valid() else 0
	if advance_minutes.is_valid():
		advance_minutes.call(30)
	daily_uses[station_id] = 1
	feedback.emit("围炉热茶歇脚：恢复 %d 体力（推进30分钟）" % recovered)
	changed.emit()
	return true


func _smelt_ore() -> bool:
	if inventory == null or not earn_coins.is_valid():
		return false
	if inventory.count_of(&"iron_ore") >= 2 and inventory.count_of(&"coal") >= 1:
		inventory.remove_item(&"iron_ore", 2)
		inventory.remove_item(&"coal", 1)
		earn_coins.call(140)
		if record_labor.is_valid(): record_labor.call(&"stone_pickaxe", "smelt_iron:%d:%d" % [last_day, int(daily_uses.get("smelt_seq", 0))])
		daily_uses["smelt_seq"] = int(daily_uses.get("smelt_seq", 0)) + 1
		feedback.emit("熔炉精炼：2铁矿+1煤 锻造铁锭，矿商收购 +140 金币！")
		changed.emit()
		return true
	if inventory.count_of(&"copper_ore") >= 3 and inventory.count_of(&"coal") >= 1:
		inventory.remove_item(&"copper_ore", 3)
		inventory.remove_item(&"coal", 1)
		earn_coins.call(110)
		if record_labor.is_valid(): record_labor.call(&"stone_pickaxe", "smelt_copper:%d:%d" % [last_day, int(daily_uses.get("smelt_seq", 0))])
		daily_uses["smelt_seq"] = int(daily_uses.get("smelt_seq", 0)) + 1
		feedback.emit("熔炉精炼：3铜矿+1煤 锻造铜锭，矿商收购 +110 金币！")
		changed.emit()
		return true
	feedback.emit("野外熔炉需要：3铜矿+1煤(110G) 或 2铁矿+1煤(140G)")
	return false


func _harvest_beehive(station_id: String) -> bool:
	if inventory == null or not earn_coins.is_valid():
		return false
	if uses_today(station_id) >= 1:
		feedback.emit("蜂箱今日已采收，明早会有新花蜜")
		return false
	var bonus_berry: StringName = &"wild_raspberry" if _rng.randf() < 0.5 else &"wild_gooseberry"
	if inventory.count_of(&"wild_flower") >= 1:
		if not _can_fit(bonus_berry, 2):
			feedback.emit("背包空间不足，请留出 1 格再采蜜")
			return false
		inventory.remove_item(&"wild_flower", 1)
		inventory.add_item(bonus_berry, 2)
		earn_coins.call(45)
		daily_uses[station_id] = 1
		if record_labor.is_valid(): record_labor.call(&"forage", "beehive_flower:%s:%d" % [station_id, last_day])
		var label: String = inventory.definition(bonus_berry).display_name
		feedback.emit("以野花供养蜂群：售出精酿花蜜 +45 金币，并获赠 %s ×2！" % label)
		changed.emit()
		return true
	earn_coins.call(22)
	daily_uses[station_id] = 1
	if record_labor.is_valid(): record_labor.call(&"forage", "beehive:%s:%d" % [station_id, last_day])
	feedback.emit("采收野生花蜜 +22 金币（携带野花可换取双倍精酿回报）")
	changed.emit()
	return true


func _pray_shrine(station_id: String) -> bool:
	if inventory == null:
		return false
	if uses_today(station_id) >= 1:
		feedback.emit("古林神龛今日已回应过你的祈福")
		return false
	var offering: StringName = &""
	for candidate: StringName in [&"red_mushroom", &"wild_mushroom", &"wild_root"]:
		if inventory.count_of(candidate) >= 2:
			offering = candidate
			break
	if offering == &"":
		feedback.emit("古林神龛：献上 2 个红蘑菇、野蘑菇或野根可获得森林祝福")
		return false
	var seeds: Array[StringName] = [&"blueberry_seeds", &"wild_raspberry_seeds", &"wild_gooseberry_seeds"]
	var gift: StringName = seeds[_rng.randi_range(0, seeds.size() - 1)]
	if not _can_fit(gift, 2):
		feedback.emit("背包已满，无法收下森林神龛的种子赠礼")
		return false
	inventory.remove_item(offering, 2)
	inventory.add_item(gift, 2)
	var recovered: int = int(restore_stamina.call(50)) if restore_stamina.is_valid() else 0
	daily_uses[station_id] = 1
	if record_labor.is_valid(): record_labor.call(&"forage", "shrine:%s:%d" % [station_id, last_day])
	var gift_def: ItemData = inventory.definition(gift)
	var gift_name: String = gift_def.display_name if gift_def != null else String(gift)
	feedback.emit("古林祝福降临：恢复 %d 体力，获赠 %s ×2！" % [recovered, gift_name])
	changed.emit()
	return true


func _can_fit(id: StringName, count: int) -> bool:
	return inventory != null and inventory.has_space_for(id, count)


func to_dict() -> Dictionary:
	return {"day": last_day, "uses": daily_uses.duplicate()}


func from_dict(data: Dictionary, fallback_day: int) -> void:
	daily_uses.clear()
	last_day = int(data.get("day", fallback_day))
	var saved: Variant = data.get("uses", {})
	if saved is Dictionary:
		for key: Variant in saved:
			daily_uses[String(key)] = maxi(0, int(saved[key]))
	if fallback_day > last_day:
		begin_day(fallback_day)
	else:
		changed.emit()
