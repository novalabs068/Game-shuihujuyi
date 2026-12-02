class_name SkillShow
extends RefCounted
## 绝招演出：切入画面之后、结算伤害之前的那一段（拔柳树横扫、连环马踏阵、九纹龙过境……）。
## 按绝招名字找专门的演出，没有就按效果和范围用通用的。play 返回 true 表示动作演完了，后面的命中只播受击；
## 返回 false 表示照平常一下一下打（可以配 flavor 给每一下加虎影之类）。

## 绝招名 → 演出
const SHOWS := {
	"倒拔垂杨柳": &"willow", "连环马阵": &"horses", "九纹龙腾": &"dragon", "风雪夜枪": &"snow_spear",
	"旋风卷地": &"whirl", "烈火燎原": &"fire_wave", "轰天雷火": &"cannons", "百步穿杨": &"great_arrow",
	"吹毛断发": &"one_cut", "黄泥冈计": &"jar_mist", "醉倒黄泥": &"jar_mist", "蒙汗药酒": &"powder",
	"五雷天将": &"thunder", "五雷轰顶": &"thunder", "神机伏兵": &"rally", "少华伏兵图": &"rally", "呼风唤雨": &"thunder",
	"妙手回春": &"healing", "银针渡穴": &"healing", "建康医经": &"healing",
	"神行千里": &"wind", "活闪疾奔": &"wind", "纵横之术": &"wind", "快活林宴": &"feast", "擎旗壮威": &"banner",
	"金刚怒目": &"roar", "十字坡伏": &"roar", "妙手空空": &"steal", "穿林追魂箭": &"great_arrow", "清风寨箭诀": &"great_arrow",
	"旱地伏击": &"chain_arrow", "号箭传讯": &"chain_arrow", "朱砂驱邪符": &"talismans", "七星计": &"jar_mist",
	"摸天一击": &"spear", "钩镰枪谱": &"spear", "疯魔禅杖": &"whirl", "横冲直撞": &"charge", "獠牙冲撞": &"charge",
}
## 照平常一下一下打的绝招，每一下加的影子
const FLAVORS := {"景阳伏虎拳": &"tiger", "泰岳争跤": &"tiger"}
const WILLOW := preload("res://art/skill/willow.png")
const CHAIN_HORSE := preload("res://art/skill/chain_horse.png")
## 甲马图横排几帧（四个步态）
const HORSE_FRAMES := 4
const CANNON := preload("res://art/skill/cannon.png")
## 炮口在火炮图里的位置（从底边中点量，像素，炮口朝右）
const CANNON_MUZZLE := Vector2(37, -51)
## 横抡时上下方向压扁多少（斜俯视的地面）
const SWEEP_FLAT := 0.6
const DRAGON := preload("res://art/skill/dragon.png")
const TIGER := preload("res://art/battle/da_chong.png")
## 像素画放大几倍（和人物一样粗细）
const PIXEL := 2.0
const LEAF_GREEN := Color("7fb040")
const FIRE := Color("e0702a")
const SNOW := Color("eef4fa")

var view: BattleView
var me: UnitCard
var targets: Array[UnitCard] = []
## 出手的人朝哪边（好汉朝右 1，敌人朝左 -1）
var f := 1.0


func _init(p_view: BattleView, p_me: UnitCard, p_targets: Array[UnitCard]) -> void:
	view = p_view
	me = p_me
	targets = p_targets
	f = me.facing()


static func flavor(skill: SkillData) -> StringName:
	return FLAVORS.get(skill.display_name, &"")


## 这一招用哪个演出；&"" 是没有（照平常打）。
static func pick(skill: SkillData, melee: bool) -> StringName:
	if SHOWS.has(skill.display_name):
		return SHOWS[skill.display_name]
	if FLAVORS.has(skill.display_name):
		return &""
	match skill.effect:
		SkillData.Effect.HEAL:
			return &"healing"
		SkillData.Effect.TEAM_HASTE:
			return &"wind"
		SkillData.Effect.TEAM_ATK:
			return &"banner"
		SkillData.Effect.SUMMON:
			return &"rally"
		SkillData.Effect.STEAL:
			return &"steal"
		SkillData.Effect.WEAKEN_ALL, SkillData.Effect.STUN_ALL:
			return &"mist"
		SkillData.Effect.ALL_FOES_BURN:
			return &"bombard"
		SkillData.Effect.ALL_FOES, SkillData.Effect.ALL_FOES_SLOW, SkillData.Effect.ALL_FOES_RAGE, SkillData.Effect.ALL_FOES_MULTI:
			return &"slam" if melee else &"thunder"
		SkillData.Effect.TAUNT:
			return &"roar" if skill.power <= 0.0 else &""
	return &""


## 演一遍，演到命中那一刻返回。
func play(skill: SkillData) -> bool:
	var id := pick(skill, me.unit.is_melee())
	# 打人的演出没有人可打（扑空）就不演
	if id == &"" or (targets.is_empty() and not id in [&"healing", &"wind", &"feast", &"banner", &"roar", &"rally", &"thunder", &"steal"]):
		return false
	await call("_show_" + id)
	return id != &"steal"


# --- 公用 ---

func _wait(seconds: float) -> void:
	await view.get_tree().create_timer(seconds).timeout


## 打的这些人正中间的脚底。
func _center() -> Vector2:
	var sum := Vector2.ZERO
	for c in targets:
		sum += c.feet_point()
	return sum / targets.size()


## 这些人里最靠前（离自己最近）的 x。
func _front_x() -> float:
	var x := targets[0].feet_point().x
	for c in targets:
		x = minf(x * f, c.feet_point().x * f) * f
	return x


## 跑到这群人跟前。
func _approach(gap: float) -> Vector2:
	var spot := Vector2(_front_x() - gap * f, _center().y)
	await view.engage(me, spot)
	return spot


## 全屏罩一层颜色，seconds 秒后淡掉。behind 为 true 罩在人物后面（只压暗背景）。
func _tint(color: Color, seconds: float, behind := true, fade := 0.25) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = 0 if behind else 18
	view.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.offset_left = -80
	rect.offset_top = -80
	rect.offset_right = 80
	rect.offset_bottom = 80
	var t := rect.create_tween()
	if behind:
		rect.modulate.a = 0.0
		t.tween_property(rect, "modulate:a", 1.0, 0.12)
	t.tween_interval(seconds)
	t.tween_property(rect, "modulate:a", 0.0, fade)
	t.tween_callback(rect.queue_free)
	return rect


