extends "res://tools/world_gen.gd"
## 大地图搬了位置、换了路以后，把场景接上：地点场景的地形不动，边上原有的路口按新方位改接到新的路；
## 用不着的路口种上树；新的路生成野外路图；没了的路删掉图。原有的路图（同名）地形、小怪、宝箱都不动。
##
##     godot --headless --path . --script res://tools/world_move.gd
##
## 新开放的地点（tools/scene_cores/ 里有、data/scenes/ 里还没有）照 world_gen.gd 的办法扩出野外。
## 可以反复跑：路口已经接对了就什么也不变。地点的路口不够用会报错停下，要先在 NEW_GAPS 里写上开在哪里。

## 老地点新开的路口：场景 id → [[哪一边、沿边的坐标、从哪一格修路过来（要在原来的路上）、通哪个地点]]
const NEW_GAPS := {
	"liangshan": [["e", 47, Vector2i(75, 62), &"shijie"]],
}

## 场景 id → 读进来的场景
var _scenes: Dictionary[String, SceneData] = {}


func _initialize() -> void:
	map = load("res://data/maps/ch1.tres")
	for f in DirAccess.get_files_at(OUT):
		if f.ends_with(".tres"):
			_scenes[f.get_basename()] = load(OUT + f)
	for road in map.roads:
		_plan_road(road)
	for loc in map.locations:
		if not _scenes.has(loc.scene_id):
			_expand_location(loc)
			_scenes[loc.scene_id] = load(OUT + loc.scene_id + ".tres")
			continue
		for gap: Array in NEW_GAPS.get(loc.scene_id, []):
			_open_new_gap(_scenes[loc.scene_id], gap[0], gap[1], gap[2])
		if not _rewire(loc):
			quit(1)
			return
	for road in map.roads:
		var id := _road_id(road)
		if _scenes.has(id):
			_fix_road(road, _scenes[id])
		else:
			_build_road(road)
	var wanted := map.roads.map(func(r: RoadData) -> String: return _road_id(r))
	for id: String in _scenes:
		if id.begins_with("road_") and not id in wanted:
			print("删掉 ", id)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + id + ".tres"))
	quit()


## 路图里这一头进来站的格子：旧图按图里的路口找，新图按规划。
func _arrival_on(road: RoadData, from: StringName) -> Vector2i:
	var id := _road_id(road)
	if not _scenes.has(id):
		return _road_arrival(road, from)
	var sd := _scenes[id]
	var scene_name := map.location(from).scene_id
	var middle := Vector2i.ZERO
	var n := 0
	for d: Vector2i in sd.doors:
		if sd.doors[d] == scene_name:
			middle += d
			n += 1
	middle /= n
	return middle + (Vector2i(BORDER + 1, 0) if middle.x == 0 else Vector2i(-BORDER - 1, 0))


func _edge_cell(size: Vector2i, side: String, at: int) -> Vector2i:
	match side:
		"w": return Vector2i(0, at)
		"e": return Vector2i(size.x - 1, at)
		"n": return Vector2i(at, 0)
	return Vector2i(at, size.y - 1)


## 老地点开一个新路口，从 from 修一条土路过去；已经开过的不动。先随便接到一条路上，_rewire 再按方位分。
func _open_new_gap(sd: SceneData, side: String, at: int, from: Vector2i) -> void:
	var size := sd.size()
	if sd.terrain_at(_edge_cell(size, side, at)) == "D":
		return
	var g: Array = []
	var blocked := {}
	for y in size.y:
		g.append(Array(sd.rows()[y].split("")))
		for x in size.x:
			var c := Vector2i(x, y)
			# 树可以砍开，水和房子不能；人和宝箱站的地方绕开
			if not _walkable(g[y][x]) and g[y][x] != "T":
				blocked[c] = true
	for npc in sd.npcs:
		blocked[npc.cell] = true
	for chest in sd.chests:
		blocked[chest.cell] = true
	var opened := _open_gap(g, side, at)
	_carve_path(g, from, opened[1], blocked, _noise(sd.id + "_gap_" + side, 0.06), {})
	for d: Vector2i in opened[0]:
		sd.doors[d] = "road_new"
	sd.layout = _layout(g)


