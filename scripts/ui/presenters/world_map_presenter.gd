extends RefCounted
## 世界地图 Presenter：负责整理只读地图快照并转发跨场景旅行意图；离树时清理全部绑定。

var _view: Control
var _regions: Node


func configure(view: Control, regions: Node) -> void:
	dispose()
	_view = view
	_regions = regions
	if _view != null:
		_view.travel_requested.connect(_on_travel_requested)
		_view.close_requested.connect(_on_close_requested)
		_view.visibility_changed.connect(_refresh)
	if _regions != null:
		_regions.region_changed.connect(_on_region_changed)
		_regions.map_requested.connect(_on_map_requested)
	_refresh()


func dispose() -> void:
	if is_instance_valid(_view):
		if _view.travel_requested.is_connected(_on_travel_requested):
			_view.travel_requested.disconnect(_on_travel_requested)
		if _view.close_requested.is_connected(_on_close_requested):
			_view.close_requested.disconnect(_on_close_requested)
		if _view.visibility_changed.is_connected(_refresh):
			_view.visibility_changed.disconnect(_refresh)
	if is_instance_valid(_regions):
		if _regions.region_changed.is_connected(_on_region_changed):
			_regions.region_changed.disconnect(_on_region_changed)
		if _regions.map_requested.is_connected(_on_map_requested):
			_regions.map_requested.disconnect(_on_map_requested)
	_view = null
	_regions = null


func _on_map_requested() -> void:
	if not is_instance_valid(_view):
		return
	_refresh()
	_view.set_open(not _view.visible)


func _on_close_requested() -> void:
	if is_instance_valid(_view):
		_view.set_open(false)


func _on_travel_requested(region_id: StringName) -> void:
	if is_instance_valid(_view):
		_view.set_open(false)
	if is_instance_valid(_regions):
		_regions.request_travel(region_id, &"west")


func _on_region_changed(_id: StringName) -> void:
	_refresh()


func _refresh() -> void:
	if not is_instance_valid(_view) or not is_instance_valid(_regions):
		return
	_view.render({
		"current": _regions.active_region,
		"regions": _regions.region_catalog(),
		"connections": _regions.route_connections(),
	})