func _flash(strength := 0.8) -> void:
	_tint(Color(InkFx.PAPER, strength), 0.0, false, 0.12)


## 放一张像素画（底边中点对准 at）。
func _picture(tex: Texture2D, at: Vector2, k := PIXEL, layer := 6) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = HdArt.of(tex)
	HdArt.apply_filter(s, s.texture)
	s.centered = false
	s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	s.position = at
	s.scale = Vector2(k * f, k)
	s.z_index = layer
	view.add_child(s)
	return s


func _fade(node: CanvasItem, seconds: float, delay := 0.0) -> void:
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_property(node, "modulate:a", 0.0, seconds)
	t.tween_callback(node.queue_free)


## 给 pic 留残影。
func _echo(pic: Sprite2D, alpha := 0.35) -> void:
	var g := pic.duplicate() as Sprite2D
	g.modulate = Color(0.15, 0.12, 0.1, alpha)
	g.z_index = pic.z_index - 1
	view.add_child(g)
	_fade(g, 0.22)


## 一团往上飘散的气（酒气、药粉、妖风）。
func _mist(at: Vector2, color: Color, amount := 26, wide := 150.0, life := 1.4) -> void:
	var p := InkFx.burst(view, at, color, amount, 10.0, 60.0, Vector2.UP, 90.0, life)
	p.texture = InkFx.soft_dot()
	p.explosiveness = 0.4
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(wide, 40)
	p.gravity = Vector2(0, -50)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 3.0


## 火焰往上蹿。
func _fire(at: Vector2, amount := 22, wide := 50.0, life := 0.6) -> void:
	InkFx.fire(view, at, amount * 3, wide, life)


## 全场往一个方向刮的粒子（风雪、柳叶）。
func _weather(color: Color, amount: int, seconds: float, dir: Vector2, texture: Texture2D = null) -> void:
	var p := CPUParticles2D.new()
	p.position = view.size / 2 - dir * 500.0
	p.z_index = 14
	p.amount = amount
	p.lifetime = 0.9
	p.preprocess = 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(500, 420)
	p.direction = dir
	p.spread = 12.0
	p.initial_velocity_min = 700.0
	p.initial_velocity_max = 1300.0
	p.gravity = Vector2(0, 120)
	p.scale_amount_min = 3.0
	p.scale_amount_max = 7.0
	p.color = color
	if texture != null:
		p.texture = texture
		p.scale_amount_min = 1.2
		p.scale_amount_max = 2.2
		p.angular_velocity_max = 500.0
	view.add_child(p)
	var t := p.create_tween()
	t.tween_interval(seconds)
	t.tween_property(p, "modulate:a", 0.0, 0.3)
	t.tween_callback(p.queue_free)


## 一道折线闪电从天上劈到 at。
func _bolt(at: Vector2) -> void:
	var top := Vector2(at.x + randf_range(-70, 70), -40)
	var pts := PackedVector2Array()
	for k in 10:
		var p := top.lerp(at, k / 9.0)
		if k > 0 and k < 9:
			p.x += randf_range(-34, 34)
		pts.append(p)
	for layer: Array in [[22.0, Color(InkFx.CYAN, 0.35)], [12.0, InkFx.CYAN], [5.0, Color.WHITE]]:
		var line := Line2D.new()
		line.points = pts
		line.width = layer[0]
		line.default_color = layer[1]
		line.z_index = InkFx.LAYER
		view.add_child(line)
		_fade(line, 0.25, 0.08)
	InkFx.ring(view, at, 110.0, InkFx.CYAN)
	InkFx.cracks(view, at, 90.0)
	InkFx.debris(view, at, InkFx.INK, 10, 320.0)


# --- 好汉的绝招 ---

## 鲁智深：跑到阵前，抱住一棵柳树摇松、连根拔起，放平了从身后横抡一圈，从上路扫到下路，柳叶泥土乱飞。
func _show_willow() -> void:
	var spot := _center() - Vector2(255.0 * f, 0)
	await view.engage(me, spot)
	var root := spot + Vector2(84.0 * f, 8)
	# 高清图，按标回的旧像素大小算（见 HdArt）
	var w := HdArt.of(WILLOW).get_width()
	var h := HdArt.of(WILLOW).get_height()
	# 树先长在地上：根埋着，只露上面八成
	var tree := _picture(WILLOW, root, PIXEL, 2)
	tree.region_enabled = true
	var grow := func(k: float) -> void:
		tree.region_rect = Rect2(0, 0, w, h * k)
		tree.offset = Vector2(-w / 2.0, -h * k)
	grow.call(0.8)
	tree.modulate.a = 0.0
	var t := tree.create_tween()
	t.tween_property(tree, "modulate:a", 1.0, 0.15)
	me.pose(0.22, Vector2(14, 4), Vector2(1.08, 0.88), 0.15)
	await _wait(0.18)
	# 抱着摇
	for k in 3:
		var shake := tree.create_tween()
		shake.tween_property(tree, "rotation", 0.05 * (1 if k % 2 == 0 else -1), 0.06)
		me.pose(0.22 + 0.06 * (1 if k % 2 == 0 else -1), Vector2(14, 6), Vector2(1.1, 0.86), 0.06)
		InkFx.debris(view, root + Vector2(0, -h * 1.1), LEAF_GREEN, 7, 160.0, Vector2.DOWN, 90.0, InkFx.leaf())
		InkFx.dust(view, root, Vector2(1 if k % 2 == 0 else -1, -0.4), 5, 0.8)
		await _wait(0.07)
	# 连根拔起
	InkFx.cracks(view, root, 150.0, 1.4)
	InkFx.ring(view, root, 150.0, Color(InkFx.PAPER, 0.8))
	InkFx.debris(view, root, Color("6b4a2c"), 26, 520.0)
	InkFx.dust(view, root, Vector2.UP, 16, 1.5)
	Sfx.play(&"token_slam", 0.0)
	view._shake_screen(12.0)
	var lift := tree.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	lift.tween_method(grow, 0.8, 1.0, 0.12)
	lift.tween_property(tree, "position", root + Vector2(0, -46), 0.24)
	tree.rotation = 0.0
	me.pose(-0.12, Vector2(6, -10), Vector2(0.94, 1.12), 0.2)
	await _wait(0.3)
	# 换成攥着树干下半截：转轴挪到手里，放平了抡到身后
	var grip := h * 0.1
	tree.offset = Vector2(-w / 2.0, -h + grip)
	tree.position += Vector2(0, -grip * PIXEL)
	var hand := me.hit_point() + Vector2(34.0 * f, 10)
	# 树贴着地面转：0 朝正前方，负的朝远处（屏幕上方）。转到远处、近处时按透视缩短
	var aim := func(ang: float) -> void:
		var dir := Vector2(cos(ang) * f, sin(ang) * SWEEP_FLAT)
		tree.rotation = dir.angle() + PI / 2
		tree.scale = Vector2(PIXEL * f, PIXEL * dir.length())
		# 朝远处那半圈被人挡着
		tree.z_index = 2 if sin(ang) < -0.35 else 6
	var start := -2.7
	var down := tree.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	down.tween_property(tree, "position", hand, 0.24)
	down.tween_method(aim, -PI / 2 - 0.3, start, 0.24)
	me.pose(-0.3, Vector2(-20, 0), Vector2(1.04, 0.96), 0.22)
	await _wait(0.32)
	# 从身后经远处横扫过整个前排，扫到哪路哪路挨打
	Sfx.play(&"token_whoosh", 3.0)
	me.pose(0.3, Vector2(30, 2), Vector2(1.12, 0.92), 0.3)
	var pending := targets.duplicate()
	var stop := 0.95
	var ang := start
	var slashed := false
	while ang < stop:
		await view.get_tree().process_frame
		if not tree.is_inside_tree():
			return
		# 越抡越快
		ang = minf(ang + view.get_process_delta_time() * lerpf(5.0, 9.5, inverse_lerp(start, -0.6, minf(ang, -0.6))), stop)
		aim.call(ang)
		if Engine.get_process_frames() % 2 == 0:
			_echo(tree, 0.3)
		if not slashed and ang > -1.2:
			slashed = true
			InkFx.slash(view, hand, 370.0, -1.2, stop, 110.0, Color("56702c"), f < 0, SWEEP_FLAT)
			_weather(LEAF_GREEN, 40, 0.5, Vector2(f, 0.25), InkFx.leaf())
		for u: UnitCard in pending.duplicate():
			var to := (u.feet_point() - Vector2(0, 30) - hand) * Vector2(f, 1.0 / SWEEP_FLAT)
			if ang >= to.angle():
				pending.erase(u)
				InkFx.impact(view, u.hit_point(), false, Color("56702c"))
				InkFx.dust(view, u.feet_point(), Vector2(f, 0.4), 9, 1.3)
				InkFx.debris(view, u.hit_point(), LEAF_GREEN, 14, 420.0, Vector2(f, 0.3), 60.0, InkFx.leaf())
				Sfx.play(&"hit_blunt", 1.0, 0.1)
				view._shake_screen(12.0)
	view._shake_screen(18.0)
	_fade(tree, 0.3, 0.25)
	me.settle(0.5)


