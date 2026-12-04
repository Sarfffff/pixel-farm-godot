extends "res://scripts/ui/common/modal_panel.gd"
## 世界地图 View：只渲染只读快照并发出旅行/关闭意图，不直接访问场景或状态服务。

signal travel_requested(region_id: StringName)
signal close_requested

## 各区域在世界地图画布上的逻辑布局坐标（列 0..4, 行 0..4）。
const NODE_GRID := {
	&"deep_woods": Vector2(1, 0),
	&"highland": Vector2(2, 0),
	&"forest": Vector2(1, 1),
	&"quarry": Vector2(2, 1),
	&"home": Vector2(0, 2),
	&"farm": Vector2(1, 2),
	&"village": Vector2(2, 2),
	&"bazaar": Vector2(3, 2),
	&"countryside": Vector2(1, 3),
	&"wetland": Vector2(2, 3),
	&"beach": Vector2(3, 3),
	&"harbor_town": Vector2(4, 3),
	&"orchard_ranch": Vector2(1, 4),
	&"meadow": Vector2(2, 4),
	&"tidepool": Vector2(3, 4),
}

const SHORT_NAMES := {
	&"home": "农舍农场",
	&"farm": "农场荒地",
	&"village": "山村村庄",
	&"bazaar": "山村集市",
	&"countryside": "梯田农庄",
	&"orchard_ranch": "牧野果林",
	&"meadow": "花海牧场",
	&"forest": "采集林地",
	&"deep_woods": "幽深古林",
	&"wetland": "河岸湿地",
	&"quarry": "山地采石",
	&"highland": "高地矿脉",
	&"beach": "浅水海滩",
	&"harbor_town": "渔村码头",
	&"tidepool": "礁石潮湾",
}

const NODE_COLORS := {
	&"home": Color("d89b44"),
	&"farm": Color("8a9e52"),
	&"village": Color("c4845a"),
	&"bazaar": Color("d46a4e"),
	&"countryside": Color("b59b52"),
	&"orchard_ranch": Color("7ca854"),
	&"meadow": Color("94b85e"),
	&"forest": Color("548652"),
	&"deep_woods": Color("3d6946"),
	&"wetland": Color("568d8c"),
	&"quarry": Color("7f838c"),
	&"highland": Color("656b78"),
	&"beach": Color("d4b872"),
	&"harbor_town": Color("4e84a8"),
	&"tidepool": Color("4c949c"),
}

class MapCanvas extends Control:
	var connections: Dictionary = {}
	var positions: Dictionary = {}
	func _draw() -> void:
		var drawn: Dictionary = {}
		for a_str: String in connections:
			var a := StringName(a_str)
			if not positions.has(a): continue
			for route: Array in connections[a_str]:
				var b := StringName(route[1])
				if not positions.has(b): continue
				var key: String = "%s|%s" % [String(a), String(b)] if String(a) < String(b) else "%s|%s" % [String(b), String(a)]
				if drawn.has(key): continue
				drawn[key] = true
				draw_line(positions[a], positions[b], Color("7a634b"), 2.0, true)

var _snapshot: Dictionary = {}
var _selected: StringName = &"home"
var _canvas: MapCanvas
var _buttons: Dictionary = {}
var _title_label: Label
var _status_label: Label
var _purpose_label: Label
var _stations_label: Label
var _neighbors_label: Label
var _travel_button: Button
var _built: bool = false


