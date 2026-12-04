class_name TacticsModel
extends BattleModel
## 战棋（试玩）：两边站在同一张 10 列 × 6 行的大棋盘上。轮到谁，谁先走几格、再出手（普攻、绝招、防御、组合技）。
## 普攻和要瞄人的绝招只打得到射程里的人（按格子横竖走几步算），近战要先走到跟前；射手被贴身伤害减半。
## 回合、怒气、技能、头目蓄力红格这些都照搬 BattleModel，只换掉「谁打得到谁」「站在哪」这一层。纯规则，不碰画面。
##
## 坐标：BattleUnit.on_board 为 true，row 是第几列（0～9，从左到右，我方在左）、lane 是第几行（0～5，从上到下）。
## 试玩阶段不摆阵法（阵法的阵位是按旧的 2×3 格子设计的，要重做）。

const COLS := 10
const ROWS := 6
## 每回合最多走几格，按职业（UnitData.Role 的顺序：战士、刺客、射手、道士、治疗）
const MOVE: Array[int] = [2, 3, 1, 1, 1]
## 普攻、单体绝招打得到几格以内（横竖步数），按职业
const RANGE: Array[int] = [1, 1, 4, 3, 1]
## 射手被贴身（相邻一格）时伤害 ×这么多
const ARCHER_CLOSE_MULT := 0.5
## 开局站位：旧的 2×3 格子搬上大棋盘。我方前排在第 3 列、后排第 2 列；敌方前排第 6 列、后排第 7 列（两边前排隔两列）；
## 三路放在第 1～3 行。两边身后、棋盘上下都留出空地好绕
const PLAYER_FRONT_COL := 3
const ENEMY_FRONT_COL := 6
const LANE_OFFSET := 1
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## 自动走位打分：够得着人、别站进红格、远程别被贴身
const AI_REACH := 100.0
const AI_DANGER := 1000.0
const AI_INTENT := 30.0
const AI_SOFT_TARGET := 15.0

## 这一回合出手的人、他这回合开始时站的格子（出手前走位可以反悔，步数都从这里算）
var turn_origin := Grid.NONE
var _turn_unit: BattleUnit
## 这一回合已经走过（自动战斗就不再替他走）
var _moved := false
## 正在放组合技：搭档飞身来援，不论远近都打得到
var _in_combo := false


## 参数和 BattleModel 一样；formation 先不用（见类说明）。
func _init(p_stage: StageData, team: Array[UnitData], hero_level: int, p_combos: Array[ComboData], seed_value: int = -1, _formation: StringName = &"", placement: Array = [], levels: Array = []) -> void:
	super(p_stage, team, hero_level, p_combos, seed_value, &"", placement, levels)
	for u in units:
		_to_board(u)
	for e in alive(BattleUnit.Side.ENEMY):
		_plan_intent(e)


## 旧格子（排, 路）→ 大棋盘（列, 行）。
func _to_board(u: BattleUnit) -> void:
	var front := PLAYER_FRONT_COL if u.side == BattleUnit.Side.PLAYER else ENEMY_FRONT_COL
	var back := -1 if u.side == BattleUnit.Side.PLAYER else 1
	u.row = front + back * (0 if u.data.big else u.row)
	u.lane += LANE_OFFSET
	u.on_board = true


# --- 棋盘查询 ---

