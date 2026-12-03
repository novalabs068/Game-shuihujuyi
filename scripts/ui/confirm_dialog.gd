class_name ConfirmDialog
extends Control
## 二次确认的小弹窗（烧掉存档、丢掉编队调整这类收不回来的事）：底下压暗，中间一张宣纸面板，
## 一句标题、一段说明、两个按钮。左边朱漆主按钮是「安全」的那个（留着、接着调整），右边乌木按钮才真的去做。
## 点空白处、手机返回键都等于点安全的那个。加到画面（main 的 _screen）的直接子节点上，返回键才找得到它。

## 点了右边「去做」的按钮
signal confirmed
## 点了安全的按钮、点了空白处或按了返回键
signal cancelled

## 弹出来的时长（秒）：底下压暗、面板从九成大小放到原大
const POP_SECONDS := 0.16

var title := ""
var body := ""
## 安全的按钮（朱漆，默认）
var keep_text := "留　着"
## 真去做的按钮（乌木）；空字符串时只有一个按钮（只是告知）
var go_text := ""

var _panel: PanelContainer
var _done := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_meta("close_on_back", _cancel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_cancel())
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_box())
	_panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_panel.add_child(v)
	v.add_child(UiKit.brush_label(title, 36, UiKit.CINNABAR))
	if body != "":
		var text := UiKit.label(body, 20, UiKit.INK)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 500
		v.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	v.add_child(row)
	var keep := UiKit.plaque_button(keep_text, Vector2(200, 64), true, 28)
	keep.pressed.connect(_cancel)
	row.add_child(keep)
	if go_text != "":
		var go := UiKit.plaque_button(go_text, Vector2(200, 64), false, 28)
		go.pressed.connect(_confirm)
		row.add_child(go)
	# 弹出来：压暗渐显，面板从九成大小放到原大
	modulate.a = 0.0
	_panel.resized.connect(func() -> void: _panel.pivot_offset = _panel.size / 2)
	_panel.scale = Vector2(0.9, 0.9)
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, POP_SECONDS)
	t.tween_property(_panel, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _confirm() -> void:
	if _done:
		return
	_done = true
	confirmed.emit()
	queue_free()


func _cancel() -> void:
	if _done:
		return
	_done = true
	cancelled.emit()
	queue_free()


## 弹一个确认框：parent 一般是当前画面。返回弹窗本身，接它的 confirmed / cancelled。
static func ask(parent: Node, p_title: String, p_body: String, p_go := "", p_keep := "留　着") -> ConfirmDialog:
	var d := ConfirmDialog.new()
	d.title = p_title
	d.body = p_body
	d.go_text = p_go
	d.keep_text = p_keep
	parent.add_child(d)
	return d
