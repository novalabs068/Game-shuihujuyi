class_name ComboData
extends Resource
## 两个好汉的组合技。hero_b 是负责出手打伤害的一方。
## 两人同场：开战起两人攻击 +PASSIVE_ATK（整场，结义同心除外）；其中一人怒气满就能发动，发动后两人怒气都清空。

## 同场被动：两人攻击加成
const PASSIVE_ATK := 0.10

enum Effect {
	SHIELD_STRIKE,   ## 全队获得 amount 比例生命的护盾，hero_b 对单体造成 power 倍伤害
	STUN_ALL_COMBO,  ## 全体敌人眩晕 1 回合，hero_b 对单体连击 hits 次，每次 power 倍
	STEAL_ALL_RAGE,  ## 偷取敌方全部增益，全队怒气 +rage_gain
	ALL_FOES_COMBO,  ## hero_b 对敌方全体连打 hits 轮，每轮各 power 倍伤害
	HEAL_RAGE,       ## 全队回复 amount 比例生命、解除眩晕，怒气 +rage_gain
	SWORN,           ## 结义：主角（hero_a）先打单体 power 倍，hero_b 紧接着放一次强化过的绝招（不占冷却）
}

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var hero_a: StringName
@export var hero_b: StringName
@export var effect: Effect
@export var power := 1.0
@export var hits := 1
@export var amount := 0.0
@export var rage_gain := 0


## hero_id 在这个组合里时返回搭档的 id，否则返回空。
func partner_of(hero_id: StringName) -> StringName:
	if hero_id == hero_a:
		return hero_b
	if hero_id == hero_b:
		return hero_a
	return &""


## 是不是两位好汉的组合（结义同心是统领和好汉，不带同场被动）。
func has_passive() -> bool:
	return effect != Effect.SWORN


## 给玩家看的规则：同场加成和发动条件。
func rule_text() -> String:
	if not has_passive():
		return ""
	return "同场两人攻击 +%d%%；其中一人怒气满即可发动" % roundi(PASSIVE_ATK * 100)


func needs_enemy_target() -> bool:
	return effect in [Effect.SHIELD_STRIKE, Effect.STUN_ALL_COMBO, Effect.SWORN]