static func in_board(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < ROWS


static func all_board_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in ROWS:
		for x in COLS:
			out.append(Vector2i(x, y))
	return out


## 两组格子之间最近隔几步（横竖）。
static func gap(a: Array[Vector2i], b: Array[Vector2i]) -> int:
	var best := 99
	for p in a:
		for q in b:
			best = mini(best, absi(p.x - q.x) + absi(p.y - q.y))
	return best


func distance(a: BattleUnit, b: BattleUnit) -> int:
	return gap(a.cells(), b.cells())


static func move_range(u: BattleUnit) -> int:
	return MOVE[u.data.role]


static func attack_range(u: BattleUnit) -> int:
	return RANGE[u.data.role]


## 站在 c 格的活人（哪一方都算），没有返回 null。
func unit_at(c: Vector2i) -> BattleUnit:
	for u in units:
		if u.is_alive() and u.occupies(c):
			return u
	return null


## u 要是站在 anchor，占哪几格。
static func cells_at(u: BattleUnit, anchor: Vector2i) -> Array[Vector2i]:
	if u.data.big:
		return [anchor, anchor + Vector2i(-1 if u.side == BattleUnit.Side.PLAYER else 1, 0)]
	return [anchor]


## u 能不能站在 anchor：都在棋盘里，没有别人。
func fits(u: BattleUnit, anchor: Vector2i) -> bool:
	for c in cells_at(u, anchor):
		if not in_board(c):
			return false
		var o := unit_at(c)
		if o != null and o != u:
			return false
	return true


## 路过 anchor：都在棋盘里，没有敌人挡着（自己人可以穿过去）。
func _passable(u: BattleUnit, anchor: Vector2i) -> bool:
	for c in cells_at(u, anchor):
		if not in_board(c):
			return false
		var o := unit_at(c)
		if o != null and o.side != u.side:
			return false
	return true


## u 这一回合走得到的格子（不含起点）。轮到的人从这回合开始时站的地方算。
func move_cells(u: BattleUnit) -> Array[Vector2i]:
	var start := turn_origin if u == _turn_unit else u.cell()
	var out: Array[Vector2i] = []
	var seen := {start: true}
	var frontier: Array[Vector2i] = [start]
	for i in move_range(u):
		var next: Array[Vector2i] = []
		for c in frontier:
			for d in DIRS:
				var n := c + d
				if seen.has(n):
					continue
				seen[n] = true
				if not _passable(u, n):
					continue
				next.append(n)
				if fits(u, n):
					out.append(n)
		frontier = next
	return out


## 站在 anchor 时打得到的敌人。
func foes_in_range_from(u: BattleUnit, anchor: Vector2i) -> Array[BattleUnit]:
	var cells := cells_at(u, anchor)
	var out: Array[BattleUnit] = []
	for f in foes_of(u):
		if gap(cells, f.cells()) <= attack_range(u):
			out.append(f)
	return out


## 打得到的敌人。正在出手的人只看站的地方；别人（算敌人意图、谁有危险时）把这回合能走到的格子也算上。
func reachable_foes(actor: BattleUnit) -> Array[BattleUnit]:
	if _in_combo:
		return foes_of(actor)
	if actor == _turn_unit:
		return foes_in_range_from(actor, actor.cell())
	var out: Array[BattleUnit] = []
	var spots: Array[Vector2i] = [actor.cell()]
	spots.append_array(move_cells(actor))
	for c in spots:
		for f in foes_in_range_from(actor, c):
			if not f in out:
				out.append(f)
	return out


## 范围：一排（ROW）是目标那一列上的敌人；穿透（LANE）是目标和它身后（离出手的人更远的一边）那一格的人。连锁、全体照旧。
func area_targets(actor: BattleUnit, primary: BattleUnit, area: SkillData.Area) -> Array:
	if primary == null:
		return []
	match area:
		SkillData.Area.ROW:
			var out := []
			for f in foes_of(actor):
				if f.cells().any(func(c: Vector2i) -> bool: return c.x == primary.row):
					out.append([f, ROW_MULT])
			return out
		SkillData.Area.LANE:
			var out := [[primary, 1.0]]
			var dir := signi(primary.row - actor.row)
			if dir == 0:
				dir = 1 if actor.side == BattleUnit.Side.PLAYER else -1
			var tail: Vector2i = primary.cells()[0]
			for c in primary.cells():
				if (c.x - tail.x) * dir > 0:
					tail = c
			var behind := unit_at(tail + Vector2i(dir, 0))
			if behind != null and behind.side == primary.side and behind != primary:
				out.append([behind, LANE_BACK_MULT])
			return out
	return super.area_targets(actor, primary, area)


## 头目蓄的大招砸哪：穿透砸目标那一整行，一排砸那一整列，全体砸满棋盘，单体砸目标脚下。
func charge_cells_for(skill: SkillData, target: BattleUnit) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if target == null:
		return out
	match skill.effective_area():
		SkillData.Area.LANE:
			for x in COLS:
				out.append(Vector2i(x, target.lane))
		SkillData.Area.ROW:
			for y in ROWS:
				out.append(Vector2i(target.row, y))
		SkillData.Area.ALL:
			out = all_board_cells()
		_:
			out = target.cells()
	return out


## 空格子：离这一方开局前排近的在前（召唤物放这里）。
func free_cells(side: BattleUnit.Side) -> Array[Vector2i]:
	var col := PLAYER_FRONT_COL if side == BattleUnit.Side.PLAYER else ENEMY_FRONT_COL
	var out: Array[Vector2i] = []
	for c in all_board_cells():
		if unit_at(c) == null:
			out.append(c)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return absi(a.x - col) * 10 + absi(a.y - 2) < absi(b.x - col) * 10 + absi(b.y - 2))
	return out


## 旧的「补位」在战棋里不用（走位是每回合白给的）。
func can_move_to(_actor: BattleUnit, _cell: Vector2i) -> bool:
	return false


func safe_cell(_u: BattleUnit) -> Vector2i:
	return Grid.NONE


# --- 推进 ---

func start_next_turn() -> Array[Dictionary]:
	var events := super.start_next_turn()
	_turn_unit = current
	_moved = false
	turn_origin = current.cell() if current != null else Grid.NONE
	return events


func _finish_turn(actor: BattleUnit) -> void:
	# 先放下「正在出手」，敌人定下一步意图时才会把走位算进去
	_turn_unit = null
	super._finish_turn(actor)


