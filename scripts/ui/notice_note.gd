class_name NoticeNote
extends PanelContainer
## 一张宣纸字条：打完仗、看完列传之后的一串所得、升级、提醒，每条一行，长的自动折行，不会伸出屏幕。
## 按条数停够了才淡掉，点一下屏幕就提前收（这一下照样传给底下，不耽误走路）。
## 一句话说得完的短提示（「住了一晚，全队气血回满」）还是用各画面自己的小飘字，见 fits_toast。

## 字条宽度（内容区）、离屏幕上边多远
const WIDTH := 620.0
const TOP := 96.0
## 正文字号、行距
const FONT_SIZE := 23
const SEPARATION := 6
## 停多久：基础几秒，每多一条加几秒，最多几秒
const HOLD_BASE := 2.5
const HOLD_PER_LINE := 0.8
const HOLD_MAX := 9.0
## 一条一条亮出来的间隔
const STAGGER := 0.08
## 短提示最多几个字还用飘字
const TOAST_MAX_CHARS := 24
const INK := Color("2a2420")
const DIM := Color("7a6a58")
const LINE_RED := Color("a8231a")

var _closing := false
var _ready_at := 0


## 这句话短到一行飘字就说得完。
static func fits_toast(text: String) -> bool:
	return not "\n" in text and text.length() <= TOAST_MAX_CHARS


## 在 parent 上方正中贴一张字条；text 按换行分条。
static func pop(parent: Control, text: String) -> NoticeNote:
	var note := NoticeNote.new()
	note._build(text.split("\n", false))
	parent.add_child(note)
	return note


func _build(lines: PackedStringArray) -> void:
	add_theme_stylebox_override("panel", UiKit.note_box())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 50
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", SEPARATION)
	margin.add_child(v)
	var labels: Array[Control] = []
	for line in lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		# 每条前面一个朱红小方点，像批注
		var dot := ColorRect.new()
		dot.color = LINE_RED
		dot.custom_minimum_size = Vector2(7, 7)
		dot.pivot_offset = dot.custom_minimum_size / 2
		dot.rotation = PI / 4
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var dot_box := CenterContainer.new()
		dot_box.custom_minimum_size = Vector2(12, FONT_SIZE * 1.4)
		dot_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		dot_box.add_child(dot)
		row.add_child(dot_box)
		var l := UiKit.label(line, FONT_SIZE, INK)
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		l.custom_minimum_size.x = WIDTH - 22
		row.add_child(l)
		row.modulate.a = 0.0
		v.add_child(row)
		labels.append(row)
	var hint := UiKit.label("点一下收起", 16, DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint)
	modulate.a = 0.0
	_appear.call_deferred(labels, lines.size())


func _appear(rows: Array[Control], count: int) -> void:
	reset_size()
	var parent := get_parent() as Control
	position = Vector2((parent.size.x - size.x) / 2, TOP)
	pivot_offset = size / 2
	scale = Vector2(0.96, 0.96)
	_ready_at = Time.get_ticks_msec() + 250
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, 0.2)
	t.tween_property(self, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	for k in rows.size():
		t.tween_property(rows[k], "modulate:a", 1.0, 0.15).set_delay(0.1 + k * STAGGER)
	await get_tree().create_timer(minf(HOLD_BASE + count * HOLD_PER_LINE, HOLD_MAX)).timeout
	close()


## 收起：淡出后删掉。
func close() -> void:
	if _closing or not is_inside_tree():
		return
	_closing = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_callback(queue_free)


## 点一下屏幕任何地方就收起（刚出来那一下不算，免得结算时多点的一下把它点掉）。不吞掉这次点击。
func _input(event: InputEvent) -> void:
	if Time.get_ticks_msec() < _ready_at or _ready_at == 0:
		return
	var click := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	if (click != null and click.pressed) or (touch != null and touch.pressed):
		close()
