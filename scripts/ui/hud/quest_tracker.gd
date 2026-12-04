extends PanelContainer
## 单任务 HUD View；紧凑停靠在右侧体力牌下方，未追踪时自动收成极简一栏，不遮挡农田视野。

signal journal_requested

const HUD_THEME: Theme = preload("res://assets/ui/farm_hud.tres")

var _title: Label
var _body: Label


func _ready() -> void:
	theme = HUD_THEME
	theme_type_variation = &"HudCard"
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_left = -84
	offset_right = -4
	offset_top = 50
	offset_bottom = 50
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 1)
	add_child(column)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("separation", 3)
	column.add_child(heading)
	_title = Label.new()
	_title.text = "主目标"
	_title.add_theme_font_size_override("font_size", 6)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(_title)
	var open_button := Button.new()
	open_button.text = "日志 [K]"
	open_button.add_theme_font_size_override("font_size", 5)
	open_button.pressed.connect(_request_journal)
	heading.add_child(open_button)
	_body = Label.new()
	_body.add_theme_font_size_override("font_size", 5)
	_body.custom_minimum_size = Vector2(96, 0)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_body)
	render({})


func render(data: Dictionary) -> void:
	var target: Dictionary = data.get("target", {})
	var message: String = String(data.get("message", ""))
	_title.text = String(target.get("status_text", "主目标"))
	_body.text = "尚未追踪任务 · 打开日志选择一个进行中的委托"
	if not target.is_empty():
		_body.text = "%s (%s)\n%s · %s\n下一步：%s" % [
			target.title, target.progress_text, target.giver, target.location, target.next,
		]
	if not message.is_empty():
		_body.text += "\n" + message
	# 既未追踪任务也无重要反馈消息时，仅保留紧凑一行标题与日志按钮，把右侧地图视野让给玩家。
	var expanded: bool = not target.is_empty() or not message.is_empty()
	_body.visible = expanded
	custom_minimum_size.x = 104.0 if expanded else 80.0
	offset_left = -108 if expanded else -84
	offset_right = -4
	reset_size()


func _request_journal() -> void:
	journal_requested.emit()