## 轮到的人能不能走到 cell（走回起点也行）。
func can_walk(cell: Vector2i) -> bool:
	return current != null and current == _turn_unit and (cell == turn_origin or cell in move_cells(current))


## 轮到的人走到 cell，不占出手。出手前可以再点别的格子改主意。
func walk(cell: Vector2i) -> Array[Dictionary]:
	_events = []
	if not can_walk(cell) or cell == current.cell():
		return _events
	current.row = cell.x
	current.lane = cell.y
	_moved = true
	_emit("walk", current, "", "")
	return _events


## 自动战斗、敌人：先挑一个格子走过去，再照 BattleModel 的办法出手。走完还够不着人、手上也没有不用瞄人的绝招，就原地防御。
func act_ai() -> Array[Dictionary]:
	var actor := current
	if actor == null:
		return []
	var pre: Array[Dictionary] = []
	if not _moved:
		var dest := best_cell(actor)
		if dest != actor.cell():
			pre = walk(dest)
		_moved = true
	var events: Array[Dictionary]
	if reachable_foes(actor).is_empty() and not _free_skill(actor):
		events = act(Action.GUARD)
	elif reachable_foes(actor).is_empty() and actor.side == BattleUnit.Side.PLAYER and not can_command():
		events = act(Action.SKILL if _skill_worth_using(actor, foes_of(actor)) else Action.GUARD)
	else:
		events = super.act_ai()
	pre.append_array(events)
	return pre


## 手上有不用瞄人也能放的绝招（治疗、全队增益、全体攻击，头目开始蓄力或放蓄满的大招）。
func _free_skill(actor: BattleUnit) -> bool:
	var s := actor.data.skill
	if s == null or not actor.skill_ready():
		return false
	if actor.side == BattleUnit.Side.ENEMY:
		return actor.intent_skill and (actor.data.is_boss or not s.needs_enemy_target())
	return not s.needs_enemy_target()


## 自动走位：在走得到的格子（含原地）里挑分最高的。
func best_cell(u: BattleUnit) -> Vector2i:
	var best := u.cell()
	var best_v := _cell_value(u, best)
	for c in move_cells(u):
		var v := _cell_value(u, c)
		if v > best_v:
			best_v = v
			best = c
	return best


## 一个格子好不好：够得着人加分（够得着预告的目标、脆皮再多加），站进头目红格大扣分；
## 射手、道士离最近的敌人远一点好；治疗离敌人 3 格以上、靠近队友；够不着人时越近越好；少走一点好。
func _cell_value(u: BattleUnit, anchor: Vector2i) -> float:
	var cells := cells_at(u, anchor)
	var v := 0.0
	for e in foes_of(u):
		if e.charging and releases_skill_next(e) and cells.any(func(c: Vector2i) -> bool: return c in e.charge_cells):
			v -= AI_DANGER
	var foes := foes_of(u)
	if foes.is_empty():
		return v
	var near := 99
	for f in foes:
		near = mini(near, gap(cells, f.cells()))
	v -= 0.5 * gap(cells, [u.cell()])
	if u.data.role == UnitData.Role.HEALER:
		v -= maxi(0, 3 - near) * 10.0
		for a in allies_of(u):
			if a != u:
				v -= 0.5 * gap(cells, a.cells())
		return v
	var targets := foes_in_range_from(u, anchor)
	if targets.is_empty():
		return v - near * 3.0
	v += AI_REACH
	var weakest := 1.0
	for t in targets:
		weakest = minf(weakest, t.hp_ratio())
		if u.side == BattleUnit.Side.ENEMY and t == u.intent_target:
			v += AI_INTENT
		if u.data.role == UnitData.Role.ASSASSIN and t.data.role in [UnitData.Role.ARCHER, UnitData.Role.TAOIST, UnitData.Role.HEALER]:
			v += AI_SOFT_TARGET
	v += (1.0 - weakest) * 20.0
	if not u.is_melee():
		v += mini(near, attack_range(u)) * 5.0
	return v


# --- 结算 ---

## 组合技：搭档不论站多远都赶来一起打。
func _do_combo(actor: BattleUnit, combo: ComboData, wanted: BattleUnit) -> void:
	_in_combo = true
	super._do_combo(actor, combo, wanted)
	_in_combo = false


## 射手被贴身，伤害减半。
func _deal(attacker: BattleUnit, target: BattleUnit, multiplier: float, force_crit := false, basic := false, pierce := false) -> int:
	if attacker != null and target != null and attacker.data.role == UnitData.Role.ARCHER and distance(attacker, target) <= 1:
		multiplier *= ARCHER_CLOSE_MULT
	return super._deal(attacker, target, multiplier, force_crit, basic, pierce)


## 召唤物也站上大棋盘。
func _summon(actor: BattleUnit, s: SkillData) -> void:
	var before := units.size()
	super._summon(actor, s)
	for i in range(before, units.size()):
		units[i].on_board = true
