class_name WorldOverview
extends Control
## 看全图：整张大地图缩到一屏，写上现有的地点和一级州府；点哪里就跳到哪里。

signal closed
## 点了图上一处：地图坐标；点中现有地点就带上它（没点中是 null）
signal picked(point: Vector2, loc: LocationData)

## 点在现有地点多近以内算点中（屏幕像素）
const PICK_RADIUS := 34.0
const MARGIN := Vector2(40, 24)

var map: WorldMapData
## 主角在哪里、眼下镜头看着哪一块（地图坐标）
var here := Vector2.ZERO
var view_rect := Rect2()

var _sheet: Control
var _scale := 1.0


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet = Control.new()
	_sheet.clip_contents = true
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	var back := UiKit.back_button()
	back.pressed.connect(func() -> void: closed.emit())
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	back.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	back.offset_right = -16
	back.offset_left = -16
	back.offset_top = 14
	resized.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for child in _sheet.get_children():
		_sheet.remove_child(child)
		child.queue_free()
	var room := size - MARGIN * 2
	if room.x <= 0.0 or room.y <= 0.0:
		return
	_scale = minf(room.x / map.size.x, room.y / map.size.y)
	_sheet.size = map.size * _scale
	_sheet.position = ((size - _sheet.size) / 2).round()
	var picture := TextureRect.new()
	picture.texture = map.texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = _sheet.size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(picture)
	var marks := Control.new()
	marks.size = _sheet.size
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks.bind(marks))
	_sheet.add_child(marks)
	for place in map.distant:
		if place.level == 1:
			_write(place.display_name, place.map_position, 15, Color(UiKit.INK, 0.6))
	for loc in map.locations:
		_write(loc.display_name, loc.map_position, 20, UiKit.INK)


func _write(text: String, at: Vector2, font_size: int, color: Color) -> void:
	var l := UiKit.brush_label(text, font_size, color)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(WorldMapView.PAPER, 0.8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(l)
	l.reset_size()
	l.position = at * _scale + Vector2(-l.size.x / 2, 4)


func _draw_marks(canvas: Control) -> void:
	for road in map.roads:
		var pts := PackedVector2Array()
		for p in road.points:
			pts.append(p * _scale)
		canvas.draw_polyline(pts, Color(UiKit.INK, 0.45), 1.5, true)
	for loc in map.locations:
		canvas.draw_circle(loc.map_position * _scale, 5.0, WorldMapView.CINNABAR)
	canvas.draw_rect(Rect2(view_rect.position * _scale, view_rect.size * _scale), Color(WorldMapView.CINNABAR, 0.8), false, 2.0)
	canvas.draw_arc(here * _scale, 10.0, 0, TAU, 32, WorldMapView.CINNABAR, 2.5, true)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var at := click.position - _sheet.position
	if not Rect2(Vector2.ZERO, _sheet.size).has_point(at):
		closed.emit()
		return
	var nearest: LocationData = null
	for loc in map.locations:
		var d := (loc.map_position * _scale).distance_to(at)
		if d < PICK_RADIUS and (nearest == null or d < (nearest.map_position * _scale).distance_to(at)):
			nearest = loc
	picked.emit(at / _scale, nearest)
