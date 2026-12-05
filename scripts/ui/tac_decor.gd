class_name TacDecor
extends RefCounted
## 战棋背景装点：棋盘以外的空地（左右斜角、棋盘上沿一条、平板上棋盘下面一条）随机摆几件不挡事的景物，
## 让一大片平地不那么空。装点只是画，不进规则：不压格子、不进顶栏和底栏，也不接点击。
## 每个地点用一组素材（野地、林子、水边、雪地、城镇、寺院山寨），再偶尔加一件打斗痕迹。
## 素材是白底水墨图（art/tactics/decor），用「相乘」贴到背景上：白的地方透明，墨色跟着地面的颜色走，不会有白边。
## 位置每次按当前屏幕大小重新算（手机、全面屏、平板空出来的地方不一样），同一场用同一个种子，摆法不变。

const DIR := "res://art/tactics/decor/%s.png"

## 每种多宽：按它脚底那一处一格的宽来算（远处小、近处大）
const WIDTH := {
	&"bush": 1.3, &"shrub": 1.4, &"grass": 0.75, &"pebbles": 0.9, &"stone": 0.7, &"wildflower": 0.8,
	&"roots": 1.2, &"branches": 1.0, &"fern": 0.9,
	&"reeds": 1.1, &"boat": 1.9, &"netrack": 1.4, &"puddle": 1.1,
	&"drift": 1.1, &"snowfence": 1.5, &"firewood": 1.1, &"snowbush": 1.2,
	&"fence": 1.4, &"banner": 0.75, &"basket": 1.0, &"tiles": 0.8, &"pole": 1.1, &"millstone": 0.9,
	&"flag": 0.8, &"rack": 1.1, &"lantern": 0.6, &"burner": 0.8,
	&"ruts": 1.6, &"arrows": 0.9,
}

## 每组有哪些素材（同一组里随机挑，尽量不重样）
const GROUPS := {
	&"wild": [&"bush", &"shrub", &"grass", &"pebbles", &"stone", &"wildflower", &"ruts"],
	&"forest": [&"roots", &"branches", &"fern", &"bush", &"shrub", &"grass"],
	&"water": [&"reeds", &"boat", &"netrack", &"puddle", &"grass", &"reeds"],
	&"snow": [&"drift", &"snowfence", &"firewood", &"snowbush", &"drift"],
	&"town": [&"fence", &"banner", &"basket", &"tiles", &"pole", &"millstone", &"grass"],
	&"temple": [&"flag", &"rack", &"lantern", &"burner", &"tiles", &"grass"],
}
## 地点 → 用哪一组；没列的地点用野地
const PLACES := {
	"jingyanggang": &"wild", "huangnigang": &"wild", "shizipo": &"wild", "shaohua": &"wild",
	"dongxi": &"wild", "shijia": &"wild",
	"yezhulin": &"forest",
	"liangshan": &"water", "shijie": &"water",
	"cangzhou": &"snow",
	"yanggu": &"town", "weizhou": &"town", "yuncheng": &"town", "dongjing": &"town",
	"huazhou": &"town", "kuaihuolin": &"town", "yuanyanglou": &"town",
	"waguansi": &"temple", "wutaishan": &"temple", "erlongshan": &"temple", "juyiting": &"temple",
}
const DEFAULT_GROUP := &"wild"
## 打斗痕迹：每场有这么大机会多摆一件（雪地也有）
const BATTLE_MARKS: Array[StringName] = [&"arrows"]
const BATTLE_MARK_CHANCE := 0.5

## 每场想摆几件（摆不下就少摆）
const COUNT_MIN := 5
const COUNT_MAX := 9
## 每件随机找位置试多少次（手机上空地少，大多数位置会压到棋盘）
const TRIES_EACH := 60
## 离棋盘边至少多远
const BOARD_MARGIN := 8.0
## 最多伸出屏幕边多少（按自身宽度算）
const OFF_SCREEN := 0.35
## 两件互相压住的面积最多占小的那件多少
const MAX_OVERLAP := 0.15
## 同一种的两件至少隔多远（不然两面一样的旗子并排站着很假）
const SAME_KIND_GAP := 320.0
## 头顶可以伸进顶栏多少（顶栏是半透明的压暗，伸进去一点不要紧）
const TOP_SPILL := 34.0


