class_name TacticsTeamSelect
extends TeamSelect
## 战棋的编队页（设置里勾了「战棋模式」时用）：上面就是战场那张 10×6 的透视棋盘，我方左边 4 列发蓝可摆，
## 对面写着探子回报；下面一排好汉竖签横着滑，点一下上阵、再点一下下阵。
## 摆人：点棋盘上的人，再点蓝格挪过去（有人就换位）。摆好的站位存在 GameState.tac_positions，开战时照搬。
## 「归」「出阵」、进来时的快照这些都沿用 TeamSelect。

## 编队页棋盘的透视：比战斗里整体往上提、略小一点，下面留给好汉签
const BOARD_FAR_Y := 150.0
const BOARD_NEAR_Y := 430.0
const BOARD_VANISH_Y := -500.0
const BOARD_NEAR_CELL_W := 108.0
## 人物画多大（最近一排），和战斗里一样按远近缩
const NEAR_DEPTH := 0.56
## 下面好汉签那一栏的高度、每张签的大小
const STRIP_H := 236.0
const CHIP_SIZE := Vector2(112, 168)
## 右边说明栏的宽度
const INFO_W := 330.0
## 背景装点脚底最高到哪（顶上标题栏下沿）
const DECOR_TOP := 118.0

var _geom := TacGeom.new(BOARD_FAR_Y, BOARD_NEAR_Y, BOARD_VANISH_Y, BOARD_NEAR_CELL_W)
var _board_view: BattleBoard
## 棋盘上的人：id → [UnitCard, 名字 Label]
var _figures: Dictionary = {}
var _figure_layer: Control
## 名字单独一层压在所有人上面：后排的人脚下的名字不会被前排的身子挡住
var _label_layer: Control
var _chips: Dictionary[UnitData, PanelContainer] = {}
var _chip_marks: Dictionary[UnitData, Label] = {}
var _hint: Label
## 说明栏：最近点的那位好汉的绝招
var _info_title: Label
var _info_text: Label
var _focus: UnitData
## 所在地点的战棋背景（没有就是 null）
var _bg_tex: Texture2D
## 棋盘外空地上的装点（和战斗里一样，TacDecor），这次打开编队页用同一个种子
var _decor: Control
var _decor_seed := randi()


func _ready() -> void:
	UiKit.backdrop(self)
	_add_background()

	_board_view = BattleBoard.new()
	_board_view.cell_center = func(_side: BattleUnit.Side, c: Vector2i) -> Vector2: return _geom.spot(c)
	_board_view.cell_poly = func(_side: BattleUnit.Side, c: Vector2i) -> PackedVector2Array: return _geom.poly(c)
	_board_view.cells.assign(TacticsModel.all_board_cells())
	if _bg_tex != null:
		_board_view.ink_lines = BattleBoard.bright_ground(_bg_tex)
	_board_view.pressed_at.connect(_on_board_pressed)
	add_child(_board_view)
	_board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_figure_layer = Control.new()
	_figure_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_figure_layer)
	_figure_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label_layer = Control.new()
	_label_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label_layer)
	_label_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_top()
	_build_enemy_note()
	_build_strip()

	_snapshot = GameState.team_snapshot()
	_layout_before = _layout()
	_selected = GameState.heroes()
	resized.connect(_relayout)
	_refresh()


