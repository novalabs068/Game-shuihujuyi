class_name BattleBoard
extends Control
## 战场地面上的两块格子（每方 2 排 × 3 路）：淡淡的水墨菱形，按状态上色——
## 金色是这一招会打到的格子，朱红描边是绝招的范围，闪动的红格是头目大招要砸的地方，青色是补位能去的空格。
## 点格子发出 cell_tapped。格子的位置由 BattleView 给（cell_center），这里只管画和点。

signal cell_tapped(side: BattleUnit.Side, cell: Vector2i)
## 战棋：人物不接点击，整块战场的点击都从这里发出去（点在哪），由 BattleView 判断是走位还是选人
signal pressed_at(pos: Vector2)

## 格子的宽、高，往右上斜多少（透视）
const CELL_W := 168.0
const CELL_H := 88.0
const SKEW := 18.0
const MARK_COLORS := {
	"gold": Color(0.92, 0.72, 0.25, 0.38),
	"move": Color(0.35, 0.75, 0.85, 0.34),
	"danger": Color(0.86, 0.16, 0.1, 0.42),
	"skill": Color(0.86, 0.2, 0.14, 0.0),
	"range": Color(0.9, 0.35, 0.25, 0.12),
	"swap": Color(0.92, 0.72, 0.25, 0.0),
	"partner": Color(0.45, 0.8, 0.5, 0.18),
	"zone": Color(0.3, 0.45, 0.65, 0.2),
	"foe": Color(0.7, 0.2, 0.15, 0.1),
}
const MARK_LINES := {
	"gold": Color("f0c060"),
	"move": Color("7fd6e8"),
	"danger": Color("ff5a3c"),
	"skill": Color("ff6a4a"),
	"range": Color(0.95, 0.5, 0.4, 0.35),
	"swap": Color("f0c060"),
	"partner": Color("8fd18a"),
	"zone": Color(0.6, 0.75, 0.95, 0.45),
	"foe": Color(0.9, 0.45, 0.35, 0.25),
}

## 格子线：平常是浅纸色，亮地面上换淡墨（多浓）
const PAPER_LINE := Color(0.93, 0.86, 0.72)
const INK_LINE := Color(0.16, 0.12, 0.09)
const INK_LINE_ALPHA := 0.28
## 地面多亮算「亮地面」（0～1，取画面下半截的平均亮度）
const BRIGHT_GROUND := 0.78


## 背景图的地面（下半截）亮不亮：抽一些点算平均亮度。
static func bright_ground(tex: Texture2D) -> bool:
	var img := tex.get_image()
	if img == null:
		return false
	var sum := 0.0
	var n := 0
	for i in 12:
		for j in 6:
			var p := Vector2i(int(img.get_width() * (i + 0.5) / 12.0), int(img.get_height() * (0.5 + 0.5 * (j + 0.5) / 6.0)))
			sum += img.get_pixelv(p).get_luminance()
			n += 1
	return sum / n > BRIGHT_GROUND


## 给一格算中心点：func(side, cell) -> Vector2（BattleView 设）
var cell_center: Callable
## 战棋：给一格算地面四边形 func(side, cell) -> PackedVector2Array；没设就按 CELL_W、CELL_H 画斜方块
var cell_poly: Callable
## 战棋：要画的格子（都记在我方名下）；空着就是两方各 2×3
var cells: Array[Vector2i] = []
## [side, cell] → 标记名（gold / move / danger / skill）；同一格可以有多个，用数组
var marks: Dictionary = {}
## 战棋的水洼格子（画成一汪水，压在标记下面）
var water: Array[Vector2i] = []:
	set(v):
		water = v
		queue_redraw()
## 地面很亮（雪地等）：格子线和底色换成淡墨，不然看不见
var ink_lines := false
var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_process(true)


func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta * 3.0, TAU)
	if marks.values().any(func(m: Array) -> bool: return "danger" in m or "move" in m):
		queue_redraw()


func set_marks(m: Dictionary) -> void:
	marks = m
	queue_redraw()


