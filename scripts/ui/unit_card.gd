class_name UnitCard
extends Control
## 战场上的一个人：放大的像素小人站在地上（脚下有影子），脚下一块纸色腰牌（身份印、名字、血条、怒气条、状态），
## 头顶一个小圆标：敌人下一步普攻「攻」、放绝招「技」，好汉被敌人绝招瞄准时「危」。点击时发出 tapped。
## 敌人脸朝左（小人翻转）。轮到谁出手谁往前站一步、脚下亮金圈；被选中的目标脚下亮红圈。
## 动作都是程序做的：待机起伏；近战跑到对手跟前，按兵器出招（劈、刺、跳起来砸、连拳、扑咬），打完跳回原位；
## 远程原地拉弓、甩手；挨打闪白后仰、倒地、胜利跳一下。

signal tapped(card: UnitCard)

## 整个人（含名牌）占的大小
const CARD_SIZE := Vector2(190, 272)
const FIGURE_HEIGHT := 206.0
const ACTIVE_SHIFT := 30.0
## 脚下腰牌：纸色底、墨色字，敌人名字朱红
const PLATE_WIDTH := 130.0
## 精简腰牌（战棋格子小）：平时只有职业小标 + 血条、怒气条这么宽；轮到出手、被瞄准时才展开写名字
const PLATE_WIDTH_SMALL := 64.0
const PLATE_PAPER := Color("eee4cd")
const PLATE_INK := Color("2a2420")
const PLATE_RED := Color("b0261e")
## 余血白条：掉血后停这么久再开始缩，缩这么久
const GHOST_HOLD := 0.35
const GHOST_DRAIN := 0.45
const GHOST_WHITE := Color("fffaf0")
## 血条的底槽：深墨色，红条和白条在纸色腰牌上才看得清
const HP_TRACK := Color("3a2f26")
## 头顶意图小圆标的直径
const INTENT_SIZE := 34
## 像素小人放大几倍（按整数放大，像素才不糊）；太高放不下时少放一倍
const PIXEL_SCALE := 4
## 待机时上下起伏的像素数和一个来回的秒数
const IDLE_BOB := 4.0
const DISSOLVE := preload("res://scripts/ui/shaders/ink_dissolve.gdshader")
const IDLE_PERIOD := 1.6
const FLASH := preload("res://scripts/ui/shaders/hit_flash.gdshader")
## 跑向对手的速度（像素 / 秒），一趟最短、最长几秒；跑回来也用这个
const RUN_SPEED := 2000.0
const RUN_SECONDS := Vector2(0.14, 0.26)
## 跑动时每隔多少秒留一道残影
const GHOST_EVERY := 0.035
## 站到对手跟前时，两人中间留多宽（按两人的身宽算）
const REACH_RATIO := 0.42
## 出去打人时画在所有人和腰牌上面
const AWAY_LAYER := 5
## 脚底在这个人自己坐标里的位置（立绘底边中点）
const FEET := Vector2(CARD_SIZE.x / 2, FIGURE_HEIGHT)
## 飘字：上一行飘出去不到这么久（毫秒）又来一行，就往上错开一行，最多错开几行再从头来
const POPUP_STACK_MS := 450
const POPUP_ROW := 56.0
const POPUP_ROWS := 3
## 还活着时血条至少显示满血的这么多（3%）
const MIN_HP_SLIVER := 0.03

## 飘字错开：上一行飘字的时刻（毫秒）、这是第几行
var _popup_ms := -100000
var _popup_row := 0
var unit: BattleUnit
var home_position := Vector2.ZERO
## 腰牌样式（setup 之前设）：0 完整（身份印、职业、名字、血条、怒气、状态）；1 精简（职业 + 两条，出手、被瞄准时显示名字）；
## 2 只有两条（没有纸底，出手、被瞄准时显示名字）
var plate_mode := 0

