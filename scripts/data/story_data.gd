class_name StoryData
extends Resource
## 好汉列传的一段。招到这位好汉、打完前一段后解锁：
## 好汉站在 location 的场景里，走过去和他说话开始。
## 剧情写在 script_path 指向的文本文件里，格式见 StoryScript。

@export var id: StringName
@export var hero: StringName
## 第几段（从 1 开始），前一段打完才解锁这一段。
## id 是存档标记，补段后不改：例 wu_song_2 是「斗杀西门庆」，排第 3 段
@export var order := 1
@export var title: String
@export var location: StringName
## 这一段能看的时候，好汉站在哪张场景的哪一格等着；走过去和他说话才开始（见 LocationView）
@export var scene: String
@export var cell: Vector2i
@export var recommended_level := 1
## 合传：除了 hero，还要招到这几位才能看（例：吴用「智取生辰纲」要有杨志）。
## 合传是支线，没看也不挡后面的段。
@export var with_heroes: Array[StringName] = []
## 建议先看的那一段的 id（不看也能玩，只在江湖榜上提醒，免得先知道结局）
@export var read_after: StringName = &""
@export_file("*.txt") var script_path: String

@export_group("奖励")
@export var tokens := 0
@export var silver := 0
## 这位好汉的将魂
@export var souls := 0
## 打完这一段，好汉传授给主角的武学
@export var martial: MartialData


func is_joint() -> bool:
	return not with_heroes.is_empty()


## 还没招到的合传好汉。owns：好汉 id → 招到没有。
func missing_heroes(owns: Callable) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in with_heroes:
		if not owns.call(id):
			out.append(id)
	return out


## 前面的段都打完了（合传不算在内）。done：StoryData → 打完没有。
## 后来补进中间的段（例：武松「兄弟相逢」），旧存档可能已经看过它后面的段：
## 某段没看，但这位好汉排在它后面的段已经看过了，就当它不挡路，可以回头补看。
func reached(all: Array[StoryData], done: Callable) -> bool:
	for s in all:
		if s.hero == hero and s.order < order and not s.is_joint() and not done.call(s) and not _passed(s, all, done):
			return false
	return true


## 这位好汉排在 s 后面的段（合传不算）已经看过了一段。
static func _passed(s: StoryData, all: Array[StoryData], done: Callable) -> bool:
	for later in all:
		if later.hero == s.hero and later.order > s.order and not later.is_joint() and done.call(later):
			return true
	return false


func flag() -> String:
	return "story_" + String(id)
