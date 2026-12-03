class_name WorldMapView
extends Control
## 江湖大地图：点地名看那里的情况，在所在的地点可以住店、逛集市、揭悬赏；
## 列传不在这里开，面板上只写好汉在哪张场景等着，要走过去找他（见 LocationView）。
## 去别的地点要回到场景里，从路口走上野外路过去；去过的地方也可以用一张甲马直接到（见 Jiama）。
## 地图比屏幕大很多：按住拖动，或者点「看全图」挑个地方跳过去。底图分块，只载入屏幕附近的几块（省显存）。

## 揭了悬赏要打仗；bonus：打赢后额外的奖励和标记，见 main.gd 的 _start_battle()
signal battle_requested(stage: StageData, bonus: Dictionary)
## 回到所在的场景
signal back_requested
signal team_requested
signal recruit_requested
signal heroes_requested
signal jianghu_requested
signal profile_requested
## 用甲马去一个去过的地方（main 扣一张、切到那里的场景）
signal jiama_requested(location_id: StringName)
## 在设置里确认了重新开始
signal restart_requested

## 拖动地图时，手指移动超过这么多像素才算拖（不算点击）
const DRAG_SLOP := 10.0
const ROAD_DASH := 12.0
const ROAD_GAP := 9.0
## 第一次到一个地点给的聚义令（GameState.enter_scene 发）
const FIRST_VISIT_TOKENS := 3
const PAPER := Color("efe7d4")
const INK := Color("1e1c1a")
const CINNABAR := Color("be3226")
## 屏幕外多远以内的底图块先载入；离屏幕再远一截才丢掉，免得在边上来回拖时反复载入。
## 高清底图块小（1024×512），留得太远会攒下几十块，所以只多留半块多
const TILE_AHEAD := 320.0
const TILE_KEEP := 640.0
## 点在落脚点周围这么大一块算点中（三分之二在上面，那里是小景）
const TAP_AREA := Vector2(190, 210)
## 没开放的地名（按级别）：字号
const DISTANT_FONT: Dictionary[int, int] = {1: 28, 2: 24, 3: 21}

var map: WorldMapData
## 打开地图时先提示一句
var notice := ""
## 从江湖榜点地点：一打开地图就看那里
var focus_location: StringName = &""

var _layer: Control
var _avatar: Control
var _tags: Dictionary[StringName, PanelContainer] = {}
var _tile_layer: Control
## 已经摆上的底图块
var _tiles: Dictionary[Vector2i, TextureRect] = {}
## 正在后台载入的底图块 → 路径
var _loading: Dictionary[Vector2i, String] = {}
var _overview: WorldOverview
var _panel: PanelContainer
var _panel_title: Label
var _panel_desc: Label
var _panel_buttons: HBoxContainer
var _toast: Label
var _status: Label
var _exp_bar: ProgressBar
var _silver_row: HBoxContainer
var _token_row: HBoxContainer
## 镜头对准的地点位置（铺满屏幕、尺寸确定后在 _layout 里对准）
var _focus := Vector2.ZERO
## 镜头滑向点中的地点（0.3 秒）
var _glide: Tween
const FOCUS_GLIDE_SECONDS := 0.3
## 地点放在面板上方空地正中再往下这么多（地名牌挂在地点下面，整体看着居中）
const PANEL_FOCUS_DROP := 20.0
## 地图拖到哪了：底图左上角在屏幕上的位置
var _pan := Vector2.ZERO
var _drag_from := Vector2.INF
var _dragging := false


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = PAPER
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_layer = Control.new()
	_layer.size = map.size
	add_child(_layer)
	var tex := TextureRect.new()
	tex.texture = map.texture
	tex.size = map.size
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# 缩小的整图垫底（块还没载入时先看它）；按住底图拖动地图
	tex.mouse_filter = Control.MOUSE_FILTER_STOP
	tex.gui_input.connect(_on_drag_input)
	_layer.add_child(tex)
	_tile_layer = Control.new()
	_tile_layer.size = map.size
	_tile_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_tile_layer)
	var roads := Control.new()
	roads.size = map.size
	roads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roads.draw.connect(_draw_roads.bind(roads))
	_layer.add_child(roads)

	for place in map.distant:
		_build_distant(place)
	for loc in map.locations:
		_build_location(loc)
	_avatar = _build_avatar()
	_layer.add_child(_avatar)
	_build_top_bar()
	_build_panel()
	_toast = UiKit.label("", 26, PAPER)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.add_theme_color_override("font_outline_color", INK)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)

	resized.connect(_layout)
	_refresh_locks()
	_place_avatar(map.location(GameState.location_id).map_position)
	_layout()
	var shown := map.location(focus_location) if focus_location != &"" else null
	if shown == null:
		shown = map.location(GameState.location_id)
	_focus = shown.map_position
	_show_panel(shown)
	_layout()
	if notice != "":
		if NoticeNote.fits_toast(notice):
			_flash_toast(notice)
		else:
			NoticeNote.pop(self, notice)


