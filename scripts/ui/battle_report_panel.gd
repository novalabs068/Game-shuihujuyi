class_name BattleReportPanel
extends Control
## 战报页：主角页「履历」里点「查看战报」打开，盖在主角页上面，点「归」或返回键关掉。
## 最近几场仗，新的在上。每份一张字条：结果印（胜 / 败 / 撤）、对手、来历和地点、时间，
## 下一行回合、星、头功和所得；点「详情」展开我方每人的输出、承伤、治疗、击倒，对手名单和全部所得。

signal closed

## 胜、败、撤那方印的颜色
const RESULT_COLORS := {
	BattleReport.WIN: Color("a8291d"),
	BattleReport.LOSE: Color("3a3028"),
	BattleReport.FLEE: Color("6a6258"),
}
## 详情里我方表格的列：统计项 → 列名（顺序同 BattleReport.UNIT_KEYS）
const COLUMNS := {"dealt": "输出", "taken": "承伤", "healed": "治疗", "kills": "击倒"}
## 一行露几项所得，多的收进详情
const GAIN_PREVIEW := 4
## 页面上方文字的颜色（压在暗色底上）
const HINT_COLOR := Color("e9d3a0")

var _scroll: ScrollContainer
var _body: VBoxContainer
## 点开了哪几份（战报的下标）
var _open: Array[int] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.backdrop(self)
	var title := UiKit.title_plaque("战　报", 40)
	add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.offset_top = 14
	var back := UiKit.back_button()
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	back.offset_left = -74
	back.offset_right = -20
	back.offset_top = 16
	back.pressed.connect(func() -> void: closed.emit())
	set_meta("close_on_back", func() -> void: closed.emit())
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 92)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	_scroll.add_child(_body)
	_rebuild()


func _rebuild() -> void:
	var keep := _scroll.scroll_vertical
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var reports := GameState.battle_reports
	if reports.is_empty():
		_body.add_child(UiKit.label("还没有战报。打过一仗，这里就会记下来。", 22, HINT_COLOR))
		return
	var t := BattleReport.tally(reports)
	_body.add_child(UiKit.label("最近 %d 场：胜 %d　败 %d　撤 %d　　（闯荡以来共打赢 %d 场，只留最近 %d 场的战报）" % [
		reports.size(), t[BattleReport.WIN], t[BattleReport.LOSE], t[BattleReport.FLEE], GameState.record["wins"], BattleReport.KEEP], 16, HINT_COLOR))
	for i in reports.size():
		_body.add_child(_row(reports[i], i))
	_scroll.set_deferred("scroll_vertical", keep)


func _row(r: Dictionary, index: int) -> PanelContainer:
	var result: String = r.get("result", BattleReport.LOSE)
	var open := index in _open
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiKit.note_box())
	if result != BattleReport.WIN:
		row.modulate = Color(0.9, 0.87, 0.82)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	row.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var seal := UiKit.seal_label(BattleReport.RESULT_NAMES.get(result, "败"), 24, false, RESULT_COLORS.get(result, UiKit.INK))
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(seal)
	var title := UiKit.brush_label(String(r.get("title", "")), 26, UiKit.INK)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	var where := PackedStringArray([String(r.get("kind", ""))])
	if String(r.get("place", "")) != "":
		where.append(String(r["place"]))
	var origin := UiKit.label(" · ".join(where), 16, UiKit.INK_DIM)
	origin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	origin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(origin)
	var when := UiKit.label(BattleReport.time_text(int(r.get("time", 0))), 16, UiKit.INK_DIM)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(when)
	var toggle := UiKit.button("收起" if open else "详情", Vector2(84, 38), 17)
	toggle.pressed.connect(func() -> void:
		if open:
			_open.erase(index)
		else:
			_open.append(index)
		_rebuild())
	head.add_child(toggle)

	# 第二行：回合、星、头功、所得（只露前几项；展开了所得在详情里写全，这行就不写）
	var facts := PackedStringArray(["%d 回合" % int(r.get("rounds", 0))])
	if result == BattleReport.WIN:
		var stars := int(r.get("stars", 0))
		facts.append("★".repeat(stars) + "☆".repeat(3 - stars))
	var top := BattleReport.top_dealer(r)
	if top != "":
		facts.append("头功 " + top)
	var gains: Array = r.get("gains", [])
	if not open and not gains.is_empty():
		var shown := PackedStringArray()
		for g: String in gains.slice(0, GAIN_PREVIEW):
			shown.append(g)
		facts.append("所得：" + "　".join(shown) + ("　……" if gains.size() > GAIN_PREVIEW else ""))
	elif not open and result == BattleReport.WIN:
		facts.append("没有所得")
	var line := UiKit.label("　·　".join(facts), 17, UiKit.INK)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(line)
	if open:
		_detail(v, r)
	return row


## 详情：我方表格、对手、全部所得。
func _detail(v: VBoxContainer, r: Dictionary) -> void:
	var grid := GridContainer.new()
	grid.columns = 2 + COLUMNS.size()
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 2)
	v.add_child(grid)
	for text: String in ["我方", "等级"] + COLUMNS.values():
		grid.add_child(UiKit.label(text, 15, UiKit.INK_DIM))
	for row: Dictionary in r.get("team", []):
		var down: bool = row.get("down", false)
		var color := UiKit.INK_DIM if down else UiKit.INK
		grid.add_child(UiKit.label(String(row.get("name", "")) + ("（倒下）" if down else ""), 17, UiKit.CINNABAR if down else color))
		grid.add_child(UiKit.label("%d 级" % int(row.get("level", 0)), 17, color))
		for key: String in COLUMNS:
			var cell := UiKit.label(str(int(row.get(key, 0))), 17, color)
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(cell)
	var foes := UiKit.label("对手：" + BattleReport.foe_text(r.get("foes", [])), 17, UiKit.INK)
	foes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(foes)
	var gains: Array = r.get("gains", [])
	if not gains.is_empty():
		var all := UiKit.label("所得：" + "　".join(PackedStringArray(gains)), 17, UiKit.CINNABAR)
		all.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(all)
