class_name TitleScreen
extends Control
## 开始界面：继续游戏 / 存档 / 新游戏，右上角齿轮是设置。背景是一幅梁山泊水墨（崖上一面「替天行道」杏黄旗），
## 左边留白处：横排大标题、一行小字和「聚义」印，下面一列按钮（2026-12 改版：原来三列竖排挤在左边四百来像素里）。

## 开新游戏（已经确认有空册）
signal new_game_requested
## 进 GameState.slot 那册接着玩（「继续游戏」或存档册里点了「进入」）
signal continue_requested

## 开始画面背景：梁山泊水墨，崖上杏黄旗（见 art/prompts/title_bg.txt）。
## 旗面「替天行道」已经画进图里（tools/title_flag.py，底图 art/source/ui/title_bg.jpg），跟着背景缩放裁切，不会对不上
const BG_TEXTURE := "res://art/ui/title_bg.jpg"
## 标题和按钮这一列的左边距
const LEFT := 84.0

var _resume: Button
var _resume_note: Label
var _saves: Button


func _ready() -> void:
	var bg := TextureRect.new()
	bg.texture = load(BG_TEXTURE)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 横排大标题，下面一行小字和一方「聚义」印
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	head.position = Vector2(LEFT, 64)
	add_child(head)
	head.add_child(UiKit.brush_label("水浒聚义", 112, UiKit.INK))
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 14)
	head.add_child(sub_row)
	sub_row.add_child(UiKit.brush_label("一人一刀　闯荡水浒江湖", 30, Color("5a3a22")))
	var seal := UiKit.seal_label("聚义", 20)
	seal.rotation = deg_to_rad(-5)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub_row.add_child(seal)

	# 一列按钮：继续游戏（下面一行小字写是哪册）、存档、新游戏
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 18)
	buttons.position = Vector2(LEFT + 26, 330)
	buttons.custom_minimum_size = Vector2(260, 0)
	add_child(buttons)
	_resume = UiKit.plaque_button("继续游戏", Vector2(260, 72), true, 34)
	_resume.pressed.connect(func() -> void: continue_requested.emit())
	buttons.add_child(_resume)
	_resume_note = UiKit.label("", 17, Color("5a3a2a"))
	_resume_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons.add_child(_resume_note)
	_saves = UiKit.plaque_button("存　档", Vector2(230, 64), false, 30)
	_saves.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_saves.pressed.connect(_open_saves)
	buttons.add_child(_saves)
	var fresh := UiKit.plaque_button("新游戏", Vector2(230, 64), false, 30)
	fresh.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fresh.pressed.connect(_on_new_game)
	buttons.add_child(fresh)

	# 右上角齿轮：设置
	var settings := UiKit.copper_button("设置", 64, 19, true)
	add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	settings.offset_left = -64 - 20
	settings.offset_right = -20
	settings.offset_top = 16
	settings.offset_bottom = 16 + 64
	settings.pressed.connect(func() -> void:
		var panel := SettingsPanel.new()
		panel.allow_restart = false
		add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.closed.connect(panel.queue_free))

	# 右下角的版本号
	var ver := UiKit.label("版本 %s　单机离线，没有任何付费" % UiKit.version(), 14, Color("efe3c6"))
	ver.add_theme_constant_override("outline_size", 4)
	ver.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	add_child(ver)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -420
	ver.offset_top = -40
	ver.offset_right = -16
	ver.offset_bottom = -12
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_refresh()


## 「继续游戏」能不能点、下面写哪册；「存档」一册都没有时灰掉。
func _refresh() -> void:
	_resume.disabled = not GameState.has_save()
	_resume_note.text = _note() if GameState.has_save() else "还没有存档，点「新游戏」开一局"
	_saves.disabled = SaveSlots.count(SaveSlots.DIR) == 0


## 「无名 · 射手 · 二级 · 在东京」
static func _note() -> String:
	var parts := PackedStringArray([GameState.player_name])
	var o := GameState.origin()
	if o != null:
		parts.append(UiKit.ROLE_NAMES[o.unit.role])
	parts.append("%s级" % UiKit.cn_number(GameState.level))
	var place := GameState.location_name()
	if place != "":
		parts.append("在" + place)
	return " · ".join(parts)


func _open_saves() -> void:
	var book := SaveBook.new()
	add_child(book)
	book.closed.connect(func() -> void:
		book.queue_free()
		_refresh())
	book.slot_chosen.connect(func(n: int) -> void:
		GameState.use_slot(n)
		continue_requested.emit())


## 新游戏：有空册就去起名；五册都满了先提示去烧掉一册（不悄悄覆盖）。
func _on_new_game() -> void:
	if SaveSlots.first_empty(SaveSlots.DIR) > 0:
		new_game_requested.emit()
		return
	var dialog := ConfirmDialog.ask(self, "存档满了",
		"%s册存档都有人了。先在「存档」里烧掉一册，再开新游戏。" % UiKit.cn_number(SaveSlots.MAX), "打开存档", "算　了")
	dialog.confirmed.connect(_open_saves)
