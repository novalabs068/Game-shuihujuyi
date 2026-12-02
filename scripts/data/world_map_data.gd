class_name WorldMapData
extends Resource
## 一张江湖大地图：底图、地点、道路网、路上的遭遇。底图很大，切成几块（tile_dir），看到哪里载入哪里。

@export var id: String
@export var title: String
## 整张缩小的图：看全图用，也垫在还没载入的块下面
@export var texture: Texture2D
## 底图在游戏里的大小（比屏幕大时可以拖动）
@export var size := Vector2(1280, 720)
## 底图切成的块放在哪里：<行>_<列>.jpg，每块管 tile_size 大的地方（地图坐标）
@export var tile_dir: String
@export var tile_size := Vector2i(2048, 1024)
## 块的图比地图坐标放大几倍（高清底图，见 tools/map_hd.py）：图是 tile_size × tile_scale 像素，画的时候缩回 tile_size
@export var tile_scale := 1
@export var roads: Array[RoadData] = []
@export var locations: Array[LocationData] = []
## 还没开放的地点（淡墨）
@export var distant: Array[DistantPlace] = []
@export var start_location: StringName
## 每走一段路遇到敌人的概率，以及遇到时打的关卡
@export_range(0.0, 1.0) var encounter_chance := 0.3
@export var encounter_stage_id: String


## 第 row 行、第 column 列那一块底图的路径。
func tile_path(column: int, row: int) -> String:
	return "%s%d_%d.jpg" % [tile_dir, row, column]


## 底图横着、竖着各切成几块。
func tile_count() -> Vector2i:
	return Vector2i(ceili(size.x / tile_size.x), ceili(size.y / tile_size.y))


func location(location_id: StringName) -> LocationData:
	for loc in locations:
		if loc.id == location_id:
			return loc
	return null


## 从 from 走到 to 经过的道路折线：路网上的最短路（Dijkstra，按路的长度）。走不通返回空。
func route(from: StringName, to: StringName) -> PackedVector2Array:
	var points := PackedVector2Array()
	if from == to:
		return points
	var dist := {from: 0.0}
	var came: Dictionary = {}
	var open: Array[StringName] = [from]
	var done: Array[StringName] = []
	while not open.is_empty():
		open.sort_custom(func(x: StringName, y: StringName) -> bool: return dist[x] < dist[y])
		var here: StringName = open.pop_front()
		if here == to:
			break
		done.append(here)
		for road in roads:
			var next: StringName = road.b if road.a == here else (road.a if road.b == here else &"")
			if next == &"" or next in done:
				continue
			var d: float = dist[here] + road.length()
			if not dist.has(next) or d < dist[next]:
				dist[next] = d
				came[next] = [here, road]
				if not next in open:
					open.append(next)
	if not came.has(to):
		return points
	# 从终点往回倒，再把每段路按行走方向拼起来
	var legs: Array = []
	var at := to
	while at != from:
		legs.push_front(came[at] + [at])
		at = came[at][0]
	for leg in legs:
		var road: RoadData = leg[1]
		var segment := road.points.duplicate()
		if road.a != leg[0]:
			segment.reverse()
		if not points.is_empty():
			segment = segment.slice(1)
		points.append_array(segment)
	return points
