extends Control
## 游戏入口：在开始界面、创建角色、江湖大地图、地点场景、编队、战斗之间切换画面。

## 统领不上阵：一个好汉都没有的时候打不了仗
const NO_TEAM_TEXT := "身边还没有好汉随行，统领一个人上不了阵。先去聚义厅招募，再在「编队」里选人。"

var _screen: Control


## 在大地图上按返回键：这么多秒内再按一次才退出
const QUIT_CONFIRM_SECONDS := 2.0

var _quit_armed_at := -100.0


func _ready() -> void:
	# 简体还是繁体：设置里选过的，或者跟系统语言（要在建主题之前，毛笔字跟着选）
	Hant.apply_saved()
	theme = UiKit.make_theme()
	_show_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


## 电脑上按 Esc 等同手机返回键，方便调试。
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()


## 手机返回键：先关最上面的弹窗；再退回上一层；在大地图和开始界面连按两次退出。
## 战斗和列传里不响应，免得误触丢了进度（里面有「撤退」「离开」按钮）。
func _go_back() -> void:
	if _screen == null:
		return
	for i in range(_screen.get_child_count() - 1, -1, -1):
		var child := _screen.get_child(i)
		if child is SettingsPanel or child is MarketPanel or child is ArenaPanel or child is BountyBoard:
			child.closed.emit()
			return
		if child.has_meta("close_on_back"):
			(child.get_meta("close_on_back") as Callable).call()
			return
	if _screen is BattleView or _screen is StoryView:
		return
	if _screen is WorldMapView or _screen is TitleScreen:
		_ask_quit()
	elif _screen.has_method("go_back"):
		_screen.call("go_back")
	elif _screen.has_signal("back_requested"):
		_screen.emit_signal("back_requested")
	else:
		_back_from_menu()


func _ask_quit() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _quit_armed_at <= QUIT_CONFIRM_SECONDS:
		get_tree().quit()
		return
	_quit_armed_at = now
	var toast := UiKit.label("再按一次返回键退出游戏", 24, UiKit.GOLD)
	toast.add_theme_constant_override("outline_size", 8)
	toast.add_theme_color_override("font_outline_color", Color.BLACK)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.z_index = 50
	add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.position.y -= 120
	var t := toast.create_tween()
	t.tween_interval(QUIT_CONFIRM_SECONDS - 0.4)
	t.tween_property(toast, "modulate:a", 0.0, 0.4)
	t.tween_callback(toast.queue_free)


func _show_title() -> void:
	var screen := TitleScreen.new()
	screen.new_game_requested.connect(_show_character_create)
	# 关掉游戏前在场景里坐下歇脚的：直接回到那个场景接着歇
	# 继续：回到上次所在的场景（在场景里坐下歇脚的，那张场景会接着歇）
	screen.continue_requested.connect(func() -> void: _go_home())
	_set_screen(screen)


func _show_character_create() -> void:
	var screen := CharacterCreate.new()
	screen.back_requested.connect(_show_title)
	screen.created.connect(func(player_name: String, origin: OriginData, gender: StringName) -> void:
		# 记进第一个空册（开始界面已经确认有空册），旧的那几册原样留着
		var n := SaveSlots.first_empty(SaveSlots.DIR)
		if n == 0:
			_show_title()
			return
		GameState.use_slot(n)
		GameState.new_game(player_name, origin, gender)
		_go_home())
	_set_screen(screen)


## 回「家」：主角现在所在的那张场景（地点或野外路）。打完仗、看完菜单、演完列传都回这里。
func _go_home(notice := "") -> void:
	var home := GameState.home_scene()
	if home == "":
		_show_map(notice)
		return
	_show_scene(home, notice)