# --- 搭界面 ---

func _build_location(loc: LocationData) -> void:
	# 地名横牌：宣纸、石青边，墨色毛笔字，右边几颗朱点是危险程度；挂在落脚点下面
	var tag := PanelContainer.new()
	var flag := UiKit.box(Color("efe3c6"), UiKit.INDIGO, 2, 3)
	flag.content_margin_left = 9
	flag.content_margin_right = 9
	flag.content_margin_top = 1
	flag.content_margin_bottom = 2
	flag.shadow_color = Color(0, 0, 0, 0.35)
	flag.shadow_size = 3
	flag.shadow_offset = Vector2(0, 2)
	tag.add_theme_stylebox_override("panel", flag)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	tag.add_child(row)
	row.add_child(UiKit.brush_label(loc.display_name, 28, UiKit.INK))
	var dots := Control.new()
	dots.custom_minimum_size = Vector2(8, 34)
	dots.draw.connect(func() -> void:
		for i in loc.danger:
			dots.draw_circle(Vector2(4, dots.size.y / 2 + (i - (loc.danger - 1) / 2.0) * 8), 3.0, UiKit.CINNABAR))
	row.add_child(dots)
	_layer.add_child(tag)
	tag.reset_size()
	tag.position = loc.map_position + Vector2(-tag.size.x / 2, 18)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.ignore_mouse(tag)
	_tags[loc.id] = tag

	# 道路上的落脚点
	var dot := Panel.new()
	var pin := UiKit.box(CINNABAR, INK, 3, 13)
	pin.shadow_color = Color(PAPER, 0.85)
	pin.shadow_size = 3
	dot.add_theme_stylebox_override("panel", pin)
	dot.size = Vector2(24, 24)
	dot.position = loc.map_position - dot.size / 2
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(dot)


## 没开放的地方：小景在底图里是淡墨的，这里只写地名。
func _build_distant(place: DistantPlace) -> void:
	var name_label := UiKit.brush_label(place.display_name, DISTANT_FONT[place.level], Color(INK, 0.62))
	name_label.add_theme_constant_override("outline_size", 8)
	name_label.add_theme_color_override("font_outline_color", Color(PAPER, 0.6))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(name_label)
	name_label.reset_size()
	name_label.position = place.map_position + Vector2(-name_label.size.x / 2, 8)


func _build_avatar() -> Control:
	var root := Control.new()
	root.size = Vector2(72, 92)
	root.pivot_offset = Vector2(36, 92)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := Panel.new()
	frame.size = Vector2(72, 72)
	var ring := UiKit.box(PAPER, CINNABAR, 4, 36)
	ring.shadow_color = Color(1.0, 0.8, 0.45, 0.8)
	ring.shadow_size = 10
	frame.add_theme_stylebox_override("panel", ring)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	root.add_child(frame)
	var me := GameState.protagonist()
	var face := UiKit.picture(me.face if me != null else null, 64)
	face.position = Vector2(4, 4)
	face.size = Vector2(64, 64)
	frame.add_child(face)
	var pin := UiKit.label("▼", 22, CINNABAR)
	pin.position = Vector2(26, 64)
	root.add_child(pin)
	UiKit.ignore_mouse(root)
	return root


