class_name InkFx
extends Node2D
## 程序画的水墨战斗特效：毛笔刀光、枪芒、墨星、震地裂纹、冲击圈、扬尘、落叶。
## 刀光是一笔「写」出来的：笔头先走，笔尾跟着收，用毛笔笔触贴图（art/ui/brush_stroke.png）铺在弧线上，
## 底下一层墨、中间一层颜色、芯子一线宣纸白。放完自己删掉。

const INK := Color("1a1512")
const RED := Color("b02a1e")
const OCHRE := Color("ce963e")
const PAPER := Color("f8ecce")
const JADE := Color("48806a")
const CYAN := Color("8fe3f0")
const BRUSH := preload("res://art/ui/brush_stroke.png")
## 一笔由几段折线拼成
const STEPS := 28
## 特效画在人物（1～3 层）和腰牌（4 层）上面、飘字（20 层）下面
const LAYER := 15

## 笔头走完一笔、停住、笔尾收完各要几秒
var head_time := 0.08
var hold_time := 0.05
var tail_time := 0.22
var _points := PackedVector2Array()
var _lines: Array[Line2D] = []
var _time := 0.0


## 沿 points 写一笔。width 是最粗处，color 是中间那层颜色；core 为 false 时不画白芯（纯墨）。
static func stroke(parent: Node, points: PackedVector2Array, width: float, color: Color, core := true, speed := 1.0) -> InkFx:
	var fx := InkFx.new()
	fx._points = points
	fx.z_index = LAYER
	fx.head_time /= speed
	fx.tail_time /= speed
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 0.05))
	taper.add_point(Vector2(0.65, 1.0))
	taper.add_point(Vector2(0.9, 0.7))
	taper.add_point(Vector2(1.0, 0.0))
	var layers: Array = [[width * 1.3, Color(INK, 0.92)], [width, color]]
	if core:
		layers.append([width * 0.34, PAPER])
	for layer: Array in layers:
		var line := Line2D.new()
		line.width = layer[0]
		line.default_color = layer[1]
		line.width_curve = taper
		line.texture = BRUSH
		line.texture_mode = Line2D.LINE_TEXTURE_STRETCH
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		fx._lines.append(line)
		fx.add_child(line)
	parent.add_child(fx)
	fx._trace()
	return fx


## 一道弧形刀光。at 是弧心，radius 弧的半径，from、to 是起止角（弧度，0 朝右、负的朝上），flat 把弧压扁（透视）；
## flip 时左右翻转（朝左的出手），turn 整道弧再转多少。
static func slash(parent: Node, at: Vector2, radius: float, from: float, to: float, width: float, color: Color, flip := false, flat := 0.75, turn := 0.0) -> InkFx:
	var pts := PackedVector2Array()
	for k in STEPS + 1:
		var ang := lerpf(from, to, float(k) / STEPS)
		var p := (Vector2(cos(ang), sin(ang) * flat) * radius).rotated(turn)
		pts.append(at + Vector2(-p.x if flip else p.x, p.y))
	return stroke(parent, pts, width, color)