## 江湖大地图：只能看、在所在地点用店铺，不能点了就走（地点之间要从场景的路口走过去）。
func _show_map(notice := "", focus_location: StringName = &"") -> void:
	var screen := WorldMapView.new()
	screen.notice = notice
	screen.focus_location = focus_location
	screen.map = GameDB.maps[GameState.DEFAULT_MAP]
	screen.back_requested.connect(_go_home.bind(""))
	screen.battle_requested.connect(func(stage: StageData, bonus: Dictionary) -> void: _start_battle(stage, &"", 0.0, bonus))
	screen.team_requested.connect(_show_team_select)
	screen.recruit_requested.connect(_show_recruit)
	screen.heroes_requested.connect(_show_heroes)
	screen.jianghu_requested.connect(_show_jianghu)
	screen.profile_requested.connect(_show_profile)
	screen.jiama_requested.connect(func(id: StringName) -> void:
		if GameState.use_jiama(id):
			var loc: LocationData = GameDB.maps[GameState.DEFAULT_MAP].location(id)
			_show_scene(loc.scene_id, "使用甲马，到了%s" % loc.display_name))
	# 设置里的「回开始界面」：存好档回去（换册、开新局都在开始界面）
	screen.title_requested.connect(func() -> void:
		GameState.save_game()
		_show_title())
	_set_screen(screen)


## 换画面时换配乐：大地图「江湖」、场景按场景配、战斗「战斗」、列传「列传」；菜单页不换曲。
func _play_music_for(screen: Control) -> void:
	if screen is WorldMapView or screen is TitleScreen or screen is CharacterCreate:
		Music.play(&"jianghu")
	elif screen is LocationView:
		Music.play((screen as LocationView).scene_data.music)
	elif screen is BattleView:
		Music.play(&"zhandou")
	elif screen is StoryView:
		Music.play(&"liezhuan")


func _show_profile() -> void:
	var screen := ProfileView.new()
	screen.back_requested.connect(_go_home.bind(""))
	screen.heroes_requested.connect(_show_heroes)
	screen.battle_requested.connect(func(stage: StageData, bonus: Dictionary) -> void: _start_battle(stage, &"", 0.0, bonus))
	_set_screen(screen)


func _show_bag() -> void:
	var screen := BagView.new()
	screen.back_requested.connect(_go_home.bind(""))
	screen.heroes_requested.connect(_show_heroes)
	screen.travel_requested.connect(func(id: StringName) -> void: _show_map("", id))
	_set_screen(screen)


func _show_jianghu() -> void:
	var screen := JiangHuView.new()
	screen.back_requested.connect(_go_home.bind(""))
	screen.heroes_requested.connect(_show_heroes)
	screen.travel_requested.connect(func(id: StringName) -> void: _show_map("", id))
	_set_screen(screen)


## 演一段列传。start_at 非 0 表示打完仗回来，接着往下演。
func _start_story(story: StoryData, start_at := 0) -> void:
	var screen := StoryView.new()
	screen.story = story
	screen.start_at = start_at
	screen.quit_requested.connect(_go_home.bind(""))
	screen.battle_requested.connect(_start_story_battle.bind(story))
	screen.finished.connect(_finish_story.bind(story))
	_set_screen(screen)


