class_name PartyTrail
extends RefCounted
## 主角走过的脚印：随行的好汉按「隔多远」踩着脚印走，转弯、绕墙都和主角走同一条路，不会穿墙。
## 只记位置，不管画面，方便测试。

## 走过的点，最新的在最前面
var points: PackedVector2Array = []
## 只记这么长，再早的丢掉
var max_length: float


func _init(start: Vector2, p_max_length: float) -> void:
	max_length = p_max_length
	points.append(start)


## 主角走到了 pos。
func push(pos: Vector2) -> void:
	if pos.is_equal_approx(points[0]):
		return
	points.insert(0, pos)
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
		if total >= max_length:
			points.resize(i + 1)
			return


## 脚印一共多长。
func length() -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	return total


## 沿着脚印往回走 distance 远的地方；脚印不够长就是最早的那个点。
func at(distance: float) -> Vector2:
	var left := distance
	for i in range(1, points.size()):
		var seg := points[i].distance_to(points[i - 1])
		if left <= seg:
			return points[i - 1].lerp(points[i], left / seg)
		left -= seg
	return points[points.size() - 1]