## 呼延灼：两匹甲马一上一下，中间绷着一条铁链，从身后贴地冲过对方阵营，链子拦腰扫过一排。
func _show_horses() -> void:
	_tint(Color(0.05, 0.03, 0.02, 0.45), 1.2)
	me.pose(0.0, Vector2(0, -18), Vector2(0.97, 1.08), 0.12)
	Sfx.play(&"skill_drum", 0.0)
	var wide := view.size.x
	var from := wide / 2 - f * (wide / 2 + 220.0)
	var to := wide / 2 + f * (wide / 2 + 420.0)
	var far := _horse(Vector2(from, BattleView.LANE_Y[0] + 4.0), 2.0, 1)
	var near := _horse(Vector2(from, BattleView.LANE_Y[2] + 92.0), 2.5, 7)
	var chain := IronChain.new()
	chain.z_index = 6
	view.add_child(chain)
	var gallop := 1.3
	var pending := targets.duplicate()
	var t := 0.0
	var beat := 0.0
	# 命中之后马还要接着跑出画面，所以奔跑交给补间，这里只盯着链子扫到谁
	var ride := func(k: float) -> void:
		for pair: Array in [[far, 0.0], [near, 0.12]]:
			var horse: Sprite2D = pair[0]
			var phase := k * 7.0 + float(pair[1])
			horse.frame = int(phase * HORSE_FRAMES) % HORSE_FRAMES
			horse.position.x = lerpf(from, to, k)
			horse.offset.y = -horse.texture.get_height() - absf(sin(phase * PI)) * 7.0
		# 链子拴在两匹马的鞍上，中段被风和人拖得往后兜
		chain.hang(far.position + Vector2(-8.0 * f, -86), near.position + Vector2(-8.0 * f, -104), -f * 95.0)
	ride.call(0.0)
	var run := view.create_tween()
	run.tween_method(ride, 0.0, 1.0, gallop)
	run.tween_callback(func() -> void:
		far.queue_free()
		near.queue_free()
		chain.queue_free())
	while not pending.is_empty() and t < gallop:
		await view.get_tree().process_frame
		if not view.is_inside_tree() or not is_instance_valid(chain):
			return
		var step := view.get_process_delta_time()
		t += step
		beat -= step
		if beat <= 0.0:
			beat = 0.09
			for horse: Sprite2D in [far, near]:
				InkFx.dust(view, horse.position + Vector2(-70.0 * f, 0), Vector2(-f, -0.5), 6, 1.2)
				_echo(horse, 0.2)
			view._shake_screen(5.0)
			Sfx.play(&"hit_blunt", -9.0, 0.2)
		for u: UnitCard in pending.duplicate():
			if (chain.x_at(u.hit_point().y) - u.hit_point().x) * f >= 0.0:
				pending.erase(u)
				InkFx.impact(view, u.hit_point(), true, Color("8c8c94"))
				InkFx.debris(view, u.hit_point(), Color("ffd27a"), 16, 520.0, Vector2(f, -0.5), 60.0)
				InkFx.dust(view, u.feet_point(), Vector2(f, -0.3), 10, 1.4)
				InkFx.cracks(view, u.feet_point(), 100.0)
				chain.jolt()
				Sfx.play(&"hit_slash", -2.0, 0.15)
				view._shake_screen(14.0)
	view._shake_screen(18.0)
	me.settle()


## 一匹奔跑的甲马（底边中点在 at）。
func _horse(at: Vector2, k: float, layer: int) -> Sprite2D:
	var s := _picture(CHAIN_HORSE, at, k, layer)
	s.hframes = HORSE_FRAMES
	s.offset.x = -HdArt.of(CHAIN_HORSE).get_width() / float(HORSE_FRAMES) / 2.0
	return s


