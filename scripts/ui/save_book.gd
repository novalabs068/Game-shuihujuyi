class_name SaveBook
extends Control
## 存档册：盖在开始界面上，五格从上到下，一格一册（一位统领闯的江湖）。
## 有档的格写头像、名字、职业·出身、等级·境界、好汉几位、在哪、上次存档的时间，右边「删」「进入」；
## 空册写「空册」。「删」要在确认框里再点一次「烧掉」才删。

## 点了某册的「进入」
signal slot_chosen(n: int)
signal closed

## 每格的高
const ROW_HEIGHT := 92.0
## 头像边长
const FACE := 72

var _rows: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_meta("close_on_back", func() -> void: closed.emit())
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.06, 0.04, 0.6)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_box())
	panel.custom_minimum_size = Vector2(880, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	head.add_child(UiKit.brush_label("存　档", 38, UiKit.INK))
	var hint := UiKit.label("最多%s册，一册是一位统领闯的江湖；进哪册就接着哪册玩" % UiKit.cn_number(SaveSlots.MAX), 16, UiKit.INK_DIM)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hint)
	var back := UiKit.back_button()
	back.pressed.connect(func() -> void: closed.emit())
	head.add_child(back)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	v.add_child(_rows)
	_refresh()
	# 弹出来：渐显、从九成大小放到原大（和确认框一样）
	modulate.a = 0.0
	panel.resized.connect(func() -> void: panel.pivot_offset = panel.size / 2)
	panel.scale = Vector2(0.9, 0.9)
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, ConfirmDialog.POP_SECONDS)
	t.tween_property(panel, "scale", Vector2.ONE, ConfirmDialog.POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh() -> void:
	for c in _rows.get_children():
		c.queue_free()
	for n in range(1, SaveSlots.MAX + 1):
		_rows.add_child(_row(n, SaveSlots.summary(SaveSlots.DIR, n)))


func _row(n: int, d: Dictionary) -> Control:
	var current := not d.is_empty() and n == GameState.slot
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color("f3e8cf") if not d.is_empty() else Color("e6d9ba", 0.6)
	s.border_color = UiKit.CINNABAR if current else Color("b99c66")
	s.set_border_width_all(3 if current else 1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(8)
	s.content_margin_left = 12
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size.y = ROW_HEIGHT
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var num := UiKit.brush_label(UiKit.cn_number(n), 30, UiKit.INK_DIM)
	num.custom_minimum_size.x = 30
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(num)
	if d.is_empty():
		var empty := UiKit.label("空册　　点「新游戏」会记在这里", 18, UiKit.INK_DIM)
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(empty)
		return p
	var origin: OriginData = GameDB.origins.get(d["origin"])
	var face := UiKit.picture(_face(origin, d["gender"]), FACE)
	h.add_child(face)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	info.add_child(top)
	top.add_child(UiKit.brush_label(d["name"], 30, UiKit.INK))
	if origin != null:
		var job := UiKit.label("%s · %s" % [UiKit.ROLE_NAMES[origin.unit.role], origin.display_name], 17, UiKit.INK_DIM)
		job.size_flags_vertical = Control.SIZE_SHRINK_END
		top.add_child(job)
	if current:
		var mark := UiKit.seal_label("上次玩的", 15)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(mark)
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var now := int(Time.get_unix_time_from_system())
	info.add_child(UiKit.label("%s级 · %s　好汉 %d 位 · 在%s　　%s" % [
		UiKit.cn_number(d["level"]), Renown.realm_name(d["realm"]), d["heroes"],
		_place(d["location"]), SaveSlots.when_text(int(d["saved_at"]) + bias, now + bias)], 17, UiKit.INK))
	var del := UiKit.button("删", Vector2(64, 64), 22)
	del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	del.pressed.connect(_ask_delete.bind(n, d))
	h.add_child(del)
	var go := UiKit.plaque_button("进　入", Vector2(150, 64), current, 26)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(func() -> void: slot_chosen.emit(n))
	h.add_child(go)
	return p


static func _face(origin: OriginData, gender: StringName) -> Texture2D:
	if origin == null:
		return null
	if gender == GameState.GENDER_FEMALE and origin.face_female_path != "":
		return load(origin.face_female_path)
	return origin.unit.face


static func _place(id: StringName) -> String:
	var loc: LocationData = GameDB.maps[GameState.DEFAULT_MAP].location(id)
	return loc.display_name if loc != null else "江湖"


## 烧掉一册：确认框加在开始界面上（返回键先关确认框，再关存档册）。
func _ask_delete(n: int, d: Dictionary) -> void:
	var text := "%s · %s级 · 好汉 %d 位\n烧掉就找不回来了。" % [d["name"], UiKit.cn_number(d["level"]), d["heroes"]]
	var dialog := ConfirmDialog.ask(get_parent(), "烧掉第%s册？" % UiKit.cn_number(n), text, "烧　掉")
	dialog.confirmed.connect(func() -> void:
		GameState.delete_slot(n)
		_refresh())
