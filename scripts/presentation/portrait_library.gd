extends RefCounted
## 映射四位正式村民的 64×64 精细像素头像，与 content_v1 人类行走图保持同一画风。

const ROLE_BY_NPC := {
	&"shopkeeper": "general_merchant",
	&"gardener": "flower_vendor",
	&"carpenter": "town_builder",
	&"fisherman": "ranch_keeper",
}
const MOOD_FILE := {
	&"neutral": "neutral",
	&"happy": "happy",
	&"concerned": "sad",
}
static var _cache: Dictionary[String, Texture2D] = {}


static func for_owner(owner: Node, emotion: StringName) -> Texture2D:
	if not is_instance_valid(owner): return null
	var id: StringName = &""
	for property: Dictionary in owner.get_property_list():
		if property.name == "npc_id": id = StringName(owner.get(&"npc_id"))
	if id == &"" and owner.get_script() != null and owner.get_script().resource_path.ends_with("/shopkeeper.gd"):
		id = &"shopkeeper"
	# 部分村民尚未加入好感系统，头像身份从其独立场景取得，不改变 npc_id 或存档。
	if id == &"":
		id = StringName(owner.scene_file_path.get_file().get_basename())
	if not ROLE_BY_NPC.has(id): return null
	var role: String = String(ROLE_BY_NPC[id])
	var mood: String = String(MOOD_FILE.get(emotion, "neutral"))
	var key: String = "%s/%s" % [role, mood]
	if not _cache.has(key):
		_cache[key] = load("res://assets/packs/content_v1/portraits/" + key + ".png") as Texture2D
	return _cache[key]