## 一道直刺的枪芒，两边带几丝疾风线。
static func thrust(parent: Node, from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for k in 13:
		pts.append(from.lerp(to, k / 12.0))
	stroke(parent, pts, width, color, true, 1.5)
	var side := (to - from).normalized().orthogonal()
	for k in 4:
		var off := side * randf_range(0.5, 1.5) * width * (1 if k % 2 == 0 else -1)
		var a := from.lerp(to, randf_range(0.1, 0.4)) + off
		var b := from.lerp(to, randf_range(0.6, 0.95)) + off * 0.6
		stroke(parent, PackedVector2Array([a, a.lerp(b, 0.5), b]), 6.0, Color(INK, 0.8), false, 1.5)


## 命中处炸开的墨星：一圈长短不齐的短笔触往外射，大的（暴击）多一层朱红。
static func impact(parent: Node, at: Vector2, big: bool, color := RED) -> void:
	var n := 9 if big else 6
	var start := randf() * TAU
	for k in n:
		var ang := start + TAU * k / n + randf_range(-0.25, 0.25)
		var dir := Vector2(cos(ang), sin(ang))
		var r0 := 14.0 if big else 10.0
		var r1 := randf_range(80, 135) if big else randf_range(46, 78)
		stroke(parent, PackedVector2Array([at + dir * r0, at + dir * lerpf(r0, r1, 0.5), at + dir * r1]), 17.0 if big else 11.0, PAPER if k % 3 == 0 else color, false, 1.3)
	ring(parent, at, 90.0 if big else 52.0, Color(PAPER, 0.9), 1.0, 0.22)


## 往外扩的一圈（冲击波）。flat < 1 时是贴在地上的扁圈。
static func ring(parent: Node, at: Vector2, radius: float, color: Color, flat := 0.32, seconds := 0.4, width := 12.0) -> void:
	var line := Line2D.new()
	line.width = width
	line.default_color = color
	line.closed = true
	line.z_index = LAYER - 1
	for k in 40:
		line.add_point(Vector2(cos(TAU * k / 40), sin(TAU * k / 40) * flat) * radius)
	line.position = at
	line.scale = Vector2(0.15, 0.15)
	parent.add_child(line)
	var t := line.create_tween().set_parallel()
	t.tween_property(line, "scale", Vector2.ONE, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(line, "width", 1.0, seconds)
	t.tween_property(line, "modulate:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(line.queue_free)


## 地面裂开几道墨缝（重兵器砸地、拔树）。
static func cracks(parent: Node, at: Vector2, radius: float, seconds := 0.7) -> void:
	var root := Node2D.new()
	root.position = at
	# 贴在地上：画在人物下面
	root.z_index = 0
	parent.add_child(root)
	for k in 7:
		var ang := TAU * k / 7 + randf_range(-0.3, 0.3)
		var dir := Vector2(cos(ang), sin(ang) * 0.32)
		var line := Line2D.new()
		line.width = 7.0
		line.default_color = Color(INK, 0.9)
		var taper := Curve.new()
		taper.add_point(Vector2(0, 1))
		taper.add_point(Vector2(1, 0.1))
		line.width_curve = taper
		var r := radius * randf_range(0.6, 1.0)
		for s in 5:
			var p := dir * r * s / 4.0
			if s > 0:
				p += Vector2(randf_range(-10, 10), randf_range(-4, 4))
			line.add_point(p)
		root.add_child(line)
	root.scale = Vector2(0.3, 0.3)
	var t := root.create_tween()
	t.tween_property(root, "scale", Vector2.ONE, 0.08).set_ease(Tween.EASE_OUT)
	t.tween_interval(seconds * 0.5)
	t.tween_property(root, "modulate:a", 0.0, seconds * 0.5)
	t.tween_callback(root.queue_free)


## 一团扬尘往 dir 方向散开。
static func dust(parent: Node, at: Vector2, dir: Vector2, amount := 10, size_k := 1.0) -> void:
	var p := burst(parent, at, Color(0.74, 0.67, 0.56, 0.5), amount * 2, 50.0 * size_k, 220.0 * size_k, dir, 60.0, 0.5)
	p.gravity = Vector2(0, -60)
	p.damping_min = 160.0
	p.damping_max = 260.0
	p.scale_amount_min = 4.0 * size_k
	p.scale_amount_max = 11.0 * size_k
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(24, 5) * size_k


## 一蓬碎屑（土块、木屑、柳叶、墨点）飞出去再落下。
static func debris(parent: Node, at: Vector2, color: Color, amount: int, speed: float, dir := Vector2.UP, spread := 70.0, texture: Texture2D = null) -> CPUParticles2D:
	var p := burst(parent, at, color, amount, speed * 0.4, speed, dir, spread, 0.9)
	p.gravity = Vector2(0, 900)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 9.0
	if texture != null:
		p.texture = texture
		p.scale_amount_min = 1.2
		p.scale_amount_max = 2.2
		p.angular_velocity_min = -400.0
		p.angular_velocity_max = 400.0
		p.angle_max = 360.0
		p.gravity = Vector2(0, 320)
		p.damping_min = 60.0
		p.damping_max = 120.0
		p.lifetime = 1.3
	return p


## 像素火苗往上蹿；loop 为 true 一直烧（身上着火的状态），要自己删。
static func fire(parent: Node, at: Vector2, amount: int, wide: float, life: float, loop := false) -> CPUParticles2D:
	var p := burst(parent, at, Color.WHITE, amount, 50.0, 250.0, Vector2.UP, 16.0, life)
	p.explosiveness = 0.0 if loop else 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(wide, 12)
	p.scale_amount_min = 5.0
	p.scale_amount_max = 12.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0.25))
	p.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color("f8e090"), Color("f0982c"), Color("d4481e"), Color("7c1c12"), Color(0.12, 0.07, 0.05, 0.0)])
	p.color_ramp = ramp
	p.one_shot = not loop
	return p


## 一次性爆开的粒子，放完自己删掉。
static func burst(parent: Node, at: Vector2, color: Color, amount: int, speed_min: float, speed_max: float, dir: Vector2, spread: float, life: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = at
	p.z_index = LAYER - 1
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.gravity = Vector2.ZERO
	p.color = color
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


## 柳叶形的小贴图（程序画，像素风）。
static func leaf() -> Texture2D:
	if _leaf_tex == null:
		var img := Image.create(9, 4, false, Image.FORMAT_RGBA8)
		for x in 9:
			for y in 4:
				var half := 2.0 * (1.0 - absf(x - 4.0) / 5.0)
				if absf(y - 1.5) <= half:
					img.set_pixel(x, y, Color.WHITE if y < 2 else Color(0.72, 0.72, 0.72))
		_leaf_tex = ImageTexture.create_from_image(img)
	return _leaf_tex

static var _leaf_tex: Texture2D
static var _dot_tex: Texture2D


## 边缘发虚的圆点（扬尘、酒气、烟）。
static func soft_dot() -> Texture2D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 48
		tex.height = 48
		_dot_tex = tex
	return _dot_tex


func _process(delta: float) -> void:
	_time += delta
	if _time >= head_time + hold_time + tail_time:
		queue_free()
		return
	_trace()


## 按现在的时间画出这一笔露出来的那一段。
func _trace() -> void:
	var head := clampf(_time / head_time, 0.05, 1.0)
	head = 1.0 - (1.0 - head) * (1.0 - head)
	var tail := clampf((_time - head_time - hold_time) / tail_time, 0.0, 1.0)
	modulate.a = 1.0 - tail * tail
	var shown := PackedVector2Array()
	for k in 17:
		shown.append(_sample(lerpf(tail * 0.8, head, k / 16.0)))
	for line in _lines:
		line.points = shown


func _sample(t: float) -> Vector2:
	var x := clampf(t, 0.0, 1.0) * (_points.size() - 1)
	var i := mini(int(x), _points.size() - 2)
	return _points[i].lerp(_points[i + 1], x - i)