## 列传里的一仗：赢了拿普通战斗的经验银两，接着演；输了回大地图，这一段下次从头来。
func _start_story_battle(stage: StageData, resume_at: int, story: StoryData) -> void:
	if GameState.team().is_empty():
		_go_home(NO_TEAM_TEXT)
		return
	var screen := BattleView.new()
	screen.tactics = Prefs.tactics()
	screen.stage = stage
	screen.team = GameState.battle_team()
	screen.placement = GameState.placement()
	if screen.tactics:
		screen.tac_placement = GameState.tac_placement()
	screen.hero_levels = GameState.team_levels()
	# 在剧本里打仗前最后换的那张背景下打（五台山、瓦罐寺这些不是大地图上的地点）
	var where := StoryScript.background_before(StoryScript.load_file(story.script_path), resume_at)
	if where == "":
		where = String(story.location)
	screen.background = _battle_background(StringName(where))
	screen.place = where
	screen.start_hp = GameState.vitality.duplicate()
	screen.allow_retry = true
	screen.free_exit = true
	screen.retry_requested.connect(_start_story_battle.bind(stage, resume_at, story))
	var story_place := _place_name(where)
	screen.exit_requested.connect(func() -> void:
		GameState.record_battle(screen.model)
		GameState.add_report(BattleReport.build(screen.model, "列传", story_place, BattleReport.FLEE, _now()))
		GameState.save_game()
		_go_home())
	screen.finished.connect(func(won: bool) -> void:
		GameState.record_battle(screen.model)
		var report := BattleReport.build(screen.model, "列传", story_place, BattleReport.WIN if won else BattleReport.LOSE, _now())
		if not won:
			GameState.add_report(report)
			GameState.save_game()
			_go_home("「%s」没能打赢，下次从这一段开头再来。" % story.title)
			return
		var r: Dictionary = Encounters.rewards(screen.model)
		var ups := GameState.add_rewards(r["exp"], r["silver"])
		_add_base_gains(report, r)
		for up in ups:
			BattleReport.add_gain(report, up)
		var bond_text := GameState.record_win()
		BattleReport.add_gain(report, bond_text)
		GameState.add_report(report)
		GameState.save_game()
		_start_story(story, resume_at))
	_set_screen(screen)


## 「林冲、花荣重伤」这样的提示；没人重伤返回空。
func _wounded_text() -> String:
	var names := PackedStringArray()
	for u in GameState.team():
		if Vitality.is_wounded(GameState.vitality_of(u.id)):
			names.append(u.display_name)
	return "" if names.is_empty() else "%s重伤，记得歇脚或用药" % "、".join(names)


## 战场背景：这一带的水墨画（art/story/<地点>），还没画的用江湖大地图。
func _battle_background(where: StringName) -> Texture2D:
	var path := StoryScript.background_path(String(where))
	return load(path) if path != "" else GameDB.maps[GameState.DEFAULT_MAP].texture


## 列传演完：发奖励、记标记，回大地图。
func _finish_story(story: StoryData) -> void:
	GameState.set_flag(story.flag())
	var hero := GameDB.hero(story.hero)
	var parts := PackedStringArray(["「%s列传·%s」完成。" % [hero.display_name, story.title]])
	var gained := Rewards.grant(story.tokens, story.silver, 0)
	if gained != "":
		parts.append(gained)
	if story.souls > 0:
		GameState.souls[story.hero] = GameState.souls_of(story.hero) + story.souls
		parts.append("%s将魂 +%d" % [hero.display_name, story.souls])
	var bond_up := GameState.add_bond(story.hero, Bonds.STORY_POINTS)
	if GameState.unlocked(Unlocks.BOND):
		parts.append("与%s的羁绊 +%d" % [hero.display_name, Bonds.STORY_POINTS])
	if bond_up != "":
		parts.append(bond_up)
	var mingqi := GameState.claim_mingqi()
	if mingqi != "":
		parts.append(mingqi)
	var learned := Rewards.learn(story.martial)
	if learned != "":
		parts.append("%s传授了%s" % [hero.display_name, learned.trim_prefix("学会")])
	GameState.save_game()
	# 一条一行，回到场景后贴成一张字条（NoticeNote）
	_go_home("\n".join(parts))


func _show_heroes() -> void:
	var screen := HeroesView.new()
	screen.back_requested.connect(_go_home.bind(""))
	_set_screen(screen)


func _show_recruit() -> void:
	var screen := RecruitView.new()
	screen.back_requested.connect(_go_home.bind(""))
	screen.travel_requested.connect(func(id: StringName) -> void: _show_map("", id))
	_set_screen(screen)