## 一个地点：把通野外路的路口按方位重新分给现在的路。
func _rewire(loc: LocationData) -> bool:
	var sd := _scenes[loc.scene_id]
	var size := sd.size()
	# 路口：同一条边上挨着的几格门算一个
	var gaps: Array = []
	for d: Vector2i in sd.doors:
		if not sd.doors[d].begins_with("road_"):
			continue
		var found := false
		for g: Array in gaps:
			for c: Vector2i in g:
				if absi(c.x - d.x) + absi(c.y - d.y) == 1:
					found = true
			if found:
				g.append(d)
				break
		if not found:
			gaps.append([d])
	var roads: Array = map.roads.filter(func(r: RoadData) -> bool: return r.a == loc.id or r.b == loc.id)
	if roads.size() > gaps.size():
		push_error("%s 有 %d 条路，只有 %d 个路口" % [loc.display_name, roads.size(), gaps.size()])
		return false
	# 挑偏差最小的分法
	var best: Array = []
	var best_cost := INF
	for pick: Array in _arrangements(range(gaps.size()), roads.size()):
		var cost := 0.0
		for i in roads.size():
			var road: RoadData = roads[i]
			var other := map.location(road.b if road.a == loc.id else road.a)
			var want := other.map_position - loc.map_position
			var at := Vector2(gaps[pick[i]][gaps[pick[i]].size() / 2]) / Vector2(size) - Vector2(0.5, 0.5)
			cost += pow(want.angle_to(at), 2)
			# 新开的路口指定了通哪里
			for new_gap: Array in NEW_GAPS.get(loc.scene_id, []):
				var middle: Vector2i = gaps[pick[i]][gaps[pick[i]].size() / 2]
				if (middle == _edge_cell(size, new_gap[0], new_gap[1])) != (other.id == new_gap[3]):
					cost += 1000.0
		if cost < best_cost:
			best_cost = cost
			best = pick
	var rows := sd.rows().duplicate()
	for k in gaps.size():
		var cells: Array = gaps[k]
		var middle: Vector2i = cells[cells.size() / 2]
		var i := best.find(k)
		if i < 0:
			var into := Vector2i(1 if middle.x == 0 else (-1 if middle.x == size.x - 1 else 0), 1 if middle.y == 0 else (-1 if middle.y == size.y - 1 else 0))
			for d: Vector2i in cells:
				sd.doors.erase(d)
				sd.door_arrivals.erase(d)
				for depth in BORDER:
					var c := d + into * depth
					rows[c.y] = rows[c.y].substr(0, c.x) + "T" + rows[c.y].substr(c.x + 1)
			print("%s 路口 %s 封上" % [loc.display_name, middle])
			continue
		var road: RoadData = roads[i]
		var inward := Vector2i(1 if middle.x == 0 else (-1 if middle.x == size.x - 1 else 0), 1 if middle.y == 0 else (-1 if middle.y == size.y - 1 else 0))
		location_entry[[loc.id, road]] = middle + inward * (BORDER + 1)
		for d: Vector2i in cells:
			sd.doors[d] = _road_id(road)
			sd.door_arrivals[d] = _arrival_on(road, loc.id)
		print("%s 路口 %s → %s" % [loc.display_name, middle, _road_id(road)])
	sd.layout = "\n".join(rows)
	print(loc.display_name, " ", ResourceSaver.save(sd, OUT + sd.id + ".tres"))
	return true


## 从 items 里取 n 个的所有排法。
func _arrangements(items: Array, n: int) -> Array:
	if n == 0:
		return [[]]
	var out: Array = []
	for i in items.size():
		var rest := items.duplicate()
		rest.remove_at(i)
		for tail: Array in _arrangements(rest, n - 1):
			out.append([items[i]] + tail)
	return out


## 原有的路图：只改走出去以后站在地点的哪一格。
func _fix_road(road: RoadData, sd: SceneData) -> void:
	var before := var_to_str(sd.door_arrivals)
	for d: Vector2i in sd.doors:
		for id: StringName in [road.a, road.b]:
			if sd.doors[d] == map.location(id).scene_id:
				sd.door_arrivals[d] = location_entry[[id, road]]
	if var_to_str(sd.door_arrivals) != before:
		print(sd.id, " 改到达格 ", ResourceSaver.save(sd, OUT + sd.id + ".tres"))
