class_name Unlocks
## 境界开功能（纯规则）：新档从「无名」起，升一阶境界多看到几样功能，没开的先藏起来。
## 只管新档（有 FLAG 标记的）；以前的存档全部开着，用过的不收回。统领天赋的解锁在 Renown，数值不在这里。

## 新档标记：按境界一样样开
const FLAG := "unlock_by_realm"

const EQUIP := &"equip"
const STAR := &"star"
const JIAMA := &"jiama"
const MIJI := &"miji"
const BOOKS := &"books"
const BOND := &"bond"
const FORMATION := &"formation"
const COMMAND := &"command"
const SWEAR := &"swear"
const TRAIN := &"train"
const ARENA := &"arena"
const MINGQI := &"mingqi"
const MOUNT := &"mount"
const ARENA_HIGH := &"arena_high"

## 功能 → [第几阶境界开, 升阶时怎么说]
const FEATURES := {
	EQUIP: [1, "装备"],
	STAR: [1, "升星"],
	JIAMA: [1, "甲马"],
	MIJI: [2, "秘籍"],
	BOOKS: [2, "技能书"],
	BOND: [2, "羁绊"],
	FORMATION: [2, "阵法"],
	COMMAND: [3, "号令"],
	SWEAR: [3, "结义"],
	TRAIN: [3, "武学修炼"],
	ARENA: [3, "东京擂台"],
	MINGQI: [4, "名器"],
	MOUNT: [4, "坐骑"],
	ARENA_HIGH: [4, "高关擂台"],
}
## 擂台从这一关起算高关
const ARENA_HIGH_FROM := 8


static func realm_of(feature: StringName) -> int:
	return FEATURES[feature][0]


## gated：是不是新档（有 FLAG）。
static func open(feature: StringName, realm: int, gated: bool) -> bool:
	return not gated or realm >= realm_of(feature)


## 升到这一阶新开的功能，「新开：装备、升星、甲马」；没有返回空。
static func announce(realm: int) -> String:
	var names := PackedStringArray()
	for f: StringName in FEATURES:
		if realm_of(f) == realm:
			names.append(FEATURES[f][1])
	return "" if names.is_empty() else "新开：" + "、".join(names)