## 走进一张场景（到了某个地点会有第一次来的奖励、路上缓口气，见 GameState.enter_scene）。
func _show_scene(scene_id: String, notice := "") -> void:
	var arrival := GameState.enter_scene(scene_id)
	var screen := LocationView.new()
	screen.scene_data = GameDB.scenes[scene_id]
	screen.notice = arrival + ("　" if arrival != "" and notice != "" else "") + notice
	screen.exit_requested.connect(_show_map.bind("", &""))
	screen.map_requested.connect(_show_map.bind("", &""))
	screen.scene_requested.connect(_show_scene)
	screen.story_requested.connect(_start_story)
	screen.battle_requested.connect(func(stage: StageData, bonus: Dictionary) -> void:
		_start_battle(stage, &"", 0.0, bonus, scene_id))
	screen.team_requested.connect(_show_team_select)
	screen.heroes_requested.connect(_show_heroes)
	screen.recruit_requested.connect(_show_recruit)
	screen.jianghu_requested.connect(_show_jianghu)
	screen.bag_requested.connect(_show_bag)
	screen.profile_requested.connect(_show_profile)
	_set_screen(screen)


## 关掉菜单：回到所在的场景（站回原地）。
func _back_from_menu(notice := "") -> void:
	_go_home(notice)


func _show_team_select() -> void:
	# 战棋模式：换成战棋的编队页（上面是战场棋盘，下面一排好汉）
	var screen: TeamSelect = TacticsTeamSelect.new() if Prefs.tactics() else TeamSelect.new()
	screen.start_requested.connect(func(heroes: Array[UnitData]) -> void:
		GameState.set_heroes(heroes)
		GameState.save_game()
		_back_from_menu())
	# 「归」不要这次的调整：TeamSelect 已经换回进来时的样子
	screen.back_requested.connect(_back_from_menu)
	_set_screen(screen)