func _ready() -> void:
	visible = false
	pauses_world = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _build_ui() -> void:
	if _built: return
	_built = true
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.08, 0.07, 0.05, 0.72)
	add_child(backdrop)

	var frame := PanelContainer.new()
	frame.position = Vector2(34, 22)
	frame.size = Vector2(572, 316)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f0dfb5")
	style.border_color = Color("6b5442")
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	frame.add_theme_stylebox_override("panel", style)
	add_child(frame)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 6)
	frame.add_child(root_box)

	var header := HBoxContainer.new()
	root_box.add_child(header)
	var heading := Label.new()
	heading.text = "世界地图 · 15 个可探索区域（支持跨场景动态加载）"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("font_size", 9)
	heading.add_theme_color_override("font_color", Color("453629"))
	header.add_child(heading)

	var close_btn := Button.new()
	close_btn.text = "关闭 [M]"
	close_btn.custom_minimum_size = Vector2(56, 18)
	close_btn.add_theme_font_size_override("font_size", 7)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	root_box.add_child(body)

	# 左侧世界连通地图画布
	var map_bg := PanelContainer.new()
	map_bg.custom_minimum_size = Vector2(382, 272)
	var map_style := StyleBoxFlat.new()
	map_style.bg_color = Color("e3cfa0")
	map_style.border_color = Color("8c7258")
	map_style.set_border_width_all(1)
	map_style.set_corner_radius_all(3)
	map_bg.add_theme_stylebox_override("panel", map_style)
	body.add_child(map_bg)

	_canvas = MapCanvas.new()
	_canvas.custom_minimum_size = Vector2(376, 264)
	map_bg.add_child(_canvas)

	# 右侧区域详情与跨场景传送卡
	var info_panel := PanelContainer.new()
	info_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var info_style := StyleBoxFlat.new()
	info_style.bg_color = Color("f7ebd0")
	info_style.border_color = Color("8c7258")
	info_style.set_border_width_all(1)
	info_style.set_corner_radius_all(3)
	info_style.set_content_margin_all(7)
	info_panel.add_theme_stylebox_override("panel", info_style)
	body.add_child(info_panel)

	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 5)
	info_panel.add_child(info_box)

	_title_label = _make_label(info_box, 10, Color("3c2d20"))
	_status_label = _make_label(info_box, 7, Color("8a5a2b"))
	_purpose_label = _make_label(info_box, 7, Color("51463a"))
	_stations_label = _make_label(info_box, 7, Color("3e6440"))
	_neighbors_label = _make_label(info_box, 7, Color("5a5248"))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_box.add_child(spacer)

	_travel_button = Button.new()
	_travel_button.text = "跨场景前往该区域"
	_travel_button.custom_minimum_size = Vector2(150, 24)
	_travel_button.add_theme_font_size_override("font_size", 8)
	_travel_button.pressed.connect(func() -> void: travel_requested.emit(_selected))
	info_box.add_child(_travel_button)


func _make_label(parent: Node, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func render(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	if not _built:
		_build_ui()
	var current: StringName = snapshot.get("current", &"home")
	if not _find_region(_selected):
		_selected = current
	if not visible:
		_selected = current
	var regions: Array = snapshot.get("regions", [])
	_canvas.connections = snapshot.get("connections", {})
	_canvas.positions.clear()
	for child: Node in _canvas.get_children():
		child.queue_free()
	_buttons.clear()

	for item: Dictionary in regions:
		var id: StringName = item.id
		var grid: Vector2 = NODE_GRID.get(id, Vector2(2, 2))
		var center := Vector2(44.0 + grid.x * 72.0, 28.0 + grid.y * 52.0)
		_canvas.positions[id] = center
		var btn := Button.new()
		btn.text = ("★" if id == current else "") + String(SHORT_NAMES.get(id, item.name))
		btn.clip_text = true
		btn.position = center - Vector2(29, 11)
		btn.custom_minimum_size = Vector2(58, 22)
		btn.size = Vector2(58, 22)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 6)
		btn.add_theme_color_override("font_color", Color("fff8e6"))
		btn.pressed.connect(_select_region.bind(id))
		_canvas.add_child(btn)
		_buttons[id] = btn
	_canvas.queue_redraw()
	_refresh_selection()


func _select_region(id: StringName) -> void:
	_selected = id
	_refresh_selection()


func _refresh_selection() -> void:
	var current: StringName = _snapshot.get("current", &"home")
	for id: StringName in _buttons:
		var btn: Button = _buttons[id]
		var base_color: Color = NODE_COLORS.get(id, Color("7b6c58"))
		var style := StyleBoxFlat.new()
		style.bg_color = base_color.lightened(0.18) if id == _selected else base_color
		style.border_color = Color("ffe066") if id == current else (Color("ffffff") if id == _selected else Color("3a2d20"))
		style.set_border_width_all(2 if id == current or id == _selected else 1)
		style.set_corner_radius_all(3)
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style)
		btn.add_theme_stylebox_override("pressed", style)

	var item: Dictionary = _find_region(_selected)
	if item.is_empty():
		return
	_title_label.text = String(item.name)
	_status_label.text = "● 当前所在区域" if _selected == current else "○ 点击下方按钮即可跨场景加载前往"
	_purpose_label.text = "特色：%s" % String(item.purpose)
	var st_list: Array = item.get("stations", [])
	_stations_label.text = "可交互玩法：\n" + ("、".join(st_list) if not st_list.is_empty() else "野外资源采集与探索")
	var nb_list: Array = item.get("neighbors", [])
	_neighbors_label.text = "路标连通：\n" + ("  ".join(nb_list) if not nb_list.is_empty() else "无")
	_travel_button.disabled = _selected == current
	_travel_button.text = "已在当前区域" if _selected == current else "跨场景前往 %s" % String(item.name)


func _find_region(id: StringName) -> Dictionary:
	for item: Dictionary in _snapshot.get("regions", []):
		if item.id == id:
			return item
	return {}


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_M:
		if visible:
			close_requested.emit()
		elif _can_open_modal():
			set_open(true)
		get_viewport().set_input_as_handled()
	elif visible and event.keycode == KEY_ESCAPE:
		close_requested.emit()
		get_viewport().set_input_as_handled()