## 史进：身上九纹龙化成青龙，从背后腾起，游过敌阵一排，他跟着一棍扫到。
func _show_dragon() -> void:
	_tint(Color(0.02, 0.05, 0.08, 0.55), 1.1)
	InkFx.ring(view, me.feet_point(), 150.0, InkFx.CYAN)
	me.pose(0.0, Vector2(0, -24), Vector2(0.95, 1.1), 0.15)
	var c := _center()
	var from := me.hit_point()
	var pic := _picture(DRAGON, from, 0.4, 6)
	pic.offset.y = -HdArt.of(DRAGON).get_height() / 2.0
	pic.modulate = Color(1.2, 1.2, 1.2, 0.0)
	var up := Vector2(lerpf(from.x, c.x, 0.2), 170)
	var t := pic.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(pic, "modulate", Color.WHITE, 0.15)
	t.tween_property(pic, "position", up, 0.34)
	t.tween_property(pic, "scale", Vector2(1.7 * f, 1.7), 0.34)
	t.tween_property(pic, "rotation", -0.35 * f, 0.34)
	Sfx.play(&"token_whoosh", 0.0)
	await _wait(0.4)
	# 俯冲
	var to := Vector2(c.x - 20.0 * f, c.y - 60)
	var dive := pic.create_tween().set_parallel().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	dive.tween_property(pic, "position", to, 0.3)
	dive.tween_property(pic, "rotation", 0.28 * f, 0.22)
	dive.tween_property(pic, "scale", Vector2(2.0 * f, 2.0), 0.3)
	for k in 5:
		await _wait(0.06)
		_echo(pic, 0.35)
	InkFx.slash(view, c - Vector2(190.0 * f, 70), 290.0, -1.0, 1.0, 90.0, Color("2f6f8c"), f < 0, 0.85)
	for u in targets:
		InkFx.ring(view, u.feet_point(), 110.0, InkFx.CYAN)
		InkFx.debris(view, u.hit_point(), Color("2f6f8c"), 12, 420.0, Vector2(f, -0.6))
	Sfx.play(&"hit_crit", 0.0)
	view._shake_screen(16.0)
	var out := pic.create_tween().set_parallel()
	out.tween_property(pic, "position", to + Vector2(420.0 * f, -260), 0.45)
	out.tween_property(pic, "rotation", -0.4 * f, 0.3)
	out.tween_property(pic, "modulate:a", 0.0, 0.45)
	out.chain().tween_callback(pic.queue_free)
	me.settle()


## 林冲：天地一暗、风雪横刮，跑到跟前定一定身，一枪贯穿整路。
func _show_snow_spear() -> void:
	_tint(Color(0.05, 0.09, 0.16, 0.68), 1.25)
	_weather(SNOW, 220, 1.2, Vector2(f, 0.25))
	var first := targets[0]
	await view.engage(me, first.feet_point() - Vector2(150.0 * f, -4))
	me.pose(-0.12, Vector2(-30, 6), Vector2(0.9, 1.03), 0.2)
	# 枪尖一点寒光
	InkFx.ring(view, me.hit_point() + Vector2(40.0 * f, 0), 44.0, SNOW, 1.0, 0.3, 8.0)
	await _wait(0.38)
	_flash(0.4)
	_pierce(Color("5f86b8"), 110.0)
	await _wait(0.05)


## 杜迁等：一枪搠穿一路。
func _show_spear() -> void:
	var first := targets[0]
	await view.engage(me, me.spot_before(first) - Vector2(40.0 * f, 0))
	me.pose(-0.1, Vector2(-26, 6), Vector2(0.9, 1.04), 0.14)
	await _wait(0.18)
	_pierce(InkFx.RED, 64.0)
	await _wait(0.04)


func _pierce(color: Color, width: float) -> void:
	var far := targets[0].hit_point()
	for u in targets:
		if (u.hit_point().x - far.x) * f > 0:
			far = u.hit_point()
	var from := me.hit_point()
	me.pose(0.14, Vector2(70, 0), Vector2(1.24, 0.9), 0.05)
	me.leave_ghost(Color(color, 0.5))
	var to := far + (far - from).normalized() * 200.0
	InkFx.thrust(view, from, to, width, color)
	InkFx.ring(view, far, 100.0, Color(InkFx.PAPER, 0.9), 1.0, 0.3)
	InkFx.dust(view, me.feet_point(), Vector2(-f, -0.3), 12, 1.2)
	Sfx.play(&"skill_draw", 0.0)
	view._shake_screen(14.0)
	me.settle(0.4)


## 李逵、疯魔禅杖：冲进敌阵抡开兵器转成一团旋风。
func _show_whirl() -> void:
	var c := _center()
	await view.engage(me, Vector2(c.x - 30.0 * f, c.y))
	var fig := me.figure()
	for k in 6:
		fig.flip_h = not fig.flip_h
		me.pose(0.0, Vector2(0, -20), Vector2(0.85, 1.06) if k % 2 == 0 else Vector2(1.1, 0.96), 0.06)
		var at := me.feet_point() + Vector2(0, -60)
		InkFx.slash(view, at, 190.0 + k * 22.0, k * 1.3, k * 1.3 + 3.4, 60.0, InkFx.RED if k % 2 == 0 else InkFx.OCHRE, false, 0.42)
		InkFx.slash(view, at, 170.0 + k * 22.0, k * 1.3 + PI, k * 1.3 + PI + 3.2, 50.0, InkFx.RED, false, 0.42)
		InkFx.dust(view, me.feet_point(), Vector2(1 if k % 2 == 0 else -1, -0.2), 8, 1.2)
		Sfx.play(&"arrow", -4.0, 0.2)
		view._shake_screen(5.0 + k)
		await _wait(0.085)
	InkFx.ring(view, me.feet_point(), 300.0, Color(InkFx.PAPER, 0.8))
	me.settle(0.4)


## 秦明：跃起一棒砸在阵前，火浪贴地一路烧过去。
func _show_fire_wave() -> void:
	_tint(Color(0.16, 0.03, 0.0, 0.5), 1.1)
	var spot := await _approach(170.0)
	_fire(me.feet_point(), 18, 40.0)
	await me.strike(&"heavy", 0)
	var ground := spot + Vector2(80.0 * f, 0)
	InkFx.cracks(view, ground, 200.0, 1.2)
	InkFx.ring(view, ground, 220.0, FIRE)
	Sfx.play(&"hit_blunt", 3.0)
	view._shake_screen(16.0)
	var far := ground.x
	for u in targets:
		far = maxf(far * f, u.feet_point().x * f) * f
	for k in 6:
		var x := lerpf(ground.x, far + 40.0 * f, k / 5.0)
		for y: float in [-95.0, 0.0, 95.0]:
			_fire(Vector2(x + y * -0.5 * f, ground.y + y), 9, 44.0, 0.75)
		view._shake_screen(5.0)
		await _wait(0.055)
	me.settle(0.3)