## destination 非空表示这是赶路时的遭遇战：赢了接着走完，输了或撤退就留在原地。
## bonus 是打赢后额外的奖励（悬赏、奇遇、支线）：tokens、silver、experience、flag、text。
## return_scene 非空时，打完回到这个地点场景，否则回大地图。
func _start_battle(stage: StageData, destination: StringName, progress: float, bonus := {}, return_scene := "") -> void:
	if GameState.team().is_empty():
		_go_home(NO_TEAM_TEXT)
		return
	var screen := BattleView.new()
	screen.tactics = Prefs.tactics()
	screen.stage = stage if bonus.has("arena_round") or bonus.has("trial") else GameState.prepare_stage(stage)
	screen.team = GameState.battle_team()
	screen.placement = GameState.placement()
	if screen.tactics:
		screen.tac_placement = GameState.tac_placement()
	screen.hero_levels = GameState.team_levels()
	var where := destination if destination != &"" else GameState.location_id
	if return_scene != "":
		var sd: SceneData = GameDB.scenes[return_scene]
		where = sd.battle_bg if sd.battle_bg != &"" else sd.region
	screen.background = _battle_background(where)
	screen.place = String(where)
	# 擂台比武、投名状、开局小仗：开打前回满、打完不记伤；别的仗血量都接着上一仗
	var arena := bonus.has("arena_round") or bonus.has("trial") or bonus.has("opening")
	if not arena:
		screen.start_hp = GameState.vitality.duplicate()
	screen.allow_retry = arena
	screen.free_exit = arena
	screen.retry_requested.connect(_start_battle.bind(stage, destination, progress, bonus, return_scene))
	var leave := func(notice: String) -> void:
		_go_home(notice)
	var kind := _battle_kind(bonus)
	var place: String = (GameDB.scenes[return_scene] as SceneData).title if return_scene != "" else _place_name(where)
	screen.exit_requested.connect(func() -> void:
		GameState.add_report(BattleReport.build(screen.model, kind, place, BattleReport.FLEE, _now()))
		if not arena:
			GameState.record_battle(screen.model)
		GameState.save_game()
		leave.call(""))
	screen.finished.connect(func(won: bool) -> void:
		if not arena:
			GameState.record_battle(screen.model)
		GameState.finish_roamer(won)
		var bond_text := GameState.record_win() if won else ""
		var notice := ""
		var report := BattleReport.build(screen.model, kind, place, BattleReport.WIN if won else BattleReport.LOSE, _now())
		if won:
			var renown_before := GameState.renown()
			var r: Dictionary = Encounters.rewards(screen.model)
			var ups := GameState.add_rewards(r["exp"], r["silver"])
			_add_base_gains(report, r)
			# 修为：打赢一场和银两一样多
			GameState.xiuwei += r["silver"]
			var parts := PackedStringArray()
			if r["silver"] > 0:
				parts.append("修为 +%d" % r["silver"])
				BattleReport.add_gain(report, "修为 +%d" % r["silver"])
			if bonus.get("text", "") != "":
				parts.append(GameState.fill_text(String(bonus["text"])))
			# 悬赏给指定品质的装备；普通遇敌有机会掉一件凡品
			var drop: EquipData = null
			if bonus.has("equip_quality"):
				drop = Equipment.random_of(GameDB.equipment.values(), bonus["equip_quality"], screen.model.rng)
			elif bonus.is_empty() and screen.model.rng.randf() < Equipment.ENCOUNTER_DROP_CHANCE:
				drop = Equipment.random_of(GameDB.equipment.values(), EquipData.Quality.FAN, screen.model.rng)
			var extra := Rewards.grant(bonus.get("tokens", 0), bonus.get("silver", 0), bonus.get("experience", 0), drop, bonus.get("medicine", &""))
			if extra != "":
				parts.append(extra)
				BattleReport.add_gain(report, extra)
			# 残页（合成技能书用）：乙甲等悬赏、擂台指定关给；普通遇敌偶尔掉一张
			var page_count: int = bonus.get("pages", 0)
			if bonus.has("miji_quality"):
				page_count += [1, 3, 6, 10][int(bonus["miji_quality"])]
			elif bonus.is_empty() and screen.model.rng.randf() < Books.ENCOUNTER_PAGE_CHANCE:
				page_count += 1
			var scroll_text := Rewards.grant_pages(page_count)
			if scroll_text != "":
				parts.append(scroll_text)
				BattleReport.add_gain(report, scroll_text)
			GameState.set_flag(bonus.get("flag", ""))
			if bonus.has("arena_round"):
				GameState.record["arena"] = maxi(Arena.best(), bonus["arena_round"])
			if bonus.has("trial"):
				var up := GameState.pass_trial(bonus["trial"])
				if up != "":
					parts.append(up)
					BattleReport.add_gain(report, up)
			# 头目第一次被打败，记下来（算名望）
			for e in stage.enemies:
				if e.is_boss:
					GameState.set_flag("boss_" + String(e.id))
			var mingqi := GameState.claim_mingqi()
			if mingqi != "":
				parts.append(mingqi)
			var job_text := OddJobs.on_battle_won(stage)
			if job_text != "":
				parts.append(job_text)
			var city_text := GameState.city_on_battle_won(stage)
			if city_text != "":
				parts.append(city_text)
			parts.append_array(ups)
			if bond_text != "":
				parts.append(bond_text)
			for text in [mingqi, job_text, city_text] + Array(ups) + [bond_text]:
				BattleReport.add_gain(report, text)
			if GameState.can_try_trial() and not Renown.can_try(GameState.realm, renown_before):
				parts.append("江湖名望到了 %d，可以去主角页纳「投名状」升境界了" % GameState.renown())
			var hurt := _wounded_text()
			if hurt != "" and not arena:
				parts.append(hurt)
			# 一条一行，回到场景后贴成一张字条（NoticeNote）
			notice = "\n".join(parts)
		else:
			notice = "" if arena else "败下阵来，全队都受了重伤。先歇歇脚、吃点药再走。"
		GameState.add_report(report)
		GameState.save_game()
		leave.call(notice))
	_set_screen(screen)


