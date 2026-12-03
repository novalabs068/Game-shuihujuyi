class_name UnitData
extends Resource
## 一个好汉或敌人的静态数据（1 级属性）。加新好汉 = 在 data/heroes/ 加一个 .tres。

## 身份：天罡、地煞（以后还有江湖人物）；PROTAGONIST 是原创主角，不在卡池里
enum Rarity { NONE, DISHA, TIANGANG, PROTAGONIST }
## 品级：强弱，决定抽卡概率和星数上限。和身份无关，见设计文档「好汉卡牌与招募」
enum Tier { JIA, YI, BING, DING }
## 职业：战士、刺客（近战），射手、道士（远程），治疗（站后排，普攻要近身）。相克、出手范围等规则见 Roles
enum Role { WARRIOR, ASSASSIN, ARCHER, TAOIST, HEALER }
## 职业的单字，战斗日志和相克说明里用（和 UiKit.ROLE_TAGS 一致）
const ROLE_TAGS: Array[String] = ["战", "刺", "射", "道", "医"]
const ROLE_NAMES: Array[String] = ["战士", "刺客", "射手", "道士", "治疗"]

@export var id: StringName
@export var display_name: String
@export var nickname: String
@export var rarity: Rarity
@export var role: Role
@export var tier: Tier = Tier.DING
@export var sort_order := 0

@export_group("1 级属性")
@export var base_hp := 100
@export var base_atk := 10
@export var base_def := 10
@export var base_spd := 100
## 法抗：挡法术伤害（道士打的）。-1 = 按职业从防御折算（Roles.RES_RATIO），敌人多数用这个
@export var base_res := -1
## 敏捷：决定闪避率（见 Roles.dodge_chance），不随等级涨。-1 = 用职业的默认值
@export var base_agi := -1

@export_group("立绘")
## 由 tools/art_pipeline.py 生成：整身立绘、卡片半身像、出手顺序头像。原图都是脸朝右。
## 只存路径，用到 portrait / bust / face 时才载入：八十多个人物的高清立绘要是读数据时一起载入，
## 光贴图就要上千 MB，手机吃不消。没人用了，引擎会自己放掉。
@export_file("*.png") var portrait_path: String
@export_file("*.png") var bust_path: String
@export_file("*.png") var face_path: String
## 读写都按图来：读的时候按路径载入，写一张图就记下它的路径（复制一份 UnitData 也跟着走）
var portrait: Texture2D:
	get:
		return _picture(portrait_path)
	set(value):
		portrait_path = _path_of(value)
var bust: Texture2D:
	get:
		return _picture(bust_path)
	set(value):
		bust_path = _path_of(value)
var face: Texture2D:
	get:
		return _picture(face_path)
	set(value):
		face_path = _path_of(value)
## 俯视场景里的像素小人（全身、脸朝右），由 tools/pixel_pipeline.py 生成
@export var map_sprite: Texture2D
## 战斗里的高清小人（同一个人，按 2 倍高度切的，见 tools/battle_sprites.py）；没有就用 map_sprite
@export var battle_sprite: Texture2D

@export_group("技能")
## 普攻的样子（战斗里按这个放动作和特效）：slash 刀剑、thrust 枪矛、heavy 斧棒禅杖、fist 拳脚、claw 爪牙（野兽）、arrow 弓箭、throw 暗器飞石、cannon 火炮
@export var attack_style: StringName = &"slash"
## 普攻打几格（SkillData.Area）：大多数是单人，林冲的枪是穿透
@export var basic_area: SkillData.Area = SkillData.Area.SINGLE
@export var skill: SkillData
## 好汉的天赋（被动），点亮第 1 颗勾玉时解锁
@export var talent: TalentData
## 天赋现在的档次：0 未解锁、1 解锁、2 勾玉全亮强化。由 Stars.apply 在出战前设置
@export var talent_rank := 0
## 身上装的秘籍的效果（和天赋同一种写法，按 1 档算）。由 Miji.apply 在出战前设置
@export var miji_effect: TalentData

@export_group("装备")
## 身上装备（和「特效」类天赋）带来的特效（EquipData.EFFECTS 的键）。由 Stars.apply、Equipment.apply 在出战前设置
@export var gear_effects: Array[StringName] = []

@export_group("精英")
## 精英特性：&"iron" 铁甲（普攻伤害减半）、&"berserk" 狂暴（血量低于 30% 时攻击翻倍）。由遭遇战生成时设置
@export var elite_trait: StringName

@export_group("Boss")
@export var is_boss := false
## 血量第一次降到 50% 以下时给自己加的增益
@export var enrage_name := ""
@export var enrage_atk_bonus := 0.0
@export var enrage_turns := 3
## 血条叠成几管（只是显示：一管一个颜色，打掉一管血条碎开）
@export var boss_bars := 3
## 大体型：占一路的前后两格，把这一路整个堵住
@export var big := false
## 第二、第三阶段（血量降到 60%、30%）换成的绝招；没有就不换
@export var phase_skills: Array[SkillData] = []


## 实际的法抗（1 级）：填了就用填的，没填按职业从防御折算。
func res() -> int:
	return base_res if base_res >= 0 else roundi(base_def * Roles.RES_RATIO[role])


## 实际的敏捷：填了就用填的，没填用职业默认值。
func agi() -> int:
	return base_agi if base_agi >= 0 else Roles.DEFAULT_AGI[role]


## 按路径载入人物图（引擎有缓存，同一张图正被别处用着就直接拿来）；没有路径返回 null。
static func _picture(path: String) -> Texture2D:
	return null if path == "" else load(path) as Texture2D


## 一张图的路径；null 或不是从文件载入的图记成空。
static func _path_of(texture: Texture2D) -> String:
	if texture == null:
		return ""
	assert(texture.resource_path != "", "人物图要是 res:// 下的文件，按需载入才找得到")
	return texture.resource_path
