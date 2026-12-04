class_name QuickWin
## 秒胜（纯规则）：碰上比统领低很多级的普通小怪，不进战斗画面，在后台用现在的队伍真打一场自动战斗（simulate），
## 打赢了就当场算赢、照样掉血；打不赢（比如统领带着几个 1 级好汉、血也不多）就照常进战斗。
## 经验只给一成、银两给一半，算悬赏进度；不掉装备残页、不加羁绊和修为，免得拿来反复刷。有头目、精英的照常打。

## 统领比敌人高这么多级才算
const LEVEL_GAP := 15
## 经验、银两只给真打赢的几成：省了打的工夫，就少拿些。
## 经验压得很低：出了场景再进来小怪就刷新，给五成时（统领 40 级）一个场景扫一圈能升约 1.7 级，拿来刷级比真打快好几倍；
## 一成时扫一圈约 0.35 级，比真打慢，不值得刷
const EXP_RATE := 0.1
const SILVER_RATE := 0.5
## 后台自动战斗最多算多少次出手，超过算没打赢（照常进战斗）
const SIM_TURNS := 500


static func can(stage: StageData, lead_level: int) -> bool:
	return lead_level - stage.enemy_level >= LEVEL_GAP \
		and stage.enemies.all(func(e: UnitData) -> bool: return not e.is_boss and e.elite_trait == &"")


## 这一带的小怪都能秒胜了（按地区等级上限算）：新贴的小悬赏不再给聚义令。
static func outgrown(region_max: int, lead_level: int) -> bool:
	return lead_level - region_max >= LEVEL_GAP


## 打赢该得的经验银两（见 Encounters.rewards；秒胜的仗没有精英）分别乘 EXP_RATE、SILVER_RATE，至少 1。
static func rewards(stage: StageData) -> Dictionary:
	var n := stage.enemies.size()
	var full_exp := n * stage.enemy_level * Encounters.EXP_PER_LEVEL
	var full_silver := n * roundi(stage.enemy_level * Encounters.SILVER_PER_LEVEL)
	return {"exp": maxi(1, roundi(full_exp * EXP_RATE)), "silver": maxi(1, roundi(full_silver * SILVER_RATE))}


## 在后台把 model 用自动战斗打完：打赢返回真。model 要先按真打时一样搭好（队伍、等级、站位、阵法、开场血量）。
static func simulate(model: BattleModel) -> bool:
	var turns := 0
	while model.result == BattleModel.Result.ONGOING and turns < SIM_TURNS:
		model.start_next_turn()
		if model.current != null:
			model.act_ai()
		turns += 1
	return model.result == BattleModel.Result.WIN