## 左上：主角头像 + 黑漆名牌（点了进主角页）；中间题签；右上：家当、设置、「归」；右边一列挂木签（主菜单）。
func _build_top_bar() -> void:
	var me := GameState.protagonist()
	var profile := Button.new()
	profile.flat = true
	profile.focus_mode = Control.FOCUS_NONE
	profile.custom_minimum_size = Vector2(280, 88)
	profile.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	profile.pressed.connect(func() -> void: profile_requested.emit())
	UiKit.click_sound(profile)
	add_child(profile)
	profile.position = Vector2(16, 12)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UiKit.lacquer_box())
	plate.position = Vector2(66, 16)
	plate.custom_minimum_size = Vector2(196, 58)
	profile.add_child(plate)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	plate.add_child(info)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	info.add_child(name_row)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 14
	name_row.add_child(spacer)
	name_row.add_child(UiKit.brush_label(me.display_name if me != null else "", 28, Color("f1d99c")))
	_status = UiKit.label("", 14, Color("cdb68a"))
	_status.size_flags_vertical = Control.SIZE_SHRINK_END
	name_row.add_child(_status)
	_exp_bar = ProgressBar.new()
	_exp_bar.custom_minimum_size = Vector2(150, 6)
	UiKit.style_bar(_exp_bar, Color("e9c979"), false)
	var bar_row := HBoxContainer.new()
	var spacer2 := Control.new()
	spacer2.custom_minimum_size.x = 14
	bar_row.add_child(spacer2)
	bar_row.add_child(_exp_bar)
	info.add_child(bar_row)
	var face_ring := Panel.new()
	var ring := UiKit.box(PAPER, UiKit.GILT, 3, 42)
	ring.shadow_color = Color(0, 0, 0, 0.5)
	ring.shadow_size = 6
	face_ring.add_theme_stylebox_override("panel", ring)
	face_ring.size = Vector2(84, 84)
	face_ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	profile.add_child(face_ring)
	var face := UiKit.picture(me.face if me != null else null, 78)
	face.position = Vector2(3, 3)
	face.size = Vector2(78, 78)
	face_ring.add_child(face)
	UiKit.ignore_mouse(profile)

	var title := UiKit.title_plaque("大宋江湖舆图", 26)
	add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 16
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.alignment = BoxContainer.ALIGNMENT_END
	add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -480
	right.offset_right = -16
	right.offset_top = 14
	var purse := PanelContainer.new()
	purse.add_theme_stylebox_override("panel", UiKit.lacquer_box())
	purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var purse_row := HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", 18)
	purse.add_child(purse_row)
	_silver_row = UiKit.amount_row(UiKit.coin_icon(), "")
	purse_row.add_child(_silver_row)
	_token_row = UiKit.amount_row(UiKit.token_icon(), "")
	purse_row.add_child(_token_row)
	right.add_child(purse)
	var whole := UiKit.copper_button("全图", 54, 19)
	whole.tooltip_text = "看全图，点哪里就跳到哪里"
	whole.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	whole.pressed.connect(_open_overview)
	right.add_child(whole)
	var settings_button := UiKit.copper_button("设置", 46, 22, true)
	settings_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings_button.pressed.connect(_open_settings)
	right.add_child(settings_button)
	# 「归」钉在屏幕右上角（每页同一个位置），这里留出它的地方
	var back_gap := Control.new()
	back_gap.custom_minimum_size = Vector2(UiKit.HIT, 1)
	back_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(back_gap)
	var back := UiKit.place_back(self)
	back.tooltip_text = "回到场景"
	back.pressed.connect(func() -> void: back_requested.emit())
	_refresh_status()

	# 右边挂木签（和场景里同一个位置、同样大小）
	var slips := UiKit.side_menu(self)
	var signals: Array[Signal] = [recruit_requested, heroes_requested, team_requested, jianghu_requested]
	for i in slips.size():
		var sig := signals[i]
		slips[i].pressed.connect(func() -> void: sig.emit())


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_box())
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)
	_panel_title = UiKit.brush_label("", 30, INK)
	v.add_child(_panel_title)
	_panel_desc = UiKit.label("", 17, INK)
	_panel_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_desc.custom_minimum_size.x = 640
	v.add_child(_panel_desc)
	_panel_buttons = HBoxContainer.new()
	_panel_buttons.add_theme_constant_override("separation", 12)
	v.add_child(_panel_buttons)


