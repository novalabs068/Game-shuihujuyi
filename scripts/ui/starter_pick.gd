class_name StarterPick
extends Control
## 第一次五连之前的四选一：在有列传的四位好汉里挑一位，这位就是五连里必出的那张五玉。
## 挑中的是谁，第一段列传马上能在东京看。

signal picked(hero_id: StringName)
signal closed

## 好汉 id → 一句话：他的故事从哪儿说起
const CHOICES := {
	&"lin_chong": "八十万禁军教头，\n一步步被逼上梁山",
	&"lu_zhishen": "三拳打死镇关西，\n倒拔垂杨柳",
	&"wu_song": "景阳冈上打虎，血溅鸳鸯楼",
	&"yang_zhi": "将门之后，失了生辰纲",
}
const CARD_SIZE := Vector2(220, 330)


## 还没招到的那几位。
static func open_choices() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in CHOICES:
		if not GameState.owns(id):
			out.append(id)
	return out


func _ready() -> void:
	var choices := open_choices()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.01, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := UiKit.design_frame(self)
	var title := UiKit.page_title("挑一位好汉结伴", "聚义", 46)
	frame.add_child(title)
	title.position = Vector2(40, 26)
	var sub := UiKit.label("第一次五连必出五玉，就是你挑的这一位。他的列传马上能看，另外三位以后还能招到。", 20, UiKit.WOOD_TEXT)
	frame.add_child(sub)
	sub.position = Vector2(44, 100)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 60)
	frame.add_child(row)
	var n := choices.size()
	row.position = Vector2((1280 - CARD_SIZE.x * n - 60 * (n - 1)) / 2, 148)
	var back := UiKit.back_button()
	frame.add_child(back)
	back.position = Vector2(1208, 24)
	back.pressed.connect(func() -> void: closed.emit())
	for id: StringName in choices:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 12)
		row.add_child(col)
		col.add_child(HeroCard.make(GameDB.hero(id), CARD_SIZE))
		var line := UiKit.label(CHOICES[id], 18, UiKit.WOOD_TEXT)
		line.custom_minimum_size = Vector2(CARD_SIZE.x, 56)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(line)
		var b := UiKit.plaque_button("就选他", Vector2(190, 60), true)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: picked.emit(id))
		col.add_child(b)
