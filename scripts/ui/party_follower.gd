class_name PartyFollower
extends RefCounted
## 场景里跟着主角走的一位好汉：没起步时站在原地，主角走出一段后踩着脚印跟上（见 PartyTrail）；
## 打坐时按 route 走到篝火边。只管自己怎么走，寻路交给 LocationView。

## 前后两人隔多远（一格 48）
const SPACING := 54.0
## 落后了、要赶上时比主角快多少
const CATCH_UP := 1.4

var id: StringName
var actor: MapActor
## 排第几个（从 1 起）
var slot: int
## 已经踩着脚印走了
var following := false
## 没踩脚印时要走的路（起步跟上、走到篝火边）
var route: Array[Vector2] = []
## 走完 route 后朝着哪个横坐标（篝火）；INF 是不用转身
var look_at_x := INF


func _init(p_id: StringName, p_actor: MapActor, p_slot: int) -> void:
	id = p_id
	actor = p_actor
	slot = p_slot


## 离主角多远（沿着脚印量）。
func gap() -> float:
	return slot * SPACING


## 走一步：先走完 route，再去脚印上自己的位置。
func walk(trail: PartyTrail, speed: float, delta: float) -> void:
	var budget := speed * CATCH_UP * delta
	var before := actor.position
	while not route.is_empty() and budget > 0.0:
		var d := actor.position.distance_to(route[0])
		actor.position = actor.position.move_toward(route[0], budget)
		budget -= d
		if budget >= 0.0:
			route.remove_at(0)
	if following and route.is_empty() and budget > 0.0:
		actor.position = actor.position.move_toward(trail.at(gap()), budget)
	var moved := actor.position - before
	var walking := moved.length() > 0.01
	if walking != actor.moving:
		actor.moving = walking
	if absf(moved.x) > 0.2:
		actor.facing_left = moved.x < 0
	if following:
		look_at_x = INF
	elif route.is_empty() and look_at_x != INF:
		actor.facing_left = look_at_x < actor.position.x