## 背景：所在地点的战棋平地图（和开战时同一张），没有就用纸底。
func _add_background() -> void:
	var path := BattleView.TAC_BG_DIR % String(GameState.location_id)
	if not ResourceLoader.exists(path):
		return
	_bg_tex = load(path)
	var bg := TextureRect.new()
	bg.texture = _bg_tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.modulate = Color(0.7, 0.68, 0.65)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_meta("tac_bg", true)
	_decor = Control.new()
	_decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_decor)
	_decor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.03, 0.02, 0.25)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_top() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = 24
	row.offset_right = -24 - UiKit.HIT
	row.offset_top = 14
	row.add_child(UiKit.page_title("点将", "编队", 44))
	var sub := VBoxContainer.new()
	sub.add_theme_constant_override("separation", 2)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sub)
	sub.add_child(UiKit.outlined("统领 %s 一定上场，再选 %d 位好汉；点棋盘上的人、再点蓝格摆站位" % [GameState.player_name, MAX_TEAM], 16, UiKit.TEXT))
	_hint = UiKit.outlined("", 15, Color("e9c979"))
	sub.add_child(_hint)
	var show_all := CheckButton.new()
	show_all.text = "显示未招募"
	show_all.add_theme_font_override("font", UiKit.cjk_font())
	show_all.add_theme_font_size_override("font_size", 16)
	show_all.add_theme_color_override("font_color", Color("e9d3a0"))
	show_all.add_theme_color_override("font_pressed_color", Color("e9d3a0"))
	show_all.add_theme_color_override("font_hover_color", Color("f4e2b4"))
	show_all.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	show_all.custom_minimum_size.y = UiKit.HIT
	show_all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	show_all.toggled.connect(func(on: bool) -> void:
		_show_all = on
		_refresh())
	row.add_child(show_all)
	var back := UiKit.place_back(self)
	back.tooltip_text = "不记这次的调整，返回"
	back.pressed.connect(_on_back)


## 对面半场：写探子回报（具体是谁要开打才知道）。
func _build_enemy_note() -> void:
	var loc: LocationData = GameDB.maps[GameState.DEFAULT_MAP].location(GameState.location_id)
	var text := "敌　军"
	if loc != null and not loc.encounter_groups.is_empty():
		text += "\n探子回报：%s一带的%s" % [loc.display_name, Roles.region_hint(loc.encounter_groups)]
	var note := UiKit.outlined(text, 17, Color("f0c8b0"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 330
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.set_meta("enemy_note", true)
	add_child(note)


## 下面一栏：左边好汉签横着滑，右边说明、出战名单和「出阵」。
func _build_strip() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UiKit.lacquer_box())
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -STRIP_H
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(row)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	row.add_child(scroll)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scroll.add_child(chips)
	var heroes := GameDB.heroes.duplicate()
	heroes.sort_custom(func(a: UnitData, b: UnitData) -> bool:
		if GameState.owns(a.id) != GameState.owns(b.id):
			return GameState.owns(a.id)
		if a.tier != b.tier:
			return a.tier < b.tier
		return a.sort_order < b.sort_order)
	for hero: UnitData in heroes:
		chips.add_child(_make_chip(hero))
	_empty_hint = UiKit.label("还没有招募到好汉。去大地图点「招募」，用聚义令到聚义厅招人。统领一个人也能出发。", 17, Color("d8c08a"))
	_empty_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_hint.custom_minimum_size.x = 420
	chips.add_child(_empty_hint)

	var info := VBoxContainer.new()
	info.custom_minimum_size.x = INFO_W
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)
	_info_title = UiKit.label("", 18, Color("f4e2b4"))
	info.add_child(_info_title)
	_info_text = UiKit.label("", 14, Color("d8c08a"))
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_text.custom_minimum_size.x = INFO_W
	_info_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(_info_text)
	_team_label = UiKit.label("", 15, Color("f4e2b4"))
	_team_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_team_label.custom_minimum_size.x = INFO_W
	info.add_child(_team_label)
	_combo_label = UiKit.label("", 14, Color("d8c08a"))
	_combo_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_combo_label.custom_minimum_size.x = INFO_W
	info.add_child(_combo_label)
	_start_button = UiKit.plaque_button("出　阵", Vector2(150, 52), true, 28)
	_start_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_start_button.pressed.connect(func() -> void: start_requested.emit(_selected.duplicate()))
	row.add_child(_start_button)


## 一张好汉竖签：半身像、名字、职业和等级；上阵的朱红边、盖「出战」小印。
func _make_chip(hero: UnitData) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.custom_minimum_size = CHIP_SIZE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.add_child(v)
	var pic := UiKit.picture(hero.bust, 84)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pic)
	var name_label := UiKit.brush_label(hero.display_name, 22 if hero.display_name.length() <= 3 else 18, TIER_INK[hero.tier])
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_label)
	var marks := HBoxContainer.new()
	marks.alignment = BoxContainer.ALIGNMENT_CENTER
	marks.add_theme_constant_override("separation", 4)
	marks.add_child(UiKit.role_tag(hero, 12))
	marks.add_child(UiKit.label("%d级" % GameState.level_of(hero.id), 14, UiKit.INK))
	v.add_child(marks)
	var mark := UiKit.label("", 14, UiKit.CINNABAR)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(mark)
	_chip_marks[hero] = mark
	UiKit.ignore_mouse(chip)
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	var pressed_at := [Vector2.INF]
	chip.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or click.button_index != MOUSE_BUTTON_LEFT:
			return
		if click.pressed:
			pressed_at[0] = click.global_position
		elif click.global_position.distance_to(pressed_at[0]) < TAP_SLOP:
			_focus = hero
			_toggle(hero))
	_chips[hero] = chip
	return chip


