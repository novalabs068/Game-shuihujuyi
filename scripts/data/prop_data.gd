class_name PropData
extends Resource
## 俯视场景里的一个大物件（建筑、门楼）。图的底边中点对齐 cell 这一格的底边中点。
## 挡不挡路由文字地图决定（建筑底下的格子写成 H 或 #）。

## 建筑（酒店、客栈、城门……）和摆件（树、井、摊子……）是高清插画，不是像素图：图按占地宽度的
## HD_SCALE 倍画，摆进场景时缩回去（平板约 2 倍屏上刚好一比一）。出图见 tools/building_hd.py。
## 一格格拼起来的城墙件也是高清图，由 tools/city_wall_hd.py 出（同样在 art/props）。
const HD_DIRS: Array[String] = ["res://art/buildings/", "res://art/props/"]
const HD_SCALE := 6

@export var texture: Texture2D
@export var cell: Vector2i
## 再微调的偏移（画面像素）
@export var offset: Vector2


## 图是不是高清的建筑、摆件图（见 HD_SCALE）
static func is_hd(tex: Texture2D) -> bool:
	if tex == null:
		return false
	for dir in HD_DIRS:
		if tex.resource_path.begins_with(dir):
			return true
	return false


## 图在场景里占多大，按像素图的像素算（再乘 LocationView.PIXEL_SCALE 就是画面上的大小）
func art_size() -> Vector2:
	return texture.get_size() / (HD_SCALE if is_hd(texture) else 1)
