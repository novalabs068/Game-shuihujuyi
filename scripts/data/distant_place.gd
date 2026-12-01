class_name DistantPlace
extends Resource
## 大地图上还没开放的地点：淡墨小景画在底图里，这里只记名字和位置（写字、点了提示「日后可去」）。
## 由 tools/map_compose.py 按 tools/map_places.json 写进 data/maps/ch1.tres；开放后改成 LocationData。

@export var id: StringName
@export var display_name: String
## 一级州府、二级县和山寨、三级村店：字的大小，看全图只写一级
@export_range(1, 3) var level := 1
@export var map_position: Vector2
