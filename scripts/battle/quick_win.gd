class_name QuickWin
## 秒胜（纯规则）：碰上比统领低很多级的普通小怪，不进战斗，对方望风而逃，当场算赢。
## 只给经验银两、算悬赏进度；不掉装备残页、不加羁绊和修为，免得拿来反复刷。有头目、精英的照常打。

## 统领比敌人高这么多级才算
const LEVEL_GAP := 15


static func can(stage: StageData, lead_level: int) -> bool:
	return lead_level - stage.enemy_level >= LEVEL_GAP \
		and stage.enemies.all(func(e: UnitData) -> bool: return not e.is_boss and e.elite_trait == &"")


## 这一带的小怪都能秒胜了（按地区等级上限算）：新贴的小悬赏不再给聚义令。
static func outgrown(region_max: int, lead_level: int) -> bool:
	return lead_level - region_max >= LEVEL_GAP


## 和打赢一样的经验银两（见 Encounters.rewards；秒胜的仗没有精英）。
static func rewards(stage: StageData) -> Dictionary:
	var n := stage.enemies.size()
	return {"exp": n * stage.enemy_level * Encounters.EXP_PER_LEVEL, "silver": n * roundi(stage.enemy_level * Encounters.SILVER_PER_LEVEL)}