func key(side: BattleUnit.Side, c: Vector2i) -> Array:
	return [side, c]


## 要画、要点的格子：[[side, cell], ...]
func _all() -> Array:
	var out := []
	if not cells.is_empty():
		for c in cells:
			out.append([BattleUnit.Side.PLAYER, c])
		return out
	for side in [BattleUnit.Side.PLAYER, BattleUnit.Side.ENEMY]:
		for c in Grid.all_cells():
			out.append([side, c])
	return out


## 点在哪一格（只看要画的格子），不在格子里返回 Grid.NONE。
func cell_at(pos: Vector2) -> Vector2i:
	for pair: Array in _all():
		if Geometry2D.is_point_in_polygon(pos, _cell_poly(pair[0], pair[1])):
			return pair[1]
	return Grid.NONE


func _cell_poly(side: BattleUnit.Side, c: Vector2i) -> PackedVector2Array:
	if cell_poly.is_valid():
		return cell_poly.call(side, c)
	return _poly(cell_center.call(side, c))


func _poly(center: Vector2) -> PackedVector2Array:
	var hw := CELL_W / 2
	var hh := CELL_H / 2
	return PackedVector2Array([
		center + Vector2(-hw + SKEW, -hh), center + Vector2(hw + SKEW, -hh),
		center + Vector2(hw - SKEW, hh), center + Vector2(-hw - SKEW, hh)])


func _draw() -> void:
	if not cell_center.is_valid():
		return
	for pair: Array in _all():
		var side: BattleUnit.Side = pair[0]
		var c: Vector2i = pair[1]
		var poly := _cell_poly(side, c)
		var base := INK_LINE if ink_lines else PAPER_LINE
		draw_colored_polygon(poly, Color(base, 0.06))
		var outline := poly.duplicate()
		outline.append(poly[0])
		draw_polyline(outline, Color(base, INK_LINE_ALPHA if ink_lines else 0.2), 1.5, true)
		if c in water:
			_draw_water(poly)
		# 淡红的射程先画，别的标记压在上面
		var list: Array = marks.get(key(side, c), []).duplicate()
		list.sort_custom(func(a: String, b: String) -> bool: return a == "range" and b != "range")
		for mark: String in list:
			var fill: Color = MARK_COLORS[mark]
			var line: Color = MARK_LINES[mark]
			if mark in ["danger", "move"]:
				var k := 0.65 + 0.35 * sin(_pulse)
				fill.a *= k
				line.a = 0.6 + 0.4 * k
			if fill.a > 0.0:
				draw_colored_polygon(poly, fill)
			draw_polyline(outline, line, 1.5 if mark in ["range", "zone", "foe"] else (3.0 if mark != "skill" else 2.5), true)


## 一汪水：格子里缩一圈的椭圆，深青色，上面一道亮边。
func _draw_water(poly: PackedVector2Array) -> void:
	var center := (poly[0] + poly[1] + poly[2] + poly[3]) / 4.0
	var rx := (poly[1].x - poly[0].x + poly[2].x - poly[3].x) / 4.0 * 0.92
	var ry := (poly[3].y - poly[0].y) / 2.0 * 0.8
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, Color(0.18, 0.34, 0.42, 0.72))
	var rim := pts.duplicate()
	rim.append(pts[0])
	draw_polyline(rim, Color(0.62, 0.78, 0.82, 0.55), 2.0, true)
	draw_line(center + Vector2(-rx * 0.4, -ry * 0.3), center + Vector2(rx * 0.1, -ry * 0.45), Color(0.85, 0.93, 0.95, 0.5), 2.0, true)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or not cell_center.is_valid():
		return
	if not cells.is_empty():
		pressed_at.emit(click.position)
		accept_event()
		return
	for pair: Array in _all():
		if Geometry2D.is_point_in_polygon(click.position, _cell_poly(pair[0], pair[1])):
			cell_tapped.emit(pair[0], pair[1])
			accept_event()
			return
