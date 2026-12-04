extends RefCounted
## 农田工具交互与日结提示的纯文案格式化，不持有状态、不访问 SceneTree。


static func acting_hint(tool: StringName) -> String:
	match tool:
		&"hoe": return "正在开垦…"
		&"watering_can": return "正在浇水…"
		&"axe": return "正在砍伐…"
		&"stone_pickaxe": return "正在挥镐碎石…"
	return ""


static func crop_hint(crop: Crop, tool: StringName) -> String:
	var crop_name: String = crop.data.display_name if crop.data != null else "作物"
	if crop.withered:
		return "%s 已枯萎 · 按 F 免费清理" % crop_name
	if crop.is_mature():
		return "%s 已成熟 · 按 F 收获" % crop_name
	if crop.data.regrow_days > 0 or not crop.data.stage_days.is_empty():
		return "%s · %s还需 %d 晚 · %s" % [
			crop_name,
			"复收" if crop.regrowing else "成熟",
			crop.watered_nights_remaining(),
			"今天已浇水" if crop.watered else "切换水壶浇水",
		]
	if tool == &"watering_can":
		if crop.watered:
			return "今天已经浇过水 · 明天再浇"
		return "给%s浇水 · 空格 / 左键" % crop_name
	return "%s 正在生长 · 切换水壶浇水" % crop_name


static func empty_cell_hint(
	tool: StringName,
	in_tillable: bool,
	has_soil: bool,
	block_reason: StringName,
	seed_id: StringName,
	seed_crop: CropData,
	seed_label: String,
	season: StringName,
	season_name: String,
	axe_blocked: String,
	has_tree: bool,
	has_stump: bool
) -> String:
	match tool:
		&"hoe":
			if not in_tillable:
				return "种植区外 · 请在虚线范围内开垦"
			if has_soil:
				return "已经开垦 · 切种子袋播种"
			match block_reason:
				&"ground":
					return "地面已铺小路或桥面 · 换一格开垦"
				&"prop":
					return "上方有树冠或杂物遮挡 · 换一格开垦"
				&"body":
					return "地面有障碍 · 避开建筑、石头与树桩"
			return "可以开垦 · 空格 / 左键"
		&"watering_can":
			if not has_soil:
				return "这里还未开垦 · 先使用锄头"
			return "这片地还没有作物 · 先播种再浇水"
		&"seeds":
			if not has_soil:
				return "先用锄头开垦这一格"
			if seed_id == &"":
				return "背包里没有种子 · 按 B 打开背包"
			if seed_crop != null and not seed_crop.grows_in(season):
				return "%s 只在 %s 种，现在是%s季" % [
					seed_crop.display_name, seed_crop.seasons_text(), season_name,
				]
			return "播种 %s · 空格 / 左键" % seed_label
		&"axe":
			if not axe_blocked.is_empty():
				return axe_blocked
			if has_tree:
				return "可以砍树 · 空格 / 左键"
			if has_stump:
				return "可以清除树桩 · 空格 / 左键"
			return "面向树干或树桩使用"
	return ""


static func day_summary_text(rainy: bool, grown: int, sprinkled: int = 0) -> String:
	if rainy and grown > 0:
		return "下雨了 · %d 株作物喝饱水长大一阶" % grown
	if rainy:
		return "下雨了 · 今天不用浇水"
	if grown > 0 and sprinkled > 0:
		return "新的一天 · 洒水器浇了 %d 株，共 %d 株长大一阶" % [sprinkled, grown]
	if grown > 0:
		return "新的一天 · %d 株作物长大了一阶" % grown
	return "新的一天 · 记得给作物浇水"
