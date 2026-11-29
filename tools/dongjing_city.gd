extends SceneTree
## 把汴梁街市改得像座都城：城墙里的草地换成夯土院子、小路换成石板街，空地上添几排铺面房。
## world_gen.gd 重新生成以后要再跑一遍（改过了再跑就什么也不做）：
##
##     godot --headless --path . --script res://tools/dongjing_city.gd

const PATH := "res://data/scenes/dongjing_street.tres"
const HOUSES := "res://art/pixel/buildings/"
## 城墙里面（不含墙）
const INSIDE := Rect2i(29, 25, 54, 30)
## 相国寺院墙里面，不动
const TEMPLE := Rect2i(65, 38, 19, 9)
## 新铺面：[图名, 占地]（图的底边中点对齐占地最下一排的正中）
const SHOPS := [
	["cha_fang", Rect2i(49, 29, 4, 3)],
	["yao_pu", Rect2i(67, 47, 4, 3)], ["bu_zhuang", Rect2i(72, 47, 4, 3)], ["liang_pu", Rect2i(77, 47, 4, 3)],
	["cai_lou", Rect2i(48, 42, 4, 3)], ["cha_fang", Rect2i(79, 29, 4, 3)], ["liang_pu", Rect2i(60, 50, 4, 3)],
	["yao_pu", Rect2i(67, 51, 4, 3)], ["zhai_yuan", Rect2i(77, 51, 5, 3)], ["bu_zhuang", Rect2i(40, 51, 4, 3)],
	# 北街铺面背后的一排宅院
	["zhai_yuan", Rect2i(49, 25, 5, 3)], ["zhai_yuan", Rect2i(59, 25, 5, 3)], ["zhai_yuan", Rect2i(66, 25, 5, 3)], ["zhai_yuan", Rect2i(73, 25, 5, 3)],
]


func _initialize() -> void:
	var sd: SceneData = load(PATH)
	for p in sd.props:
		if p.texture.resource_path.ends_with("cai_lou.png"):
			print("已经改过了")
			quit()
			return
	var rows: Array = []
	for line in sd.rows():
		rows.append(line.split(""))
	for y in range(INSIDE.position.y, INSIDE.end.y):
		for x in range(INSIDE.position.x, INSIDE.end.x):
			if TEMPLE.has_point(Vector2i(x, y)):
				continue
			if rows[y][x] == ",":
				rows[y][x] = "_"
			elif rows[y][x] == ".":
				rows[y][x] = ","
	var have: Array[Vector2i] = []
	for p in sd.props:
		have.append(p.cell)
	for shop: Array in SHOPS:
		var r: Rect2i = shop[1]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				rows[y][x] = "H"
		var cell := Vector2i(r.position.x + r.size.x / 2, r.end.y - 1)
		if cell in have:
			continue
		var p := PropData.new()
		p.texture = load(HOUSES + String(shop[0]) + ".png")
		p.cell = cell
		# 占地是双数格宽时，正中在两格之间
		p.offset = Vector2(-24 if r.size.x % 2 == 0 else 0, 0)
		sd.props.append(p)
	# 树脚下留一圈草
	for y in range(INSIDE.position.y, INSIDE.end.y):
		for x in range(INSIDE.position.x, INSIDE.end.x):
			if rows[y][x] != "T" or TEMPLE.has_point(Vector2i(x, y)):
				continue
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if INSIDE.has_point(Vector2i(x + dx, y + dy)) and rows[y + dy][x + dx] == ",":
						rows[y + dy][x + dx] = "."
	var lines := PackedStringArray()
	for row: Array in rows:
		lines.append("".join(row))
	sd.layout = "\n".join(lines)
	var err := ResourceSaver.save(sd, PATH)
	print("汴梁街市：%s" % error_string(err))
	quit()