var _figure: TextureRect
## 身上贴的是像素小人（化墨着色器按像素格子化开）；高清小人、版画立绘都不是
var _figure_pixel := false
var _plate: PanelContainer
var _name_label: Label
var _hp_bar: ProgressBar
## 血条后面的白条：掉血时停一下再慢慢跟上，看得出刚掉了多少
var _hp_ghost: ProgressBar
var _ghost_tween: Tween
## 画面上显示的血量和是否已倒下：播到命中、倒下那一刻才变（模型里早就算完了）
var _shown_hp := 0
var _shown_dead := false
var _status_label: Label
var _rage_bar: ProgressBar
var _bubble: PanelContainer
var _bubble_label: Label
var _active := false
var _targeted := false
## 挂在身上的状态特效（眩晕的星星、减攻的黑气）
var _overlays: Dictionary[String, FxSprite] = {}
## 身上着火的火苗
var _flames: CPUParticles2D
## 远近：后排的人画小一点（1 = 最前排）
var _depth := 1.0
var _idle: Tween
var _fallen := false
## 小人朝右为正方向：好汉 1、敌人 -1
var _facing := 1.0
## 离开自己的格子、跑到对手跟前了
var away := false
## 整个人的位移（跑动、归位）和身体的姿势（出招、挨打）各用一条补间，新的来了先停旧的
var _travel: Tween
var _pose: Tween
## 出门前站的层次，回来还原
var _home_layer := 0