## 凌振：举火绳一挥，阵后推出一排火炮，从上到下依次开火，炮弹平着飞过去炸开。
func _show_cannons() -> void:
	_tint(Color(0.1, 0.03, 0.0, 0.45), 2.6)
	me.pose(-0.14, Vector2(-6, -8), Vector2(0.96, 1.06), 0.15)
	Sfx.play(&"skill_drum", 0.0)
	var guns: Array[Sprite2D] = []
	var spots: Array[Vector2] = []
	for lane in BattleView.LANE_Y.size():
		var x := BattleView.GRID_BACK_X + (1 - lane) * BattleView.LANE_SKEW - 112.0
		var spot := Vector2(x if f > 0 else view.size.x - x, BattleView.LANE_Y[lane] + BattleView.FEET_DROP + 6.0)
		var gun := _picture(CANNON, spot - Vector2(420.0 * f, 0), 1.7 + 0.25 * lane, 1 + lane)
		guns.append(gun)
		spots.append(spot)
		var roll := gun.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		roll.tween_interval(0.07 * lane)
		roll.tween_property(gun, "position", spot, 0.55)
		# 车轮颠一颠
		var bump := gun.create_tween().set_loops(4)
		bump.tween_property(gun, "rotation", 0.035, 0.07)
		bump.tween_property(gun, "rotation", -0.02, 0.07)
	for k in 5:
		await _wait(0.12)
		for gun in guns:
			InkFx.dust(view, gun.position - Vector2(30.0 * f, 0), Vector2(-f, -0.4), 4, 0.9)
		Sfx.play(&"hit_blunt", -16.0, 0.2)
	for gun in guns:
		gun.rotation = 0.0
		# 引线冒火星
		InkFx.debris(view, gun.position + Vector2(-34.0 * f, -33) * gun.scale.y, Color("ffd27a"), 14, 170.0)
	await _wait(0.3)
	# 挥火绳：放
	me.pose(0.2, Vector2(16, 0), Vector2(1.08, 0.95), 0.07)
	# 每门炮打离自己这一路最近的人；人多就多打几发，人少的炮也一起轰向同一个人
	var shots := maxi(targets.size(), guns.size())
	var order := targets.duplicate()
	order.sort_custom(func(a: UnitCard, b: UnitCard) -> bool: return a.feet_point().y < b.feet_point().y)
	for k in shots:
		var target: UnitCard = order[k * order.size() / shots]
		var g := clampi(k * guns.size() / shots, 0, guns.size() - 1)
		_fire_gun(guns[g], spots[g], target, k * 0.13)
	await _wait(0.13 * (shots - 1) + 0.34)
	_flash(0.4)
	view._shake_screen(22.0)
	for k in guns.size():
		_fade(guns[k], 0.4, 0.5)
	me.settle(0.4)


## 凌振的普攻：从身后推出一门炮到脚前，挥火绳打一发；炮弹打中那一刻返回，炮自己退场。
func one_cannon() -> void:
	var target := targets[0]
	var home := me.feet_point() + Vector2(46.0 * f, 16)
	var gun := _picture(CANNON, home - Vector2(190.0 * f, 0), 1.6, 9)
	gun.modulate.a = 0.0
	var roll := gun.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	roll.tween_property(gun, "position", home, 0.3)
	roll.parallel().tween_property(gun, "modulate:a", 1.0, 0.1)
	me.pose(-0.14, Vector2(-8, -4), Vector2(0.96, 1.05), 0.2)
	InkFx.dust(view, home - Vector2(80.0 * f, 0), Vector2(-f, -0.4), 6, 0.9)
	Sfx.play(&"hit_blunt", -16.0, 0.2)
	await _wait(0.32)
	# 引线冒火星
	InkFx.debris(view, home + Vector2(-34.0 * f, -33) * gun.scale.y, Color("ffd27a"), 10, 150.0)
	me.pose(0.16, Vector2(8, 0), Vector2(1.06, 0.96), 0.06)
	await _wait(0.1)
	_fade(gun, 0.3, 0.55)
	me.settle(0.35)
	await _fire_gun(gun, home, target, 0.0)