## 编队页「实际的样子」：上场的人和各自的战棋站位（「归」时比一比有没有改过）。
func _layout() -> Dictionary:
	return {"team": GameState.team_ids.duplicate(), "tac": GameState.tac_cells()}


func _toggle(hero: UnitData) -> void:
	if not GameState.owns(hero.id):
		_refresh()
		return
	if hero in _selected:
		_selected.erase(hero)
		GameState.tac_positions.erase(hero.id)
	elif _selected.size() < MAX_TEAM:
		_selected.append(hero)
	GameState.set_heroes(_selected)
	_picked = &""
	_refresh()


## 点棋盘：没点中人时点到谁就点中谁；点中了人再点我方的蓝格就挪过去（有人就换位）；点自己就放下。
func _on_board_pressed(pos: Vector2) -> void:
	var c := _board_view.cell_at(pos)
	var who: StringName = &""
	var best_y := -INF
	for id: StringName in _figures:
		var card: UnitCard = _figures[id][0]
		if card.body_rect().has_point(pos) and card.feet_point().y > best_y:
			best_y = card.feet_point().y
			who = id
	var cells := GameState.tac_cells()
	if who == &"" and c != Grid.NONE:
		for id: StringName in cells:
			if cells[id] == c:
				who = id
	if _picked == &"":
		_picked = who
	elif _picked == who and (c == Grid.NONE or cells.get(who) == c):
		_picked = &""
	elif c != Grid.NONE and c.x < TacticsModel.DEPLOY_COLS:
		GameState.move_to_tac_cell(_picked, c)
		_picked = &""
	elif who != &"":
		_picked = who
	else:
		_hint.text = "只能摆在我方这边（左边发蓝的四列）"
		return
	_refresh()


func _refresh() -> void:
	for hero in _chips:
		var on := hero in _selected
		var owned := GameState.owns(hero.id)
		_chips[hero].visible = owned or _show_all
		_chips[hero].modulate = Color.WHITE if owned else Color(0.45, 0.45, 0.45)
		_chips[hero].add_theme_stylebox_override("panel", _chip_style(on, hero == _focus))
		_chip_marks[hero].text = "出战" if on else ("未招募" if not owned else " ")
	var names := PackedStringArray()
	for hero in _selected:
		names.append(hero.display_name)
	_team_label.text = "出战：统领 %s　%s（%d/%d）" % [GameState.player_name, "、".join(names) if not names.is_empty() else "还没选好汉", _selected.size(), MAX_TEAM]
	_combo_label.text = "\n".join(_bond_lines().slice(0, 2))
	if _focus != null:
		var area := _focus.skill.effective_area()
		_info_title.text = "%s「%s」%s" % [_focus.display_name, _focus.skill.display_name, "" if area == SkillData.Area.SINGLE else "（%s）" % SkillData.AREA_NAMES[area]]
		_info_text.text = _focus.skill.description
	else:
		_info_title.text = "点下面的好汉上阵、下阵"
		_info_text.text = "棋盘上点一个人，再点左边发蓝的格子就能挪过去；有人的格子就换位。开战时照这个站位上场。"
	_empty_hint.visible = GameState.owned.is_empty() and not _show_all
	_start_button.disabled = false
	if _picked != &"":
		var name := GameState.player_name if _picked == GameState.PROTAGONIST_ID else GameDB.hero(_picked).display_name
		_hint.text = "点中了%s：再点一个蓝格挪过去（有人就换位），点他自己就放下" % name
	else:
		_hint.text = ""
	_rebuild_figures()
	_relayout()


