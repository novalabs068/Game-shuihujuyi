class_name SaveSlots
extends RefCounted
## 存档册：最多五册，一册是一位统领闯的江湖（一局游戏）。
## 每册一个文件 <dir>/slot<n>.json；<dir>/index.json 记着上次玩的是第几册。
## 只管文件和摘要，不碰 GameState（方便测试；GameState 读写存档时用这里给的路径）。
## 所有函数都带 dir 参数：游戏里用 DIR，测试用临时目录，免得碰到玩家的真存档。

## 最多几册
const MAX := 5
## 游戏里存档册放的目录
const DIR := "user://saves"
## 多存档以前唯一的那份存档（0.3.33 及以前）。第一次打开新版本时复制进第一册，原文件不动
## （各 worktree、旧版本的游戏还在读它）
const LEGACY_PATH := "user://save.json"


static func slot_path(dir: String, n: int) -> String:
	return "%s/slot%d.json" % [dir, n]


static func _index_path(dir: String) -> String:
	return dir + "/index.json"


static func has_slot(dir: String, n: int) -> bool:
	return n >= 1 and n <= MAX and FileAccess.file_exists(slot_path(dir, n))


## 有档的册数。
static func count(dir: String) -> int:
	var n := 0
	for i in range(1, MAX + 1):
		if has_slot(dir, i):
			n += 1
	return n


## 第一个空册的序号；五册都满了返回 0。
static func first_empty(dir: String) -> int:
	for i in range(1, MAX + 1):
		if not has_slot(dir, i):
			return i
	return 0


## 上次玩的是第几册；记的那册没档了（被删了），就取最近存过的一册；一册都没有返回 0。
static func current(dir: String) -> int:
	var n := 0
	if FileAccess.file_exists(_index_path(dir)):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_index_path(dir)))
		if parsed is Dictionary:
			n = int((parsed as Dictionary).get("current", 0))
	if has_slot(dir, n):
		return n
	var best := 0
	var best_time := -1
	for i in range(1, MAX + 1):
		if has_slot(dir, i):
			var t := FileAccess.get_modified_time(slot_path(dir, i))
			if t > best_time:
				best = i
				best_time = t
	return best


static func set_current(dir: String, n: int) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(_index_path(dir), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"current": n}))


## 烧掉一册（删文件）。
static func delete(dir: String, n: int) -> void:
	if has_slot(dir, n):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(dir, n)))


## 旧存档搬家：存档册里还一册都没有、旧的 save.json 在，就复制成第一册，记成上次玩的。
## 原文件留着不删。旧档里没记存档时间，补上旧文件的修改时间（存档册里「上次玩的时间」才对）。返回是否搬了。
static func migrate(dir: String, legacy_path: String) -> bool:
	if count(dir) > 0 or not FileAccess.file_exists(legacy_path):
		return false
	DirAccess.make_dir_recursive_absolute(dir)
	var text := FileAccess.get_file_as_string(legacy_path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary and not (parsed as Dictionary).has("saved_at"):
		(parsed as Dictionary)["saved_at"] = FileAccess.get_modified_time(legacy_path)
		text = JSON.stringify(parsed, "\t")
	var f := FileAccess.open(slot_path(dir, 1), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	set_current(dir, 1)
	return true


## 一册的摘要（存档册里每格要写的东西）；空册或读不出来返回空字典。
## {name, origin, gender, level, realm, heroes, location, scene, saved_at, play_seconds}
static func summary(dir: String, n: int) -> Dictionary:
	if not has_slot(dir, n):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot_path(dir, n)))
	if not parsed is Dictionary:
		return {}
	var data: Dictionary = parsed
	if String(data.get("name", "")) == "":
		return {}
	var record: Dictionary = data.get("record", {})
	return {
		"name": String(data.get("name", "")),
		"origin": StringName(data.get("origin", "")),
		"gender": StringName(data.get("gender", "male")),
		"level": int(data.get("level", 1)),
		"realm": int(data.get("realm", 0)),
		"heroes": (data.get("owned", []) as Array).size(),
		"location": StringName(data.get("location", "")),
		"scene": String(data.get("scene", "")),
		# 存档里记的时间；没记的（很旧的档）用文件修改时间
		"saved_at": int(data.get("saved_at", FileAccess.get_modified_time(slot_path(dir, n)))),
		"play_seconds": float(record.get("play_seconds", 0.0)),
	}


## 「今天 05:58」「昨天 21:10」「11月29日」：存档册里写上次存档的时间。now、saved_at 都是本地时间的 unix 秒。
static func when_text(saved_at: int, now: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(saved_at)
	var today := Time.get_datetime_dict_from_unix_time(now)
	var day_start := now - int(today["hour"]) * 3600 - int(today["minute"]) * 60 - int(today["second"])
	if saved_at >= day_start:
		return "今天 %02d:%02d" % [d["hour"], d["minute"]]
	if saved_at >= day_start - 86400:
		return "昨天 %02d:%02d" % [d["hour"], d["minute"]]
	if d["year"] != today["year"]:
		return "%d年%d月%d日" % [d["year"], d["month"], d["day"]]
	return "%d月%d日" % [d["month"], d["day"]]