## 一门炮开一炮：炮口喷火冒烟、炮身后坐，炮弹低平地飞到 target 脚边炸开。
func _fire_gun(gun: Sprite2D, home: Vector2, target: UnitCard, delay: float) -> void:
	if delay > 0.0:
		await _wait(delay)
	if not is_instance_valid(gun) or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var muzzle := home + CANNON_MUZZLE * gun.scale
	# 后坐
	var kick := gun.create_tween()
	kick.tween_property(gun, "position", home - Vector2(34.0 * f, 0), 0.05)
	kick.parallel().tween_property(gun, "rotation", -0.09 * f, 0.05)
	kick.tween_property(gun, "position", home, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	kick.parallel().tween_property(gun, "rotation", 0.0, 0.25)
	# 炮口的火和烟
	for layer: Array in [[70.0, 46.0, FIRE], [46.0, 30.0, Color("f8e090")]]:
		var blaze := Polygon2D.new()
		blaze.polygon = PackedVector2Array([Vector2(-6, -10), Vector2(layer[0] * 0.5, -layer[1] * 0.5), Vector2(layer[0] * 0.55, -8), Vector2(layer[0] * 1.5, -2), Vector2(layer[0] * 0.55, 8), Vector2(layer[0] * 0.5, layer[1] * 0.5), Vector2(-6, 10)])
		blaze.color = layer[2]
		blaze.position = muzzle
		blaze.rotation = -0.12 * f
		blaze.scale = Vector2(f, 1)
		blaze.z_index = 16
		view.add_child(blaze)
		_fade(blaze, 0.12, 0.05)
	InkFx.debris(view, muzzle, Color("ffd27a"), 14, 520.0, Vector2(f, -0.2), 25.0)
	var smoke := InkFx.burst(view, muzzle + Vector2(16.0 * f, 0), Color(0.82, 0.78, 0.72, 0.3), 14, 60.0, 260.0, Vector2(f, -0.15), 24.0, 1.1)
	smoke.texture = InkFx.soft_dot()
	smoke.damping_min = 180.0
	smoke.damping_max = 320.0
	smoke.gravity = Vector2(0, -50)
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.8
	Sfx.play(&"token_slam", 1.0, 0.1)
	view._shake_screen(10.0)
	await Projectile.fly(view, muzzle, target.feet_point() - Vector2(0, 20), &"shell", 34.0, 0.3)
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	_explode(target)


## 没有专门演出的火烧全体：一发发炮弹抛过去，落在每个人脚下炸开。
func _show_bombard() -> void:
	_tint(Color(0.1, 0.03, 0.0, 0.4), 1.2)
	await me.shoot()
	for k in targets.size():
		_shell(targets[k], k * 0.08)
	await _wait(0.5 + (targets.size() - 1) * 0.08)
	_flash(0.4)
	view._shake_screen(20.0)


func _shell(target: UnitCard, delay: float) -> void:
	await _wait(delay)
	Sfx.play(&"arrow", -6.0, 0.2)
	await Projectile.fly(view, me.muzzle_point(), target.feet_point(), &"throw", 150.0, 0.48)
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	_explode(target)


## 炮弹在 target 脚下炸开。
func _explode(target: UnitCard) -> void:
	# 爆炸序列帧后面一大段是残烟，加快放完
	FxSprite.spawn(view, "explosion", target.feet_point() + Vector2(0, 10), 1.15)._fps = 66.0
	_fire(target.feet_point(), 20, 46.0)
	InkFx.debris(view, target.feet_point(), InkFx.INK, 14, 520.0)
	InkFx.ring(view, target.feet_point(), 140.0, FIRE)
	Sfx.play(&"hit_blunt", 2.0, 0.1)
	view._shake_screen(8.0)


## 花荣：拉满弓，箭尖聚光、柳叶飘过，一箭化成一道长虹。
func _show_great_arrow() -> void:
	_tint(Color(0.03, 0.04, 0.05, 0.62), 1.1)
	_weather(LEAF_GREEN, 26, 0.9, Vector2(f, 0.2), InkFx.leaf())
	me.pose(-0.14, Vector2(-20, 0), Vector2(0.95, 1.05), 0.25)
	var tip := me.muzzle_point()
	for k in 3:
		var ring := Line2D.new()
		ring.width = 5.0
		ring.default_color = Color("f0c060")
		ring.closed = true
		ring.z_index = InkFx.LAYER
		for j in 32:
			ring.add_point(Vector2(cos(TAU * j / 32), sin(TAU * j / 32)) * 90.0)
		ring.position = tip
		view.add_child(ring)
		var t := ring.create_tween()
		t.tween_property(ring, "scale", Vector2(0.1, 0.1), 0.26)
		t.tween_callback(ring.queue_free)
		await _wait(0.12)
	await _wait(0.12)
	me.pose(0.1, Vector2(16, 0), Vector2(1.08, 0.96), 0.05)
	Sfx.play(&"arrow", 2.0)
	Sfx.play(&"skill_draw", -2.0)
	_flash(0.35)
	InkFx.ring(view, tip, 80.0, InkFx.PAPER, 1.0, 0.25)
	var to := targets[0].hit_point()
	InkFx.thrust(view, tip, to + (to - tip).normalized() * 260.0, 80.0, InkFx.OCHRE)
	await Projectile.fly(view, tip, to, &"arrow", 0.0, 0.1)
	view._shake_screen(12.0)
	me.settle(0.3)


## 朱贵：一支响箭在敌阵里连跳。
func _show_chain_arrow() -> void:
	await me.shoot()
	var from := me.muzzle_point()
	for u in targets:
		Sfx.play(&"arrow", -2.0, 0.15)
		await Projectile.fly(view, from, u.hit_point(), &"arrow", 0.0, 0.14)
		InkFx.ring(view, u.hit_point(), 60.0, InkFx.PAPER, 1.0, 0.25)
		u.flash()
		from = u.hit_point()


## 杨志：四下一黑，人从对手身边一闪而过，收刀，对手身上才裂开一道白线。
func _show_one_cut() -> void:
	var u := targets[0]
	_tint(Color(0.02, 0.02, 0.02, 0.8), 1.15)
	me.pose(-0.2, Vector2(-24, 6), Vector2(1.06, 0.9), 0.15)
	await _wait(0.3)
	for k in 3:
		me.leave_ghost(Color(0.1, 0.1, 0.1, 0.6))
	Sfx.play(&"skill_draw", 2.0)
	var behind := u.feet_point() + Vector2((u.body_width() * 0.5 + 60.0) * f, 6)
	await view.engage(me, behind)
	me.pose(0.1, Vector2.ZERO, Vector2(1.04, 0.94), 0.06)
	await _wait(0.3)
	var at := u.hit_point()
	var dir := Vector2(1.0 * f, -0.55).normalized()
	var line := PackedVector2Array([at - dir * 230.0, at, at + dir * 230.0])
	InkFx.stroke(view, line, 26.0, InkFx.PAPER, true, 1.6)
	_flash(0.5)
	InkFx.ring(view, at, 120.0, InkFx.PAPER, 1.0, 0.3)
	view._shake_screen(12.0)
	await _wait(0.05)
	me.settle(0.3)


## 吴用、白胜：一坛酒扔进敌阵，碎开一地，酒气漫上来。
func _show_jar_mist() -> void:
	await me.shoot()
	Sfx.play(&"arrow", -6.0)
	var c := _center()
	await Projectile.fly(view, me.muzzle_point(), c + Vector2(0, -20), &"jar", 130.0, 0.55)
	Sfx.play(&"hit_blunt", 0.0)
	InkFx.debris(view, c + Vector2(0, -20), Color("7a5230"), 22, 460.0)
	InkFx.debris(view, c + Vector2(0, -20), Color("cfe0e8"), 18, 380.0)
	InkFx.ring(view, c, 220.0, Color("d8c890"))
	view._shake_screen(8.0)
	for u in targets:
		_mist(u.feet_point(), Color(0.86, 0.78, 0.5, 0.5), 18, 60.0)
	await _wait(0.5)


## 计策类：一片墨云漫过敌阵。
func _mist_cloud(color: Color) -> void:
	for u in targets:
		_mist(u.feet_point(), color, 20, 60.0)
	await _wait(0.45)


func _show_mist() -> void:
	me.pose(0.0, Vector2(0, -10), Vector2(0.97, 1.06), 0.15)
	InkFx.ring(view, me.feet_point(), 130.0, InkFx.INK)
	await _wait(0.2)
	await _mist_cloud(Color(0.1, 0.08, 0.09, 0.6))
	me.settle()


## 孙二娘：酒坛在三个人头上一个个砸开，蒙汗药粉呛一脸。
func _show_powder() -> void:
	await me.shoot()
	var from := me.muzzle_point()
	for u in targets:
		Sfx.play(&"arrow", -6.0, 0.15)
		await Projectile.fly(view, from, u.hit_point(), &"jar", 70.0, 0.24)
		Sfx.play(&"hit_blunt", -4.0, 0.15)
		InkFx.debris(view, u.hit_point(), Color("7a5230"), 12, 360.0)
		_mist(u.hit_point(), Color(0.95, 0.93, 0.85, 0.65), 14, 34.0, 1.1)
		u.flash()
		from = u.hit_point()
	await _wait(0.1)


## 公孙胜等：祭起符、天色一黑、天雷劈下。有敌人就劈敌人，召将的劈在身前。
func _show_thunder() -> void:
	_tint(Color(0.02, 0.03, 0.08, 0.72), 1.3)
	me.pose(0.0, Vector2(0, -22), Vector2(0.95, 1.1), 0.2)
	InkFx.ring(view, me.feet_point(), 130.0, InkFx.CYAN)
	InkFx.ring(view, me.feet_point(), 80.0, Color("f0c060"), 0.32, 0.6)
	_mist(Vector2(view.size.x / 2, 60), Color(0.05, 0.05, 0.08, 0.8), 30, 520.0, 1.5)
	await _wait(0.42)
	var spots: Array[Vector2] = []
	for u in targets:
		spots.append(u.feet_point())
	if spots.is_empty():
		spots.append(me.feet_point() + Vector2(110.0 * f, 10))
	for at in spots:
		_bolt(at)
		_flash(0.3)
		Sfx.play(&"hit_crit", -2.0, 0.1)
		view._shake_screen(10.0)
		await _wait(0.09)
	me.settle(0.3)


## 朱砂符：一把黄符撒出去，每人贴一张，烧起来。
func _show_talismans() -> void:
	me.pose(0.0, Vector2(0, -16), Vector2(0.96, 1.08), 0.15)
	InkFx.ring(view, me.feet_point(), 120.0, InkFx.OCHRE)
	await _wait(0.2)
	for u in targets:
		Projectile.fly(view, me.muzzle_point(), u.hit_point(), &"talisman", 0.0, 0.34)
	Sfx.play(&"arrow", -2.0)
	await _wait(0.34)
	for u in targets:
		_fire(u.feet_point(), 20, 36.0)
		InkFx.ring(view, u.hit_point(), 70.0, FIRE, 1.0, 0.3)
	view._shake_screen(8.0)
	me.settle()


## 召伏兵：擂一通鼓，旗号一展。
func _show_rally() -> void:
	me.pose(0.0, Vector2(0, -20), Vector2(0.96, 1.1), 0.15)
	Sfx.play(&"skill_drum", 0.0)
	for k in 2:
		InkFx.ring(view, me.feet_point(), 150.0 + k * 60.0, Color("f0c060"))
		await _wait(0.16)
	me.settle()


## 疗伤：脚下一圈青玉光，药叶往上飘。
func _show_healing() -> void:
	me.pose(0.0, Vector2(0, -14), Vector2(0.97, 1.06), 0.15)
	for c in _allies():
		InkFx.ring(view, c.feet_point(), 90.0, InkFx.JADE, 0.32, 0.6)
		var p := InkFx.burst(view, c.feet_point(), Color("8fc08a"), 14, 60.0, 180.0, Vector2.UP, 16.0, 1.1)
		p.texture = InkFx.leaf()
		p.explosiveness = 0.3
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(50, 10)
		p.scale_amount_min = 1.2
		p.scale_amount_max = 2.0
		p.angle_max = 360.0
	await _wait(0.35)
	me.settle()


## 神行：每个自己人脚下刮起几道疾风。
func _show_wind() -> void:
	me.pose(0.2, Vector2(10, 0), Vector2(1.06, 0.95), 0.12)
	Sfx.play(&"token_whoosh", -2.0)
	for k in 3:
		for c in _allies():
			var y := c.feet_point().y - randf_range(8, 130)
			var x := c.feet_point().x
			var bow := randf_range(-16, 16)
			InkFx.stroke(view, PackedVector2Array([Vector2(x - 120.0 * f, y), Vector2(x - 20.0 * f, y + bow), Vector2(x + 110.0 * f, y - bow * 0.5)]), 14.0, Color("dfeef0") if k % 2 == 0 else InkFx.CYAN, false)
			InkFx.dust(view, c.feet_point(), Vector2(-f, -0.2), 4, 0.8)
		await _wait(0.1)
	me.settle()


## 施恩：摆酒，酒坛抛给自己人，豪气上来。
func _show_feast() -> void:
	await me.shoot()
	for c in _allies():
		if c != me:
			Projectile.fly(view, me.muzzle_point(), c.hit_point(), &"jar", 110.0, 0.4)
	await _wait(0.42)
	Sfx.play(&"hit_blunt", -8.0)
	for c in _allies():
		InkFx.ring(view, c.feet_point(), 90.0, InkFx.OCHRE)
		InkFx.debris(view, c.hit_point(), Color("e8c878"), 10, 240.0)


## 郁保四：大旗一挥，红绸似的一笔扫过全队。
func _show_banner() -> void:
	Sfx.play(&"skill_drum", 0.0)
	me.pose(-0.25, Vector2(-10, -10), Vector2(0.96, 1.08), 0.15)
	await _wait(0.18)
	me.pose(0.25, Vector2(12, 0), Vector2(1.08, 0.95), 0.1)
	Sfx.play(&"token_whoosh", 0.0)
	InkFx.slash(view, me.hit_point() + Vector2(0, -20), 180.0, -2.8, 0.2, 120.0, InkFx.RED, f < 0, 0.7)
	for c in _allies():
		InkFx.ring(view, c.feet_point(), 95.0, InkFx.RED)
	await _wait(0.25)
	me.settle()


## 宋万、张青：往前一站，一声大喝。
func _show_roar() -> void:
	me.pose(-0.1, Vector2(-8, 0), Vector2(0.95, 1.08), 0.15)
	await _wait(0.17)
	me.pose(0.16, Vector2(18, 0), Vector2(1.14, 1.0), 0.08)
	Sfx.play(&"skill_drum", 2.0)
	InkFx.cracks(view, me.feet_point(), 130.0)
	InkFx.dust(view, me.feet_point(), Vector2.UP, 12, 1.2)
	for k in 3:
		InkFx.ring(view, me.hit_point() + Vector2(0, -20), 150.0 + k * 70.0, InkFx.OCHRE if k % 2 == 0 else InkFx.PAPER, 0.8, 0.45)
		view._shake_screen(8.0)
		await _wait(0.1)
	me.settle()


## 时迁：化一团烟不见了，从对手身边冒出来摸一把，再跳回来。
func _show_steal() -> void:
	var foe: UnitCard = targets[0] if not targets.is_empty() else view.target_card()
	if foe == null:
		return
	FxSprite.spawn(view, "poof", me.feet_point() + Vector2(0, -40), 2.0)
	me.figure().modulate.a = 0.0
	await view.engage(me, foe.feet_point() + Vector2((foe.body_width() * 0.4 + 46.0) * f, 8))
	me.figure().modulate.a = 1.0
	FxSprite.spawn(view, "poof", me.feet_point() + Vector2(0, -40), 1.6)
	me.pose(-0.2, Vector2(-30, 0), Vector2(1.08, 0.96), 0.06)
	InkFx.thrust(view, me.hit_point(), foe.hit_point(), 18.0, InkFx.OCHRE)
	Sfx.play(&"arrow", -4.0)
	await _wait(0.1)
	me.settle(0.2)


## 野猪：埋头从头冲到尾。
func _show_charge() -> void:
	me.pose(0.1, Vector2(-30, 4), Vector2(1.1, 0.84), 0.2)
	for k in 3:
		InkFx.dust(view, me.feet_point(), Vector2(-f, -0.3), 8, 1.0)
		await _wait(0.1)
	Sfx.play(&"token_whoosh", 0.0)
	var c := _center()
	await view.engage(me, Vector2(c.x + 30.0 * f, c.y))
	for u in targets:
		InkFx.dust(view, u.feet_point(), Vector2(f, -0.5), 10, 1.3)
	InkFx.ring(view, c, 220.0, Color(InkFx.PAPER, 0.85))
	InkFx.cracks(view, c, 180.0)
	view._shake_screen(16.0)
	me.settle(0.3)


## 通用的近战群攻：跳进阵里一砸，一圈震开。
func _show_slam() -> void:
	var c := _center()
	await view.engage(me, Vector2(c.x - 60.0 * f, c.y))
	await me.strike(&"heavy", 0)
	Sfx.play(&"hit_blunt", 2.0)
	InkFx.cracks(view, c, 240.0, 1.2)
	for k in 2:
		InkFx.ring(view, c, 200.0 + k * 110.0, Color(InkFx.PAPER, 0.85))
	for u in targets:
		InkFx.dust(view, u.feet_point(), Vector2.UP, 9, 1.2)
	view._shake_screen(18.0)
	me.settle(0.3)


func _allies() -> Array[UnitCard]:
	return view.cards_of(me.unit.side)


# --- 每一下加的影子 ---

## 武松：每一拳身后扑出一只虎影。
static func strike_shadow(p_view: BattleView, card: UnitCard, kind: StringName, step: int) -> void:
	if kind != &"tiger":
		return
	var dir := card.facing()
	var s := Sprite2D.new()
	s.texture = HdArt.of(TIGER)
	HdArt.apply_filter(s, s.texture)
	s.scale = Vector2(3.2 * dir, 3.2)
	s.position = card.hit_point() + Vector2(-90.0 * dir, -50 - step * 14)
	s.rotation = -0.35 * dir
	s.modulate = Color(1.1, 0.75, 0.4, 0.0)
	s.z_index = maxi(card.z_index - 1, 0)
	p_view.add_child(s)
	var t := s.create_tween().set_parallel()
	t.tween_property(s, "modulate:a", 0.75, 0.06)
	t.tween_property(s, "position", s.position + Vector2(170.0 * dir, 40), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(s, "rotation", 0.1 * dir, 0.3)
	t.tween_property(s, "modulate:a", 0.0, 0.24).set_delay(0.14)
	t.chain().tween_callback(s.queue_free)


## 连环马中间那条铁链：一环扣一环，中段往后兜；撞到人会抖一下。
class IronChain:
	extends Node2D

	const LINK := 17.0
	const DARK := Color("1a1512")
	const IRON := Color("74747c")
	const SHINE := Color("c4c4cc")
	var _a := Vector2.ZERO
	var _b := Vector2.ZERO
	var _sag := 0.0
	var _jolt := 0.0

	## 两头拴在 a、b，中段往旁边兜 sag 像素。
	func hang(a: Vector2, b: Vector2, sag: float) -> void:
		_a = a
		_b = b
		_sag = sag
		queue_redraw()

	func jolt() -> void:
		_jolt = 1.0

	func _process(delta: float) -> void:
		_jolt = move_toward(_jolt, 0.0, delta * 4.0)

	func _point(k: float) -> Vector2:
		var wave := sin(k * 22.0 + Time.get_ticks_msec() * 0.03) * (2.0 + 9.0 * _jolt) * sin(k * PI)
		return _a.lerp(_b, k) + Vector2(_sag * sin(k * PI) + wave, 0)

	## 链子在屏幕这个高度的 x。
	func x_at(y: float) -> float:
		return _point(clampf(inverse_lerp(_a.y, _b.y, y), 0.0, 1.0)).x

	func _draw() -> void:
		var length := 0.0
		for i in 20:
			length += _point(i / 20.0).distance_to(_point((i + 1) / 20.0))
		var n := maxi(2, int(length / LINK))
		for i in n:
			var p := _point((i + 0.5) / n)
			var along := (_point((i + 1.0) / n) - _point(float(i) / n)).angle()
			draw_set_transform(p, along, Vector2.ONE)
			if i % 2 == 0:
				# 正面看的环
				draw_rect(Rect2(-13, -8, 26, 16), DARK, false, 8.0)
				draw_rect(Rect2(-13, -8, 26, 16), IRON, false, 4.0)
				draw_line(Vector2(-11, -9), Vector2(9, -9), SHINE, 2.0)
			else:
				# 侧过来的环
				draw_line(Vector2(-14, 0), Vector2(14, 0), DARK, 10.0)
				draw_line(Vector2(-12, 0), Vector2(12, 0), IRON, 6.0)
				draw_line(Vector2(-11, -1), Vector2(9, -1), SHINE, 2.0)
		draw_set_transform(Vector2.ZERO)
