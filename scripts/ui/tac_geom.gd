class_name TacGeom
extends RefCounted
## 战棋大棋盘的透视：一块水平地面按透视画出来。远边、近边的 y，地平线上消失点的 y，近边一格多宽，
## 棋盘正中的 x。远处的行矮、格子窄，近处的行高、格子宽，竖线都汇向同一个消失点。
## 战斗画面（BattleView）和战棋编队页（TacticsTeamSelect）共用，两边的棋盘才一模一样。

var far_y: float
var near_y: float
var vanish_y: float
var near_cell_w: float
var center_x := 640.0


func _init(p_far_y: float, p_near_y: float, p_vanish_y: float, p_near_cell_w: float) -> void:
	far_y = p_far_y
	near_y = p_near_y
	vanish_y = p_vanish_y
	near_cell_w = p_near_cell_w


## 第 r 行（可以是小数，格子边上用 ±0.5）离消失点多远：地面上每行一样深，所以按倒数均匀插值。
func span(r: float) -> float:
	var t := (r + 0.5) / TacticsModel.ROWS
	return 1.0 / lerpf(1.0 / (far_y - vanish_y), 1.0 / (near_y - vanish_y), t)


## 第 r 行的脚底 y。
func row_y(r: float) -> float:
	return vanish_y + span(r)


## 第 r 行一格多宽（和离消失点的距离成正比）。
func cell_w(r: float) -> float:
	return near_cell_w * span(r) / (near_y - vanish_y)


## 一格的脚底位置（格子正中）。
func spot(c: Vector2i) -> Vector2:
	return Vector2(center_x + (c.x - (TacticsModel.COLS - 1) / 2.0) * cell_w(c.y), row_y(c.y))


## 一格的地面四边形（上窄下宽），整体往下挪 drop。
func poly(c: Vector2i, drop := 0.0) -> PackedVector2Array:
	var top := row_y(c.y - 0.5) + drop
	var bottom := row_y(c.y + 0.5) + drop
	var wt := cell_w(c.y - 0.5)
	var wb := cell_w(c.y + 0.5)
	var left := c.x - TacticsModel.COLS / 2.0
	return PackedVector2Array([
		Vector2(center_x + left * wt, top), Vector2(center_x + (left + 1) * wt, top),
		Vector2(center_x + (left + 1) * wb, bottom), Vector2(center_x + left * wb, bottom)])


## 第 r 行的人画多大：最近一排是 near_depth，远处的按透视缩小。
func depth(r: float, near_depth: float) -> float:
	return near_depth * span(clampf(r, 0.0, TacticsModel.ROWS - 1.0)) / span(TacticsModel.ROWS - 1.0)