## 战报里这一仗的来历：看 main 收到的额外奖励（bonus）是哪一种。
func _battle_kind(bonus: Dictionary) -> String:
	if bonus.has("opening"):
		return "初出茅庐"
	if bonus.has("arena_round"):
		return "擂台"
	if bonus.has("trial"):
		return "投名状"
	if bonus.has("equip_quality"):
		return "悬赏"
	if not bonus.is_empty():
		return "奇遇"
	return "遇敌"


## 战报里的地点名：大地图上的地点用它的名字，是场景的用场景名；都不是就写眼下所在的地点。
func _place_name(where: StringName) -> String:
	var loc: LocationData = GameDB.maps[GameState.DEFAULT_MAP].location(where)
	if loc != null:
		return loc.display_name
	if GameDB.scenes.has(String(where)):
		return (GameDB.scenes[String(where)] as SceneData).title
	return GameState.location_name()


## 打赢的基本所得（经验、银两）记进战报。
func _add_base_gains(report: Dictionary, r: Dictionary) -> void:
	if r["exp"] > 0:
		BattleReport.add_gain(report, "经验 +%d" % r["exp"])
	if r["silver"] > 0:
		BattleReport.add_gain(report, "银两 +%d" % r["silver"])


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _set_screen(screen: Control) -> void:
	_play_music_for(screen)
	if _screen != null:
		_ink_transition()
		_screen.queue_free()
	_screen = screen
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _ink != null:
		move_child(_ink, -1)


## 换画面的墨晕：先把旧画面拍一张盖在最上面，一团墨从中间晕开把它盖满（INK_SPREAD 秒），
## 再连墨带旧画面一起淡掉，露出新画面（INK_FADE 秒）。新画面马上就换好了，只是被盖着；过渡中挡住点击。
const INK_SPREAD := 0.2
const INK_FADE := 0.3
const INK_COLOR := Color("1f1712")

var _ink: Control
var _ink_texture: GradientTexture2D


func _ink_transition() -> void:
	if _ink != null:
		_ink.queue_free()
	var shot := get_viewport().get_texture().get_image()
	if shot == null or shot.is_empty():
		return
	var cover := Control.new()
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.z_index = 100
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ink = cover
	var old := TextureRect.new()
	old.texture = ImageTexture.create_from_image(shot)
	old.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	old.stretch_mode = TextureRect.STRETCH_SCALE
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(old)
	old.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _ink_texture == null:
		# 圆心实墨，七成以外慢慢化开
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		g.colors = PackedColorArray([INK_COLOR, INK_COLOR, Color(INK_COLOR, 0.0)])
		_ink_texture = GradientTexture2D.new()
		_ink_texture.gradient = g
		_ink_texture.fill = GradientTexture2D.FILL_RADIAL
		_ink_texture.fill_from = Vector2(0.5, 0.5)
		_ink_texture.fill_to = Vector2(0.5, 0.0)
		_ink_texture.width = 256
		_ink_texture.height = 256
	var blot := TextureRect.new()
	blot.texture = _ink_texture
	blot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	blot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(blot)
	# 墨团最后要盖满整个屏幕：实墨的半径（边长的 0.35）要大过半条对角线
	var view := get_viewport_rect().size
	var side := view.length() * 1.5
	blot.size = Vector2(side, side)
	blot.position = (view - blot.size) / 2
	blot.pivot_offset = blot.size / 2
	blot.scale = Vector2(0.05, 0.05)
	var t := cover.create_tween()
	t.tween_property(blot, "scale", Vector2.ONE, INK_SPREAD).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(old.hide)
	t.tween_property(cover, "modulate:a", 0.0, INK_FADE).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		cover.queue_free()
		if _ink == cover:
			_ink = null)
