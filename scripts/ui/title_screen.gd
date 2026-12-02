class_name TitleScreen
extends Control
## 开始界面：新游戏 / 继续游戏。背景是一幅梁山泊水墨（崖上一面「替天行道」杏黄旗），左边留白处竖排大标题和按钮。

signal new_game_requested
signal continue_requested

## 开始画面背景：梁山泊水墨，崖上杏黄旗（见 art/prompts/title_bg.txt）。
## 旗面「替天行道」已经画进图里（tools/title_flag.py，底图 art/source/ui/title_bg.jpg），跟着背景缩放裁切，不会对不上
const BG_TEXTURE := "res://art/ui/title_bg.jpg"


func _ready() -> void:
	var bg := TextureRect.new()
	bg.texture = load(BG_TEXTURE)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 竖排大标题，旁边一行小字和一方「聚义」印
	var title := UiKit.brush_label(UiKit.vertical_text("水浒聚义"), 118, UiKit.INK)
	title.add_theme_constant_override("line_spacing", -28)
	title.position = Vector2(340, 56)
	add_child(title)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 20)
	side.position = Vector2(270, 90)
	add_child(side)
	var sub := UiKit.brush_label(UiKit.vertical_text("一人一刀　闯荡水浒江湖"), 28, Color("5a3a22"))
	sub.add_theme_constant_override("line_spacing", -8)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(sub)
	var seal := UiKit.seal_label("聚义", 22, true)
	seal.rotation = deg_to_rad(-5)
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(seal)

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 24)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.position = Vector2(46, 150)
	buttons.custom_minimum_size = Vector2(220, 0)
	add_child(buttons)
	var resume := UiKit.plaque_button("继续游戏", Vector2(220, 70), true, 34)
	resume.disabled = not GameState.has_save()
	resume.pressed.connect(func() -> void: continue_requested.emit())
	buttons.add_child(resume)
	var fresh := UiKit.plaque_button("新游戏", Vector2(200, 62), false, 30)
	fresh.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fresh.pressed.connect(func() -> void: new_game_requested.emit())
	buttons.add_child(fresh)
	var settings := UiKit.plaque_button("设　置", Vector2(200, 62), false, 30)
	settings.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings.pressed.connect(func() -> void:
		var panel := SettingsPanel.new()
		panel.allow_restart = false
		add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.closed.connect(panel.queue_free))
	buttons.add_child(settings)
	if GameState.has_save():
		var note := UiKit.label("新游戏会覆盖现在的存档\n（%s）" % GameState.player_name, 14, Color("5a3a2a"))
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		buttons.add_child(note)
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