func setup(p_unit: BattleUnit) -> void:
	unit = p_unit
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	var enemy := unit.side == BattleUnit.Side.ENEMY

	_figure = TextureRect.new()
	_figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_figure.flip_h = enemy
	_facing = -1.0 if enemy else 1.0
	_figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_figure)
	var sprite := HdArt.of(unit.data.battle_sprite if unit.data.battle_sprite != null else unit.data.map_sprite)
	if sprite != null:
		# 小人按整数倍放大，底边中点对齐脚底（高清图已标回旧像素大小，倍数照旧算）
		_figure.texture = sprite
		_figure_pixel = not HdArt.is_hd(sprite)
		_figure.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _figure_pixel else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# 高清战斗小人是按 2 倍高度切的，所以少放大一半；大家像素粗细一样，高矮就和原图一样（野兽矮一截）
		var k := PIXEL_SCALE / 2 if unit.data.battle_sprite != null else PIXEL_SCALE
		while k > 1 and sprite.get_height() * k > FIGURE_HEIGHT + 24:
			k -= 1
		_figure.size = Vector2(sprite.get_width(), sprite.get_height()) * k
	else:
		# 还没有像素小人的：用版画立绘，按比例缩进框里
		var art := unit.data.portrait if unit.data.portrait != null else unit.data.bust
		_figure.texture = art
		var aspect := float(art.get_width()) / art.get_height() if art != null else 1.0
		var h := minf(FIGURE_HEIGHT, CARD_SIZE.x / aspect)
		_figure.size = Vector2(h * aspect, h)
	_figure.position = Vector2((CARD_SIZE.x - _figure.size.x) / 2, FIGURE_HEIGHT - _figure.size.y)
	_figure.pivot_offset = Vector2(_figure.size.x / 2, _figure.size.y)
	var flash_material := ShaderMaterial.new()
	flash_material.shader = FLASH
	flash_material.set_shader_parameter("pixel_art", sprite != null)
	_figure.material = flash_material

	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.position = Vector2((CARD_SIZE.x - PLATE_WIDTH) / 2, FIGURE_HEIGHT + 4)
	_plate.size = Vector2(PLATE_WIDTH, 0)
	_plate.custom_minimum_size.x = PLATE_WIDTH
	# 腰牌画在所有人上面（人物 1～3 层），前排的人不会挡住后排的名字和血条
	_plate.z_as_relative = false
	_plate.z_index = 4
	add_child(_plate)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_plate.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	v.add_child(top)
	if IdentitySeal.COLORS.has(unit.data.rarity) and plate_mode == 0:
		top.add_child(IdentitySeal.make(unit.data.rarity, 18))
	# 职业小标：敌我都显示，看一眼就知道谁克谁
	if plate_mode < 2:
		top.add_child(UiKit.role_tag(unit.data, 12))
	# 腰牌上的名字、状态、头顶小圆标都用毛笔字（毛笔字看着小一圈，字号放大一点）
	_name_label = UiKit.brush_label("", 18, _name_color())
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.clip_text = true
	top.add_child(_name_label)
	# 血条：白色的「余血」条垫在下面，红条叠在上面（红条底色透明）
	var hp_row := Control.new()
	hp_row.custom_minimum_size.y = 5
	v.add_child(hp_row)
	_hp_ghost = _bar(GHOST_WHITE, 5)
	var track := UiKit.box(HP_TRACK, Color(0, 0, 0, 0), 0, 1)
	track.set_content_margin_all(0)
	_hp_ghost.add_theme_stylebox_override("background", track)
	hp_row.add_child(_hp_ghost)
	_hp_ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_bar = _bar(PLATE_RED, 5)
	_hp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	hp_row.add_child(_hp_bar)
	_hp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shown_hp = unit.hp
	_shown_dead = not unit.is_alive()
	_hp_ghost.max_value = unit.max_hp
	_hp_ghost.value = unit.hp
	_rage_bar = _bar(UiKit.RAGE, 3)
	v.add_child(_rage_bar)
	_status_label = UiKit.brush_label("", 15, PLATE_RED)
	_status_label.clip_text = true
	v.add_child(_status_label)

	# 头顶的意图小圆标
	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.z_index = 6
	_bubble.custom_minimum_size = Vector2(INTENT_SIZE, INTENT_SIZE)
	add_child(_bubble)
	_bubble_label = UiKit.brush_label("", 21, PLATE_PAPER)
	_bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bubble.add_child(_bubble_label)
	_bubble.visible = false
	UiKit.ignore_mouse(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	refresh()
	_start_idle()


## 收起脚下的腰牌（编队页只看人和站位，名字另写）。
func hide_plate() -> void:
	_plate.visible = false


## 命中、回血播到这一刻：红条立刻变，白条（掉血时）停一下再跟上。
func show_hp(hp: int) -> void:
	var before := _shown_hp
	_shown_hp = hp
	_hp_ghost.max_value = unit.max_hp
	if _ghost_tween != null and _ghost_tween.is_valid():
		_ghost_tween.kill()
	if hp < before:
		_ghost_tween = create_tween()
		_ghost_tween.tween_interval(GHOST_HOLD)
		_ghost_tween.tween_property(_hp_ghost, "value", float(hp), GHOST_DRAIN).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	else:
		_hp_ghost.value = hp
	refresh()


## 倒下播到这一刻。
func mark_dead() -> void:
	_shown_dead = true
	refresh()


func refresh() -> void:
	var dead := _shown_dead
	_name_label.text = unit.display_name()
	_hp_bar.max_value = unit.max_hp
	# 还活着就至少留一丝红，只剩一两点血时不会看着像空了
	_hp_bar.value = maxf(_shown_hp, unit.max_hp * MIN_HP_SLIVER) if _shown_hp > 0 else 0.0
	_rage_bar.max_value = BattleUnit.RAGE_MAX
	_rage_bar.value = unit.rage
	_status_label.text = " ".join(unit.status_tags())
	_status_label.visible = _status_label.text != "" and plate_mode == 0
	if plate_mode > 0:
		var named := _active or _targeted
		_name_label.visible = named
		var w := PLATE_WIDTH if named else PLATE_WIDTH_SMALL
		_plate.custom_minimum_size.x = w
		_plate.size.x = w
		_plate.position.x = (CARD_SIZE.x - w) / 2
	var border := PLATE_INK
	if _active:
		border = UiKit.GOLD
	elif _targeted and not dead:
		border = PLATE_RED
	var plate_style := UiKit.box(PLATE_PAPER, border, 3 if (_active or _targeted) else 2, 3)
	if plate_mode == 2 and not (_active or _targeted):
		plate_style = UiKit.box(Color(0.1, 0.08, 0.06, 0.55), Color(0, 0, 0, 0), 0, 2)
	plate_style.content_margin_left = 6
	plate_style.content_margin_right = 6
	plate_style.content_margin_top = 2
	plate_style.content_margin_bottom = 4
	_plate.add_theme_stylebox_override("panel", plate_style)
	_plate.reset_size()
	if dead:
		_bubble.visible = false
		modulate = Color(0.55, 0.55, 0.55, 0.45)
		if not _fallen:
			_fall()
	else:
		modulate = Color.WHITE
	_sync_overlay("stunned", not dead and unit.stun_turns > 0, Vector2(FEET.x, 40), 2.2)
	var weakened := unit.buffs.any(func(b: BattleUnit.Buff) -> bool: return b.atk_bonus < 0.0 or b.spd_bonus < 0.0)
	_sync_overlay("cursed", not dead and weakened, FEET, 2.4)
	var burning := not dead and unit.burn_turns > 0
	if burning and _flames == null:
		_flames = InkFx.fire(self, FEET + Vector2(0, -14), 26, 34.0 * _depth, 0.55, true)
	elif not burning and _flames != null:
		_flames.queue_free()
		_flames = null
	queue_redraw()


## 名字颜色（腰牌是纸色底）：我方墨色，敌人朱红。
func _name_color() -> Color:
	return PLATE_INK if unit.side == BattleUnit.Side.PLAYER else PLATE_RED


## 状态特效：该有就挂上（循环播），没有了就摘掉。

func _sync_overlay(name: String, on: bool, at: Vector2, k: float) -> void:
	if on and not _overlays.has(name):
		_overlays[name] = FxSprite.spawn(self, name, at, k, false, 1)
	elif not on and _overlays.has(name):
		_overlays[name].stop()
		_overlays.erase(name)


func _draw() -> void:
	# 脚下一团晕开的墨影；轮到出手亮金圈，被选中亮红圈
	var ring := Color(0, 0, 0, 0)
	if _active:
		ring = Color(UiKit.GOLD, 0.55)
	elif _targeted and unit.is_alive():
		ring = Color(UiKit.DAMAGE, 0.55)
	draw_set_transform(FEET + Vector2(0, -6), 0.0, Vector2(_depth, 0.28 * _depth))
	for i in 5:
		draw_circle(Vector2.ZERO, 82.0 - i * 13.0, Color(0.05, 0.04, 0.03, 0.09 + i * 0.03))
	if ring.a > 0.0:
		draw_arc(Vector2.ZERO, 76, 0, TAU, 48, ring, 12.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 远近：后排的人按 k 缩小（以脚底为中心），影子跟着缩。
func set_depth(k: float) -> void:
	_depth = k
	_figure.scale = Vector2(k, k)
	queue_redraw()


func set_active(on: bool) -> void:
	_active = on
	if not away:
		_move_to(_rest_position(), 0.15)
	refresh()


func set_targeted(on: bool) -> void:
	_targeted = on
	refresh()


func place(pos: Vector2) -> void:
	home_position = pos
	if not away:
		_stop(_travel)
		position = _rest_position()


## 在自己格子里该站的位置（轮到出手时往前一步）。
func _rest_position() -> Vector2:
	var shift := ACTIVE_SHIFT if unit.side == BattleUnit.Side.PLAYER else -ACTIVE_SHIFT
	return home_position + Vector2(shift if _active else 0.0, 0)


func _move_to(pos: Vector2, seconds: float) -> Tween:
	_stop(_travel)
	_travel = create_tween()
	_travel.tween_property(self, "position", pos, seconds)
	return _travel


func _stop(t: Tween) -> void:
	if t != null and t.is_valid():
		t.kill()


## 头顶的小圆标：一个字（攻、技、晕、危），danger 时朱红底；空字就藏起来。
func set_intent(mark: String, danger: bool) -> void:
	_bubble.visible = mark != "" and unit.is_alive()
	if not _bubble.visible:
		return
	_bubble_label.text = mark
	var style := UiKit.box(PLATE_RED if danger else Color(0.13, 0.1, 0.09, 0.92), PLATE_PAPER, 2, INTENT_SIZE / 2)
	style.set_content_margin_all(0)
	_bubble.add_theme_stylebox_override("panel", style)
	_bubble.size = Vector2(INTENT_SIZE, INTENT_SIZE)
	_bubble.position = Vector2((CARD_SIZE.x - INTENT_SIZE) / 2, FIGURE_HEIGHT - _figure.size.y * _depth - INTENT_SIZE - 6)


## 命中点：胸口（特效、飘字都对着这里）。
func hit_point() -> Vector2:
	return position + Vector2(CARD_SIZE.x / 2, FIGURE_HEIGHT - _figure.size.y * _depth * 0.45)


func feet_point() -> Vector2:
	return position + FEET


## 人像在战场上占的范围（按远近缩放后，脚底对齐）：别人的名牌压在这里面就淡下去。
func body_rect() -> Rect2:
	var w := body_width()
	var h := _figure.size.y * _depth
	var feet := feet_point()
	return Rect2(feet.x - w * 0.35, feet.y - h * 0.92, w * 0.7, h * 0.92)


## 名牌在战场上占的范围。
func plate_rect() -> Rect2:
	return Rect2(position + _plate.position, _plate.size)


## 名牌压着站在前面的人：淡下去（PLATE_FADED），露出那人的身子。用 self_modulate，不碰上场下场时名牌的淡入淡出。
const PLATE_FADED := 0.6


func set_plate_faded(on: bool) -> void:
	_plate.self_modulate.a = PLATE_FADED if on else 1.0
	for c in _plate.get_children():
		(c as CanvasItem).modulate.a = PLATE_FADED if on else 1.0


## 人像现在画多宽（按远近缩放后）。
func body_width() -> float:
	return _figure.size.x * _depth


## 打 target 该站在哪：对手跟前、脚底和他齐平。
func spot_before(target: UnitCard) -> Vector2:
	var gap := (body_width() + target.body_width()) * REACH_RATIO + 34.0
	return target.feet_point() - Vector2(gap * _facing, 0)


## 跑到 feet（脚底位置）：身子前倾、脚下扬尘、身后留残影，到了才返回。
func run_to(feet: Vector2) -> void:
	_pause_idle()
	var to := feet - FEET
	if not away:
		away = true
		_home_layer = z_index
	z_index = AWAY_LAYER
	# 出去打人时收起腰牌和意图，免得盖住对手的
	create_tween().tween_property(_plate, "modulate:a", 0.0, 0.08)
	_bubble.modulate.a = 0.0
	var seconds := clampf(position.distance_to(to) / RUN_SPEED, RUN_SECONDS.x, RUN_SECONDS.y)
	if position.distance_to(to) < 20.0:
		return
	var parent := get_parent()
	InkFx.dust(parent, feet_point(), Vector2(-_facing, -0.3), 8, 0.8)
	_pose_to(0.24 * _facing, Vector2.ZERO, Vector2(1.06, 0.95), 0.06)
	_move_to(to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var ghosts := create_tween()
	for k in maxi(int(seconds / GHOST_EVERY), 1):
		ghosts.tween_callback(leave_ghost.bind(Color(0.12, 0.1, 0.09, 0.4)))
		ghosts.tween_interval(GHOST_EVERY)
	await get_tree().create_timer(seconds).timeout
	InkFx.dust(parent, feet_point(), Vector2(_facing, -0.2), 6, 0.6)


## 打完跳回自己的格子。
func run_home() -> void:
	if not away:
		return
	away = false
	if _fallen:
		return
	var from := position
	var to := _rest_position()
	var seconds := clampf(from.distance_to(to) / RUN_SPEED, RUN_SECONDS.x, RUN_SECONDS.y)
	_pose_to(-0.14 * _facing, Vector2.ZERO, Vector2.ONE, 0.06)
	_stop(_travel)
	_travel = create_tween()
	_travel.tween_method(func(k: float) -> void: position = from.lerp(to, k) + Vector2(0, -46.0 * 4.0 * k * (1.0 - k)), 0.0, 1.0, seconds)
	await get_tree().create_timer(seconds).timeout
	z_index = _home_layer
	create_tween().tween_property(_plate, "modulate:a", 1.0, 0.1)
	_bubble.modulate.a = 1.0
	InkFx.dust(get_parent(), feet_point(), Vector2.UP, 5, 0.6)
	settle()


## 出招：按兵器做动作，打到的那一刻返回。step 是这一轮的第几下，连招正反手交替；
## on_swing 在蓄完力、兵器挥出去的那一刻叫（画刀光，刀光和兵器一起到）。
func strike(style: StringName, step: int, on_swing := Callable()) -> void:
	_pause_idle()
	var odd := step % 2 == 1
	match style:
		&"thrust":
			await _act(-0.06 * _facing, Vector2(-26, 4), Vector2(0.9, 1.04), 0.11)
			_call_swing(on_swing)
			await _act(0.12 * _facing, Vector2(46, 0), Vector2(1.2, 0.92), 0.05)
		&"heavy":
			await _act(-0.5 * _facing, Vector2(-16, -84), Vector2(0.98, 1.08), 0.16)
			_call_swing(on_swing)
			leave_ghost(Color(0.12, 0.1, 0.09, 0.45))
			await _act(0.38 * _facing, Vector2(30, 0), Vector2(1.14, 0.86), 0.07)
		&"fist":
			await _act((0.14 if odd else -0.16) * _facing, Vector2(-14, 0), Vector2(0.97, 1.03), 0.06)
			_call_swing(on_swing)
			await _act((-0.22 if odd else 0.24) * _facing, Vector2(40, -18 if odd else 0), Vector2(1.1, 0.96), 0.045)
		&"claw":
			await _act(0.0, Vector2(-18, 0), Vector2(1.12, 0.8), 0.13)
			await _act(-0.3 * _facing, Vector2(40, -60), Vector2(0.98, 1.06), 0.07)
			_call_swing(on_swing)
			await _act(0.24 * _facing, Vector2(64, -6), Vector2(1.1, 0.94), 0.05)
		_:
			await _act((0.2 if odd else -0.34) * _facing, Vector2(-18, 0), Vector2(0.96, 1.05), 0.08)
			_call_swing(on_swing)
			await _act((-0.16 if odd else 0.34) * _facing, Vector2(34, -10 if odd else 0), Vector2(1.12, 0.95), 0.05)


func _call_swing(on_swing: Callable) -> void:
	if on_swing.is_valid():
		on_swing.call()


## 身体摆成一个姿势：转多少、偏多少（x 朝自己面对的方向为正）、按比例拉伸。
func _pose_to(rot: float, offset: Vector2, stretch: Vector2, seconds: float) -> Tween:
	_stop(_pose)
	_pose = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_pose.tween_property(_figure, "rotation", rot, seconds)
	_pose.tween_property(_figure, "position", _figure_home() + Vector2(offset.x * _facing, offset.y), seconds)
	_pose.tween_property(_figure, "scale", stretch * _depth, seconds)
	return _pose


## 摆姿势并等它摆完。用计时器等：补间中途可能被新动作停掉，等它的 finished 会卡住。
func _act(rot: float, offset: Vector2, stretch: Vector2, seconds: float) -> void:
	_pose_to(rot, offset, stretch, seconds)
	await get_tree().create_timer(seconds).timeout


## 绝招演出用：摆姿势（不等）。
func pose(rot: float, offset: Vector2, stretch := Vector2.ONE, seconds := 0.12) -> Tween:
	_pause_idle()
	return _pose_to(rot * _facing, offset, stretch, seconds)


## 收势：身体慢慢回正。
func settle(seconds := 0.16) -> void:
	if _fallen:
		return
	_pose_to(0.0, Vector2.ZERO, Vector2.ONE, seconds)
	if not away:
		_pose.chain().tween_callback(_start_idle)


func _figure_home() -> Vector2:
	return Vector2((CARD_SIZE.x - _figure.size.x) / 2, FIGURE_HEIGHT - _figure.size.y)


func facing() -> float:
	return _facing


## 人像（绝招演出里要转身、隐身时用）。
func figure() -> TextureRect:
	return _figure


## 在原地留一道墨色残影，很快淡掉。
func leave_ghost(color: Color, seconds := 0.24) -> void:
	var ghost := TextureRect.new()
	ghost.texture = _figure.texture
	ghost.texture_filter = _figure.texture_filter
	ghost.expand_mode = _figure.expand_mode
	ghost.stretch_mode = _figure.stretch_mode
	ghost.flip_h = _figure.flip_h
	ghost.size = _figure.size
	ghost.pivot_offset = _figure.pivot_offset
	ghost.position = position + _figure.position
	ghost.scale = _figure.scale
	ghost.rotation = _figure.rotation
	ghost.modulate = color
	ghost.z_index = maxi(z_index - 1, 0)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_parent().add_child(ghost)
	var t := ghost.create_tween()
	t.tween_property(ghost, "modulate:a", 0.0, seconds)
	t.tween_callback(ghost.queue_free)


## 远程出手（拉弓、甩暗器）：原地往后一仰蓄力再弹回，箭和石子由 BattleView 飞过去。
func shoot() -> void:
	_pause_idle()
	await _act(-0.16 * _facing, Vector2(-14, 0), Vector2(0.96, 1.04), 0.13)
	_pose_to(0.1 * _facing, Vector2(10, 0), Vector2(1.06, 0.97), 0.05)
	_pose.chain().tween_interval(0.08)
	_pose.chain().tween_callback(settle)


## 箭和石子从哪里飞出去：身前、胸口高度。
func muzzle_point() -> Vector2:
	return position + Vector2(CARD_SIZE.x / 2 + 40.0 * _facing, FIGURE_HEIGHT - _figure.size.y * _depth * 0.5)


## 被打中：闪白，往后一仰退一步、抖两下再站回来；big（暴击）退得更远。
func flash(big := false) -> void:
	if _fallen:
		return
	var mat := _figure.material as ShaderMaterial
	create_tween().tween_method(func(v: float) -> void: mat.set_shader_parameter("amount", v), 0.95, 0.0, 0.2)
	_pause_idle()
	var back := 34.0 if big else 20.0
	_stop(_pose)
	var home := _figure_home()
	_pose = create_tween()
	_pose.tween_property(_figure, "rotation", (-0.3 if big else -0.2) * _facing, 0.05)
	_pose.parallel().tween_property(_figure, "position", home - Vector2(back * _facing, 6.0 if big else 0.0), 0.05)
	_pose.parallel().tween_property(_figure, "scale", Vector2(0.94, 1.04) * _depth, 0.05)
	for dx: float in [6.0, -6.0, 3.0]:
		_pose.tween_property(_figure, "position:x", home.x - (back + dx) * _facing, 0.03)
	_pose.tween_property(_figure, "rotation", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pose.parallel().tween_property(_figure, "position", home, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pose.parallel().tween_property(_figure, "scale", Vector2.ONE * _depth, 0.22)
	_pose.tween_callback(_start_idle)


## 打赢了：活着的人原地跳两下。
func cheer() -> void:
	if _fallen:
		return
	_pause_idle()
	var base_y := _figure.position.y
	var t := create_tween()
	for i in 2:
		t.tween_property(_figure, "position:y", base_y - 28.0, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_property(_figure, "position:y", base_y, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(_start_idle)


## 倒地：往后侧倒下，然后人像像墨晕开一样化掉（召唤物直接化成青烟）。
func _fall() -> void:
	_fallen = true
	_pause_idle()
	_stop(_pose)
	var mat := ShaderMaterial.new()
	mat.shader = DISSOLVE
	mat.set_shader_parameter("pixel_art", _figure_pixel)
	_figure.material = mat
	var t := create_tween()
	if not unit.is_summon():
		t.tween_property(_figure, "rotation", -1.45 * _facing, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_method(func(v: float) -> void: mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.9).set_delay(0.15)
	t.tween_callback(func() -> void: _figure.visible = false)


## 近战打不到（被前排挡住）的敌人：人像压暗一些。
func set_reachable(on: bool) -> void:
	if _figure != null:
		_figure.self_modulate = Color.WHITE if on else Color(0.45, 0.45, 0.5)


## 待机：身体轻轻上下起伏，每个人起伏的时机错开一点。
func _start_idle() -> void:
	if _fallen or _figure == null or away:
		return
	_pause_idle()
	var base_y := FIGURE_HEIGHT - _figure.size.y
	_figure.position.y = base_y
	_idle = create_tween().set_loops()
	_idle.tween_interval(randf() * 0.3)
	_idle.tween_property(_figure, "position:y", base_y - IDLE_BOB, IDLE_PERIOD / 2).set_trans(Tween.TRANS_SINE)
	_idle.tween_property(_figure, "position:y", base_y, IDLE_PERIOD / 2).set_trans(Tween.TRANS_SINE)


func _pause_idle() -> void:
	if _idle != null and _idle.is_valid():
		_idle.kill()
		_figure.position.y = FIGURE_HEIGHT - _figure.size.y
	_idle = null


## 在头顶飘一行字，例如伤害数字。暴击的字更大、先放大再落下。
## 都用毛笔字：毛笔字体不收数字，数字自动落到宋体，伤害数字照样好认；带数字的字号小一点（宋体数字显大）。
## 字以「克 」开头时（打在弱点上），数字旁边先盖一方朱红的「克」字小印。
func popup(text: String, color: Color, big := false) -> void:
	if text.begins_with("克 "):
		text = text.substr(2)
		_seal_popup("克")
	var l: Label
	if _has_digit(text):
		l = UiKit.label(text, 52 if big else 36, color)
		l.add_theme_font_override("font", UiKit.brush_font())
	else:
		l = UiKit.brush_label(text, 60 if big else 42, color)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.z_index = 20
	get_parent().add_child(l)
	l.reset_size()
	l.pivot_offset = l.size / 2
	# 连着挨几下（连击、追击、夹击）：后来的字往上错开一行，不叠在一起
	var now := Time.get_ticks_msec()
	_popup_row = (_popup_row + 1) % POPUP_ROWS if now - _popup_ms < POPUP_STACK_MS else 0
	_popup_ms = now
	l.position = position + Vector2((CARD_SIZE.x - l.size.x) / 2 + randf_range(-16, 16), FIGURE_HEIGHT - _figure.size.y * _depth - 10.0 - _popup_row * POPUP_ROW)
	var t := l.create_tween()
	if big:
		l.scale = Vector2(1.8, 1.8)
		t.tween_property(l, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "position:y", l.position.y - 60, 0.8)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.35)
	t.tween_callback(l.queue_free)


static func _has_digit(text: String) -> bool:
	for ch in text:
		if ch >= "0" and ch <= "9":
			return true
	return false


## 头顶盖一方小印（克），先大后小砸下来，停一下再淡掉。
func _seal_popup(ch: String) -> void:
	var seal := PanelContainer.new()
	seal.add_theme_stylebox_override("panel", UiKit.box(PLATE_RED, PLATE_PAPER, 2, 4))
	seal.z_index = 21
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiKit.brush_label(ch, 30, PLATE_PAPER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal.add_child(l)
	get_parent().add_child(seal)
	seal.reset_size()
	seal.pivot_offset = seal.size / 2
	seal.position = position + Vector2(CARD_SIZE.x / 2 + 30.0, FIGURE_HEIGHT - _figure.size.y * _depth - 50.0)
	seal.rotation = -0.12
	seal.scale = Vector2(2.2, 2.2)
	var t := seal.create_tween()
	t.tween_property(seal, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_IN)
	t.tween_interval(0.5)
	t.tween_property(seal, "modulate:a", 0.0, 0.3)
	t.tween_callback(seal.queue_free)


## 闪开：留一道半透明残影在原地，人往后一闪再回来。
func dodge() -> void:
	_pause_idle()
	leave_ghost(Color(0.7, 0.85, 1.0, 0.6), 0.4)
	_stop(_pose)
	var home := _figure_home()
	_pose = create_tween()
	_pose.tween_property(_figure, "position", home - Vector2(52.0 * _facing, 10.0), 0.08).set_ease(Tween.EASE_OUT)
	_pose.parallel().tween_property(_figure, "rotation", -0.16 * _facing, 0.08)
	_pose.tween_interval(0.12)
	_pose.tween_property(_figure, "position", home, 0.2).set_ease(Tween.EASE_IN_OUT)
	_pose.parallel().tween_property(_figure, "rotation", 0.0, 0.2)
	_pose.tween_callback(_start_idle)


func _bar(color: Color, height: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	var bg := UiKit.box(Color(0.55, 0.48, 0.38, 0.6), Color(0, 0, 0, 0), 0, 1)
	var fill := UiKit.box(color, color, 0, 3)
	bg.set_content_margin_all(0)
	fill.set_content_margin_all(0)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit(self)
		accept_event()