## 摆说明面板，镜头把正在看的地点（_focus）放到面板上面那块空地的正中，不被面板盖住。
## glide 为真时镜头滑过去（点了别的地点），否则直接跳过去（打开地图、换屏幕大小）。
func _layout(glide := false) -> void:
	_panel.reset_size()
	_panel.position = Vector2((size.x - _panel.size.x) / 2, size.y - _panel.size.y - 14)
	var free_h := _panel.position.y if _panel.visible else size.y
	var target := _clamp_pan(Vector2(size.x / 2, free_h / 2 + PANEL_FOCUS_DROP) - _focus)
	if _glide != null:
		_glide.kill()
	if glide:
		_glide = create_tween()
		_glide.tween_method(_set_pan, _pan, target, FOCUS_GLIDE_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	else:
		_set_pan(target)
	_toast.size = Vector2(size.x, 60)
	_toast.position = Vector2(0, size.y * 0.42)


# --- 拖动和镜头 ---

## 把地图上的 point 放到屏幕中间（地图比屏幕小的方向就居中）。
func _center_on(point: Vector2, snap: bool) -> void:
	var target := _clamp_pan(size / 2 - point)
	_set_pan(target if snap else _pan.lerp(target, 0.2))


func _clamp_pan(p: Vector2) -> Vector2:
	for axis in 2:
		if map.size[axis] <= size[axis]:
			p[axis] = (size[axis] - map.size[axis]) / 2
		else:
			p[axis] = clampf(p[axis], size[axis] - map.size[axis], 0.0)
	return p


func _set_pan(p: Vector2) -> void:
	_pan = p
	_layer.position = p.round()
	_request_tiles()


## 屏幕附近的底图块开始在后台载入，离得远的丢掉。
func _request_tiles() -> void:
	var screen := Rect2(-_pan, size)
	var count := map.tile_count()
	for y in count.y:
		for x in count.x:
			var key := Vector2i(x, y)
			var area := Rect2(Vector2(key * map.tile_size), Vector2(map.tile_size))
			if area.intersects(screen.grow(TILE_AHEAD)):
				if not _tiles.has(key) and not _loading.has(key):
					_loading[key] = map.tile_path(x, y)
					ResourceLoader.load_threaded_request(_loading[key])
			elif _tiles.has(key) and not area.intersects(screen.grow(TILE_KEEP)):
				_tiles[key].queue_free()
				_tiles.erase(key)


## 后台载入好的底图块摆上去。
func _process(_delta: float) -> void:
	for key: Vector2i in _loading.keys():
		match ResourceLoader.load_threaded_get_status(_loading[key]):
			ResourceLoader.THREAD_LOAD_LOADED:
				var tile := TextureRect.new()
				tile.texture = ResourceLoader.load_threaded_get(_loading[key])
				# 高清块（图比地图坐标大 tile_scale 倍）缩回一块的大小
				tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tile.size = Vector2(map.tile_size)
				tile.position = Vector2(key * map.tile_size)
				tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_tile_layer.add_child(tile)
				_tiles[key] = tile
				_loading.erase(key)
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_warning("底图块没载入：%s" % _loading[key])
				_loading.erase(key)


func _exit_tree() -> void:
	# 还没载完的也要收掉，不然后台一直挂着
	for path: String in _loading.values():
		ResourceLoader.load_threaded_get(path)
	_loading.clear()


## 看全图：点一个地方，镜头跳过去；点中现有的地点就打开它的说明。
func _open_overview() -> void:
	if _overview != null:
		return
	_overview = WorldOverview.new()
	_overview.map = map
	_overview.here = map.location(GameState.location_id).map_position
	_overview.view_rect = Rect2(-_pan, size)
	add_child(_overview)
	_overview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overview.closed.connect(_close_overview)
	_overview.picked.connect(func(point: Vector2, loc: LocationData) -> void:
		_close_overview()
		_focus = loc.map_position if loc != null else point
		if loc != null:
			_show_panel(loc)
		_layout())


func _close_overview() -> void:
	_overview.queue_free()
	_overview = null


func _on_drag_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_drag_from = click.global_position
			_dragging = false
		else:
			# 按下又松开、没拖动，才算点
			if _drag_from != Vector2.INF and not _dragging:
				_tap(click.position)
			_drag_from = Vector2.INF
			_dragging = false
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _drag_from == Vector2.INF:
		return
	if not _dragging and motion.global_position.distance_to(_drag_from) > DRAG_SLOP:
		_dragging = true
	if _dragging:
		if _glide != null:
			_glide.kill()
		_set_pan(_clamp_pan(_pan + motion.relative))


## 道路：墨色虚线，下面垫一道淡淡的宽线。
func _draw_roads(canvas: Control) -> void:
	for road in map.roads:
		canvas.draw_polyline(road.points, Color(INK, 0.12), 9.0, true)
		var pts := road.points
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var b := pts[i]
			var length := a.distance_to(b)
			var dir := (b - a) / maxf(length, 0.001)
			var t := 0.0
			while t < length:
				var e := minf(t + ROAD_DASH, length)
				canvas.draw_line(a + dir * t, a + dir * e, Color(INK, 0.6), 3.0, true)
				t = e + ROAD_GAP


# --- 交互 ---

## 点了地图上一处（地图坐标）：看点中了哪个地点（小景、红点、牌子都算）。
func _tap(at: Vector2) -> void:
	var best: Resource = null
	var best_d := INF
	var places: Array[Resource] = []
	places.append_array(map.locations)
	places.append_array(map.distant)
	for place in places:
		var p: Vector2 = place.get("map_position")
		if not Rect2(p - TAP_AREA * Vector2(0.5, 0.66), TAP_AREA).has_point(at):
			continue
		var d := p.distance_to(at)
		if d < best_d:
			best = place
			best_d = d
	if best is DistantPlace:
		_flash_toast("%s：日后可去" % (best as DistantPlace).display_name)
	elif best != null:
		var loc := best as LocationData
		if GameState.has_flag(loc.unlock_flag):
			_focus = loc.map_position
			_show_panel(loc, true)
		else:
			_flash_toast("剧情还没走到这里")


## 点一个地点：说明和敌人等级；有列传的写出好汉在哪等着；是所在的地点就能住店、逛集市、揭悬赏，
## 别的地点只看，写出从这里怎么走过去（经过哪些地方）。
func _show_panel(loc: LocationData, glide := false) -> void:
	_panel.visible = true
	var here := loc.id == GameState.location_id
	_panel_title.text = "%s%s" % [loc.display_name, "　· 你在这里" if here else ""]
	var desc := "%s\n这一带的敌人：%d～%d 级（你现在 %d 级）" % [loc.description, loc.level_min, loc.level_max, GameState.level]
	if not here:
		var route := _route_names(GameState.location_id, loc.id)
		desc += "\n怎么去：回到场景，从路口走上野外路%s" % ("：" + " → ".join(route) if route.size() > 1 else "")
	for story in GameDB.stories:
		if story.location == loc.id and GameState.story_available(story):
			desc += "\n%s列传·%s：%s（推荐 %d 级）" % [GameDB.hero(story.hero).display_name, story.title, GameState.story_place_text(story), story.recommended_level]
	_panel_desc.text = desc
	for child in _panel_buttons.get_children():
		_panel_buttons.remove_child(child)
		child.queue_free()
	if not here:
		if GameState.has_flag("visited_" + String(loc.id)) and GameState.unlocked(Unlocks.JIAMA):
			var go := UiKit.button("使用甲马（%d）" % GameState.jiama, Vector2(200, 52), 22)
			go.disabled = GameState.jiama <= 0
			go.tooltip_text = "用一张甲马，直接到%s" % loc.display_name if GameState.jiama > 0 else "没有甲马：集市能买，招到戴宗后他每天写"
			go.pressed.connect(func() -> void: jiama_requested.emit(loc.id))
			UiKit.explain_disabled(go, func() -> String: return "没有甲马：集市能买，招到戴宗后他每天写")
			_panel_buttons.add_child(go)
		var back := UiKit.button("返回场景", Vector2(150, 52), 22)
		back.pressed.connect(func() -> void: back_requested.emit())
		_panel_buttons.add_child(back)
		_layout(glide)
		return
	if GameDB.bounties.any(func(b: BountyData) -> bool: return b.location == loc.id):
		var open := GameDB.open_bounties(loc.id)
		var board := UiKit.button("悬赏告示（%d）" % open.size(), Vector2(200, 52), 22)
		board.pressed.connect(_open_board.bind(loc))
		_panel_buttons.add_child(board)
	if loc.has_inn and loc.id == GameState.location_id:
		var price := GameState.rest_price()
		var inn := UiKit.button("住店（%d 两）" % price if not GameState.vitality.is_empty() else "住店", Vector2(170, 52), 22)
		inn.disabled = GameState.vitality.is_empty() or GameState.silver < price
		inn.tooltip_text = "住一晚，全队气血回满；伤得越重越贵" if not GameState.vitality.is_empty() else "全队气血都是满的"
		UiKit.explain_disabled(inn, func() -> String:
			if GameState.vitality.is_empty():
				return "全队气血都是满的，不用住店"
			return "银两不够，还差 %d 两" % (price - GameState.silver))
		inn.pressed.connect(func() -> void:
			if GameState.rest():
				_flash_toast("住了一晚，全队气血回满")
				_refresh_status()
				_show_panel(loc))
		_panel_buttons.add_child(inn)
	if loc.has_market:
		var market := UiKit.button("集市", Vector2(120, 52), 22)
		market.pressed.connect(_open_market)
		_panel_buttons.add_child(market)
	var back := UiKit.button("返回场景", Vector2(150, 52), 22)
	back.pressed.connect(func() -> void: back_requested.emit())
	_panel_buttons.add_child(back)
	_layout(glide)


func _open_market() -> void:
	var market := MarketPanel.new()
	add_child(market)
	market.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	market.closed.connect(func() -> void:
		market.queue_free()
		_refresh_status())


func _open_board(loc: LocationData) -> void:
	var board := BountyBoard.new()
	board.bounties = GameDB.open_bounties(loc.id)
	board.region = loc.id
	add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.closed.connect(board.queue_free)
	board.accepted.connect(func(b: BountyData) -> void:
		battle_requested.emit(b.stage, b.battle_bonus()))


func _refresh_status() -> void:
	_status.text = "%s级" % UiKit.cn_number(GameState.level)
	_exp_bar.max_value = GameState.exp_to_next(GameState.level)
	_exp_bar.value = GameState.experience
	_exp_bar.tooltip_text = "经验 %d / %d" % [GameState.experience, GameState.exp_to_next(GameState.level)]
	(_silver_row.get_child(1) as Label).text = str(GameState.silver)
	(_token_row.get_child(1) as Label).text = str(GameState.tokens)


func _refresh_locks() -> void:
	for loc in map.locations:
		var open := GameState.has_flag(loc.unlock_flag)
		_tags[loc.id].modulate = Color.WHITE if open else Color(1, 1, 1, 0.35)


func _open_settings() -> void:
	var panel := SettingsPanel.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.closed.connect(panel.queue_free)
	panel.restart_requested.connect(func() -> void: restart_requested.emit())


func _flash_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var t := _toast.create_tween()
	t.tween_interval(1.0)
	t.tween_property(_toast, "modulate:a", 0.0, 0.4)


# --- 工具 ---

func _place_avatar(point: Vector2) -> void:
	_avatar.position = point - Vector2(36, 96)


## 从 from 到 to 经过的地点名字（按路网最少几段路）。
func _route_names(from: StringName, to: StringName) -> PackedStringArray:
	var came := {from: &""}
	var queue: Array[StringName] = [from]
	while not queue.is_empty():
		var at: StringName = queue.pop_front()
		if at == to:
			break
		for road in map.roads:
			var next: StringName = road.b if road.a == at else (road.a if road.b == at else &"")
			if next != &"" and not came.has(next):
				came[next] = at
				queue.append(next)
	var names := PackedStringArray()
	if not came.has(to):
		return names
	var at := to
	while at != &"":
		names.insert(0, map.location(at).display_name)
		at = came[at]
	return names
