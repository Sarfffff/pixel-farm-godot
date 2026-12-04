extends RefCounted
## 种子袋解析与轮换：从唯一库存中枚举可用种子并维护手动选择，不复制库存或直接操作 UI。

## 玩家用 Q/E 手选的种子；空表示跟着背包顺序走。
var selected_seed: StringName = &""


## 背包里所有还有库存的种子，按背包格子顺序。
func seed_ids(inventory: Inventory) -> Array[StringName]:
	var ids: Array[StringName] = []
	if inventory == null:
		return ids
	for index in inventory.slot_count():
		var slot: Dictionary = inventory.item_at(index)
		if slot.is_empty():
			continue
		var definition: ItemData = inventory.definition(slot[&"id"])
		if definition != null and definition.category == &"seed":
			if not ids.has(definition.id):
				ids.append(definition.id)
	return ids


## 当前要播的种子：优先快捷栏激活的种子或玩家手选的那种，卖光了就退回背包里的第一种。
func seed_id(inventory: Inventory) -> StringName:
	if inventory != null:
		var active: StringName = inventory.active_item()
		var item: ItemData = inventory.definition(active)
		if item != null and item.category == &"seed":
			return active if inventory.count_of(active) > 0 else &""
	var ids := seed_ids(inventory)
	if ids.is_empty():
		return &""
	if selected_seed != &"" and ids.has(selected_seed):
		return selected_seed
	return ids[0]


## 在几种种子之间轮换；若当前快捷位绑定的是种子则同步更新快捷位，返回选中物品定义。
func cycle_seed(inventory: Inventory, direction: int) -> ItemData:
	var ids := seed_ids(inventory)
	if ids.is_empty():
		return null
	if ids.size() > 1:
		var current := seed_id(inventory)
		var index := ids.find(current)
		selected_seed = ids[posmod((index if index >= 0 else 0) + direction, ids.size())]
	else:
		selected_seed = ids[0]
	var active: ItemData = inventory.definition(inventory.active_item())
	if active != null and active.category == &"seed":
		inventory.assign_hotbar(inventory.active_slot, selected_seed)
	return inventory.definition(selected_seed)


func seed_label(inventory: Inventory) -> String:
	if inventory == null:
		return "种子"
	var definition: ItemData = inventory.definition(seed_id(inventory))
	return definition.display_name if definition != null else "种子"


func seed_crop(inventory: Inventory, crop_definitions: Dictionary) -> CropData:
	var current: StringName = seed_id(inventory)
	if current == &"":
		return null
	for crop_data: CropData in crop_definitions.values():
		if crop_data.seed_item == current:
			return crop_data
	return null
