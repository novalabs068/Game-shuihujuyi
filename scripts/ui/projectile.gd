class_name Projectile
extends Node2D
## 远程出手飞出去的东西，从 from 飞到 to，到了就删掉。样子：
## arrow 箭、throw 暗器飞石、talisman 符纸（道士）、ink 墨气（用计的文人）、needle 银针（治疗）、jar 酒坛（抛物线、打着转）。

const ARROW_COLOR := Color("e8dcc0")
const STONE_COLOR := Color("3a3430")
const JAR := preload("res://art/skill/jar.png")
## 飞行速度（像素 / 秒）和最短时间：远处飞得久一点
const SPEED := 2600.0
const MIN_SECONDS := 0.14

var style: StringName = &"arrow"
var _time := 0.0
## 酒坛的高清图。要自己拿着：HdArt 只留弱引用，临时取来画完就被回收，画出来是白块
var _jar: Texture2D


## 在 parent 里从 from 飞到 to，飞到时返回。arc > 0 是抛物线，数值是最高点抬多少像素；seconds 不填按距离算。
static func fly(parent: Node, from: Vector2, to: Vector2, p_style: StringName, arc := 0.0, seconds := 0.0) -> void:
	var p := Projectile.new()
	p.style = p_style
	p.position = from
	p.rotation = (to - from).angle()
	p.z_index = 16
	HdArt.apply_filter(p, JAR)
	p.scale = Vector2(1.6, 1.6)
	parent.add_child(p)
	if seconds <= 0.0:
		seconds = maxf(from.distance_to(to) / SPEED, MIN_SECONDS)
	if arc <= 0.0 and p_style in [&"arrow", &"throw", &"needle"]:
		# 身后拖一道墨色的风
		var pts := PackedVector2Array()
		for k in 9:
			pts.append(from.lerp(to, k / 8.0))
		var trail := InkFx.stroke(parent, pts, 9.0, Color(InkFx.PAPER, 0.55), false)
		trail.head_time = seconds
		trail.z_index = 14
	var t := p.create_tween()
	if arc > 0.0:
		t.tween_method(func(k: float) -> void: p.position = from.lerp(to, k) + Vector2(0, -arc * 4.0 * k * (1.0 - k)), 0.0, 1.0, seconds)
		if p_style != &"shell":
			t.parallel().tween_property(p, "rotation", p.rotation + TAU * 1.5 * signf(to.x - from.x), seconds)
	else:
		t.tween_property(p, "position", to, seconds)
	await t.finished
	p.queue_free()


## 这个人扔出去的是什么。
static func style_of(u: UnitData) -> StringName:
	if u.attack_style == &"arrow":
		return &"arrow"
	if u.role == UnitData.Role.TAOIST:
		return &"talisman" if u.attack_style == &"throw" else &"ink"
	if u.role == UnitData.Role.HEALER:
		return &"needle"
	return &"throw"


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	match style:
		&"arrow":
			# 箭杆、箭头、尾羽
			draw_line(Vector2(-44, 0), Vector2(12, 0), Color("2a2018"), 6.0)
			draw_line(Vector2(-42, 0), Vector2(10, 0), ARROW_COLOR, 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(26, 0), Vector2(6, -8), Vector2(6, 8)]), Color("2a2018"))
			draw_colored_polygon(PackedVector2Array([Vector2(22, 0), Vector2(8, -5), Vector2(8, 5)]), Color("d8d8e0"))
			for side: float in [-1.0, 1.0]:
				draw_line(Vector2(-32, 0), Vector2(-44, 8 * side), Color("be3226"), 4.0)
				draw_line(Vector2(-38, 0), Vector2(-50, 8 * side), Color("be3226"), 4.0)
		&"talisman":
			# 一张黄符，上面几笔朱砂，拖着青光
			for k in 4:
				draw_circle(Vector2(-16 - k * 14, sin(_time * 30 + k) * 5), 9.0 - k * 2, Color(InkFx.CYAN, 0.4 - k * 0.08))
			draw_rect(Rect2(-20, -10, 40, 20), InkFx.INK)
			draw_rect(Rect2(-18, -8, 36, 16), Color("e8c45c"))
			draw_line(Vector2(-13, 0), Vector2(13, 0), InkFx.RED, 2.5)
			for x: float in [-8.0, 0.0, 8.0]:
				draw_line(Vector2(x, -5), Vector2(x + 2, 5), InkFx.RED, 2.0)
		&"ink":
			for k in 5:
				draw_circle(Vector2(-k * 13, sin(_time * 26 + k * 1.3) * 5), 15.0 - k * 2.6, Color(InkFx.INK, 0.9 - k * 0.14))
			draw_circle(Vector2(2, -2), 6.0, InkFx.CYAN)
		&"needle":
			for y: float in [-7.0, 0.0, 7.0]:
				draw_line(Vector2(-24, y), Vector2(14, y), Color(InkFx.INK, 0.9), 4.0)
				draw_line(Vector2(-22, y), Vector2(14, y), Color("e6f0ea"), 2.0)
		&"shell":
			# 炮弹：乌黑的铁球，拖着火和烟
			for k in 5:
				draw_circle(Vector2(-12 - k * 11, sin(_time * 40 + k) * 3), 9.0 - k * 1.5, Color(Color("e0702a") if k < 2 else Color("6a6058"), 0.75 - k * 0.12))
			draw_circle(Vector2.ZERO, 11.0, InkFx.INK)
			draw_circle(Vector2.ZERO, 9.0, STONE_COLOR)
			draw_circle(Vector2(-3, -3), 3.0, Color(1, 1, 1, 0.4))
		&"jar":
			if _jar == null:
				_jar = HdArt.of(JAR)
			var jar := _jar
			draw_texture_rect(jar, Rect2(-jar.get_width() / 1.6, -jar.get_height() / 1.6, jar.get_width() * 1.25, jar.get_height() * 1.25), false)
		_:
			draw_circle(Vector2.ZERO, 10.0, InkFx.INK)
			draw_circle(Vector2.ZERO, 8.0, STONE_COLOR)
			draw_circle(Vector2(-2, -2), 3.0, Color(1, 1, 1, 0.35))