## 按现在的队伍和站位重摆棋盘上的人，标好可摆的格子。
func _rebuild_figures() -> void:
	for id: StringName in _figures:
		for n: Node in _figures[id]:
			n.queue_free()
	_figures.clear()
	var cells := GameState.tac_cells()
	var team := GameState.team()
	var levels := GameState.team_levels()
	var order: Array = []
	for i in team.size():
		var data: UnitData = team[i]
		if not cells.has(data.id):
			continue
		var u := BattleUnit.new(data, BattleUnit.Side.PLAYER, i, levels[i] if i < levels.size() else 1)
		u.on_board = true
		u.row = cells[data.id].x
		u.lane = cells[data.id].y
		order.append(u)
	# 远的先放，近的压在上面
	order.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool: return a.lane < b.lane)
	for u: BattleUnit in order:
		var card := UnitCard.new()
		card.plate_mode = BattleView.PLATE_MODE
		_figure_layer.add_child(card)
		card.setup(u)
		card.hide_plate()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.set_depth(_geom.depth(u.lane, NEAR_DEPTH))
		card.set_targeted(u.data.id == _picked)
		var label := UiKit.outlined(u.display_name(), 14, UiKit.GOLD if u.data.id == _picked else Color("f4e2b4"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label_layer.add_child(label)
		_figures[u.data.id] = [card, label]
	var marks := {}
	for c in TacticsModel.all_board_cells():
		if c.x < TacticsModel.DEPLOY_COLS:
			marks[_board_view.key(BattleUnit.Side.PLAYER, c)] = ["move" if _picked != &"" else "zone"]
		elif c.x >= TacticsModel.COLS - TacticsModel.DEPLOY_COLS:
			marks[_board_view.key(BattleUnit.Side.PLAYER, c)] = ["foe"]
	if _picked != &"" and cells.has(_picked):
		marks[_board_view.key(BattleUnit.Side.PLAYER, cells[_picked])] = ["gold"]
	_board_view.set_marks(marks)


## 跟着屏幕宽度摆：棋盘居中，人站到格子上，背景贴着棋盘。
func _relayout() -> void:
	_geom.center_x = size.x / 2
	for child in get_children():
		if child.has_meta("tac_bg"):
			var bg := child as TextureRect
			var tex := bg.texture.get_size()
			var k := maxf(size.x / tex.x, size.y / tex.y) * BattleView.TAC_BG_ZOOM
			bg.size = tex * k
			# 和战斗里摆得一样（贴底边），远景露在上面；棋盘画在平地上，高一点低一点都对得上
			bg.position = Vector2((size.x - bg.size.x) / 2, size.y - bg.size.y)
		elif child.has_meta("enemy_note"):
			var note := child as Label
			note.reset_size()
			var mid := _geom.spot(Vector2i(TacticsModel.COLS - 2, 2))
			note.position = Vector2(mid.x - note.size.x / 2 - _geom.cell_w(2) * 0.5, mid.y - note.size.y / 2)
	if _decor != null:
		var kinds := TacDecor.kinds_for(String(GameState.location_id))
		var rng := RandomNumberGenerator.new()
		rng.seed = _decor_seed
		TacDecor.fill(_decor, TacDecor.layout(_geom, 0.0, size, DECOR_TOP, size.y - STRIP_H, kinds, TacDecor.sizes_of(kinds), rng))
	var cells := GameState.tac_cells()
	for id: StringName in _figures:
		var card: UnitCard = _figures[id][0]
		var label: Label = _figures[id][1]
		var c: Vector2i = cells.get(id, Grid.NONE)
		if c == Grid.NONE:
			continue
		var feet := _geom.spot(c) + Vector2(0, _geom.cell_w(c.y) * 0.2)
		card.place(Vector2(feet.x - UnitCard.CARD_SIZE.x / 2, feet.y - UnitCard.FEET.y))
		label.reset_size()
		label.position = Vector2(feet.x - label.size.x / 2, feet.y + 2)


## 好汉签：宣纸底；上阵的朱红粗边，刚点的那张描金。
func _chip_style(on: bool, focused: bool) -> StyleBoxFlat:
	var border := UiKit.CINNABAR if on else (UiKit.GOLD if focused else UiKit.GILT)
	var s := UiKit.box(UiKit.PAPER, border, 3 if on or focused else 1, 3)
	s.set_content_margin_all(4)
	return s
