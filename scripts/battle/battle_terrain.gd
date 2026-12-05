class_name BattleTerrain
extends RefCounted
## 战棋的地形：棋盘上摆的乱石、树桩、草垛、酒坛、车子（挡路，躲在后面挡远程）、水洼（走进去就停）、土坡（射手站上去射得更远）。
## 每个地点有自己的地形种类和多少（PLACES），每场开战时随机摆：不压开局站人的格子，摆完两边还得走得通。纯规则，不碰画面。

## 挡路的地形（也给身后的人挡远程）
const BLOCKS: Array[StringName] = [&"rock", &"tree", &"hay", &"jar", &"cart", &"table", &"reed"]
## 能走上去的地形
const WATER := &"water"
const MOUND := &"mound"
## 地形的中文名（提示用）
const NAMES := {
	&"rock": "乱石", &"tree": "树桩", &"hay": "草垛", &"jar": "酒坛", &"cart": "车子", &"table": "肉案",
	&"reed": "芦苇", &"water": "水洼", &"mound": "土坡",
}
## 各地点摆什么、摆几个：种类 → [最少, 最多]。没列的地点用 DEFAULT
const PLACES := {
	"jingyanggang": {&"rock": [2, 3], &"tree": [1, 2], &"mound": [0, 1]},
	"yezhulin": {&"tree": [3, 4], &"rock": [0, 1]},
	"huangnigang": {&"rock": [1, 2], &"cart": [1, 2], &"jar": [0, 1], &"mound": [1, 1]},
	"shijia": {&"hay": [2, 3], &"cart": [0, 1], &"mound": [0, 1]},
	"shizipo": {&"jar": [1, 2], &"table": [1, 1], &"tree": [0, 1]},
	"kuaihuolin": {&"jar": [1, 2], &"tree": [1, 2], &"table": [0, 1]},
	"liangshan": {&"water": [2, 4], &"reed": [1, 2]},
	"shijie": {&"water": [2, 3], &"reed": [1, 2], &"rock": [0, 1]},
	"dongxi": {&"tree": [1, 2], &"hay": [0, 1], &"water": [0, 1]},
	"cangzhou": {&"tree": [1, 2], &"hay": [1, 2]},
	"erlongshan": {&"rock": [2, 3], &"tree": [1, 2], &"mound": [1, 1]},
	"shaohua": {&"rock": [1, 2], &"tree": [1, 2], &"mound": [1, 1]},
	"huazhou": {&"rock": [1, 2], &"tree": [0, 1], &"mound": [0, 1]},
	"wutaishan": {&"rock": [1, 2], &"tree": [1, 2]},
	"waguansi": {&"rock": [1, 1], &"tree": [1, 2]},
	"yuncheng": {&"cart": [1, 1], &"jar": [0, 1], &"hay": [0, 1]},
	"yanggu": {&"cart": [1, 1], &"jar": [1, 1], &"table": [0, 1]},
	"weizhou": {&"cart": [1, 1], &"table": [1, 1], &"jar": [0, 1]},
	"dongjing": {&"cart": [1, 2], &"jar": [0, 1]},
}
const DEFAULT := {&"rock": [1, 2], &"tree": [0, 1]}
## 地形摆在第几列到第几列（两边身后最外一列不摆，留出绕路的地方）
const MIN_COL := 1
const MAX_COL := 8
## 一列最多几个挡路的（不砌成墙）
const MAX_BLOCKS_PER_COL := 2


static func blocks(kind: StringName) -> bool:
	return kind in BLOCKS


## 按地点随机摆一盘地形：cell → 种类。occupied 是开局站人的格子（不压），cols×rows 是棋盘大小。
static func generate(place: String, rng: RandomNumberGenerator, occupied: Array[Vector2i], cols: int, rows: int) -> Dictionary:
	var table: Dictionary = PLACES.get(place, DEFAULT)
	var out := {}
	var free: Array[Vector2i] = []
	for y in rows:
		for x in range(MIN_COL, MAX_COL + 1):
			var c := Vector2i(x, y)
			if not c in occupied:
				free.append(c)
	for kind: StringName in table:
		var span: Array = table[kind]
		var n := rng.randi_range(span[0], span[1])
		for i in n:
			for attempt in 12:
				if free.is_empty():
					break
				var c := free[rng.randi_range(0, free.size() - 1)]
				if blocks(kind) and not _can_block(out, c, occupied, cols, rows):
					continue
				out[c] = kind
				free.erase(c)
				break
	return out


## c 摆上挡路的地形后：这一列挡路的不超过上限，所有站人的格子还连在一起（都走得到彼此）。
static func _can_block(terrain: Dictionary, c: Vector2i, occupied: Array[Vector2i], cols: int, rows: int) -> bool:
	var in_col := 0
	for k: Vector2i in terrain:
		if k.x == c.x and blocks(terrain[k]):
			in_col += 1
	if in_col >= MAX_BLOCKS_PER_COL:
		return false
	if occupied.is_empty():
		return true
	var walls := {c: true}
	for k: Vector2i in terrain:
		if blocks(terrain[k]):
			walls[k] = true
	var start: Vector2i = occupied[0]
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := p + d
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows or seen.has(n) or walls.has(n):
				continue
			seen[n] = true
			queue.append(n)
	return occupied.all(func(o: Vector2i) -> bool: return seen.has(o))