## 这个地点用哪些素材（有图的才算）。
static func kinds_for(place: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for k: StringName in GROUPS[PLACES.get(place, DEFAULT_GROUP)]:
		if ResourceLoader.exists(DIR % k):
			out.append(k)
	return out


## 棋盘外框（四个角，和 TacGeom.poly 用同一个下移量）。
static func board_outline(geom: TacGeom, drop: float) -> PackedVector2Array:
	var last := Vector2i(TacticsModel.COLS - 1, TacticsModel.ROWS - 1)
	return PackedVector2Array([
		geom.poly(Vector2i(0, 0), drop)[0], geom.poly(Vector2i(last.x, 0), drop)[1],
		geom.poly(last, drop)[2], geom.poly(Vector2i(0, last.y), drop)[3]])


## 脚底在 y 处时一格多宽：地面上离消失点越远越宽（棋盘外面也照这个透视延伸）。
static func cell_w_at(geom: TacGeom, drop: float, y: float) -> float:
	return geom.near_cell_w * (y - drop - geom.vanish_y) / (geom.near_y - geom.vanish_y)


## 算摆法：返回 [[种类, Rect2], ...]，按脚底从远到近排好。
## top、bottom 是脚底能落的上下界（顶栏下沿、底栏上沿）；sizes 是各种素材图的大小（算高宽比）。
static func layout(geom: TacGeom, drop: float, screen: Vector2, top: float, bottom: float,
		kinds: Array[StringName], sizes: Dictionary, rng: RandomNumberGenerator, marks := true) -> Array:
	var out: Array = []
	if kinds.is_empty():
		return out
	var board: PackedVector2Array = Geometry2D.offset_polygon(board_outline(geom, drop), BOARD_MARGIN)[0]
	# 先定要摆哪几件：组里的轮着抽（抽完一轮再洗），再看要不要加一件打斗痕迹
	var wanted: Array[StringName] = []
	var bag: Array[StringName] = []
	for i in rng.randi_range(COUNT_MIN, COUNT_MAX):
		if bag.is_empty():
			bag.assign(kinds.filter(func(k: StringName) -> bool: return sizes.has(k)))
			if bag.is_empty():
				return out
			# 用自己的随机数洗牌，同一个种子摆法不变
			for j in range(bag.size() - 1, 0, -1):
				var s := rng.randi_range(0, j)
				var t := bag[j]
				bag[j] = bag[s]
				bag[s] = t
		wanted.append(bag.pop_back())
	if marks and rng.randf() < BATTLE_MARK_CHANCE:
		var mark: StringName = BATTLE_MARKS[rng.randi_range(0, BATTLE_MARKS.size() - 1)]
		if sizes.has(mark):
			wanted.append(mark)
	for kind in wanted:
		for attempt in TRIES_EACH:
			var rect := _try_spot(geom, drop, screen, top, bottom, kind, sizes[kind], rng)
			if rect.position.y < top - TOP_SPILL:
				continue
			var box := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
			if not Geometry2D.intersect_polygons(box, board).is_empty():
				continue
			if out.any(func(e: Array) -> bool: return _overlap(e[1], rect) > MAX_OVERLAP \
					or (e[0] == kind and e[1].get_center().distance_to(rect.get_center()) < SAME_KIND_GAP)):
				continue
			out.append([kind, rect])
			break
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1].end.y < b[1].end.y)
	return out


## 随便挑一处脚底，按那里的远近定大小。
static func _try_spot(geom: TacGeom, drop: float, screen: Vector2, top: float, bottom: float,
		kind: StringName, tex: Vector2, rng: RandomNumberGenerator) -> Rect2:
	var foot_y := rng.randf_range(top, bottom)
	var w := cell_w_at(geom, drop, foot_y) * float(WIDTH.get(kind, 1.0))
	var h := w * tex.y / tex.x
	var x := rng.randf_range(-w * OFF_SCREEN, screen.x - w * (1.0 - OFF_SCREEN))
	return Rect2(x, foot_y - h, w, h)


## 两块压住的面积占小的那块多少。
static func _overlap(a: Rect2, b: Rect2) -> float:
	var i := a.intersection(b)
	if i.size.x <= 0.0 or i.size.y <= 0.0:
		return 0.0
	return i.get_area() / minf(a.get_area(), b.get_area())


static var _material: CanvasItemMaterial


## 把摆法铺进 layer（先清空）：每件一张相乘贴图，不接点击。
static func fill(layer: Control, placements: Array) -> void:
	for child in layer.get_children():
		child.queue_free()
	if _material == null:
		_material = CanvasItemMaterial.new()
		_material.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	for e: Array in placements:
		var r: Rect2 = e[1]
		var sprite := TextureRect.new()
		sprite.texture = load(DIR % e[0])
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_SCALE
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite.material = _material
		sprite.position = r.position
		sprite.size = r.size
		layer.add_child(sprite)


## 各种素材图的大小（layout 要用）。
static func sizes_of(kinds: Array[StringName]) -> Dictionary:
	var out := {}
	for k in kinds + BATTLE_MARKS:
		if ResourceLoader.exists(DIR % k):
			out[k] = (load(DIR % k) as Texture2D).get_size()
	return out
