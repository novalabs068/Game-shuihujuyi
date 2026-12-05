class_name TacticsModel
extends BattleModel
## 战棋（试玩）：两边站在同一张 10 列 × 6 行的大棋盘上。轮到谁，谁先走几格、再出手（普攻、绝招、防御、组合技）。
## 普攻和要瞄人的绝招只打得到射程里的人（按格子横竖走几步算；打一格的近战斜对角也打得到），近战要先走到跟前；射手被贴身伤害减半。
## 出手前还能和身边的队友换一次位置；治疗防御时顺手给最危险的队友套护盾，隔两格出手伤害减半。
## 站位：两边夹住敌人打得更狠（夹击），刺客从背后出手更狠（背刺），战士替身边的队友挡一部分伤害（护卫），
## 组合技要两位搭档站得近才放得出。敌我同规则。
## 地形（BattleTerrain，按地点随机摆）：挡路的不能走也不能站，远程打躲在它后面的人伤害减半；水洼走进去就停；射手站上土坡射程 +1。
## 敌方小兵按出身带特性（TRAITS）：官兵结阵、弓手齐射、泼皮一拥而上、狼群专咬落单的、帮闲使绊子、衙役锁人。
## 回合、怒气、技能、头目蓄力红格这些都照搬 BattleModel，只换掉「谁打得到谁」「站在哪」这一层。纯规则，不碰画面。
##
## 坐标：BattleUnit.on_board 为 true，row 是第几列（0～9，从左到右，我方在左）、lane 是第几行（0～5，从上到下）。
## 试玩阶段不摆阵法（阵法的阵位是按旧的 2×3 格子设计的，要重做）。

const COLS := 10
const ROWS := 6
## 每回合最多走几格，按职业（UnitData.Role 的顺序：战士、刺客、射手、道士、治疗）
const MOVE: Array[int] = [2, 3, 2, 2, 1]
## 普攻、单体绝招打得到几格以内（横竖步数），按职业
const RANGE: Array[int] = [1, 1, 4, 3, 2]
## 射手被贴身（相邻一格）时伤害 ×这么多
const ARCHER_CLOSE_MULT := 0.5
## 治疗隔着格子（2 格）打人，伤害 ×这么多（贴身照常）
const HEALER_FAR_MULT := 0.5
## 治疗防御时给一位队友套的护盾 = 那人气血上限 ×这么多（不叠加，取大的）
const HEALER_SHIELD := 0.1
## 夹击：挨打的人两对面（左右、上下或两条斜线）都站着打人那一方的人，伤害 ×(1+这么多)
const FLANK_BONUS := 0.2
## 背刺：刺客站在挨打的人背后（他自己阵营那一侧）出手，伤害 ×(1+这么多)，能和夹击叠加
const BACKSTAB_BONUS := 0.3
## 护卫：战士身边一圈（含斜对角）的队友挨打，战士替他挡下这一份（战士自己按防御再减）
const GUARD_SHARE := 0.3
## 组合技：两位搭档最多隔几格（斜着也算一格）才放得出
const COMBO_RANGE := 2
## 敌方小兵的特性，按敌人 id。弓手（职业是射手的敌人）不用列，自动带「齐射」
##   formation 结阵：和同样结阵的同伴上下并肩站时，受到伤害 ×(1-FORMATION_GUARD)，也不吃背刺
##   mob 一拥而上：都盯着同伴盯的那个人打，走位时更想凑夹击
##   pack 狼群：先咬身边没有队友的落单好汉，也爱凑夹击
##   trip 使绊子：普攻打中的人下回合少走 1 格
##   lock 锁人：普攻打中的人下回合走不了、换不了位
const TRAITS := {
	&"du_jian_qin_bing": [&"formation"], &"qin_bing": [&"formation"], &"gao_fu_jia_ding": [&"formation"],
	&"zhang_tuan_lian": [&"formation"], &"dong_chao": [&"formation"], &"xue_ba": [&"formation"],
	&"xun_jie_ya_yi": [&"formation", &"lock"],
	&"po_pi": [&"mob"], &"po_pi_tou": [&"mob"], &"du_fang_da_shou": [&"mob"], &"xi_men_jia_ding": [&"mob"],
	&"rou_pu_huo_ji": [&"mob"], &"jiang_men_tu_di": [&"mob"],
	&"er_long_lou_luo": [&"mob"], &"shan_zei_tou_mu": [&"mob"], &"lin_zhong_qiang_ren": [&"mob"],
	&"liang_shan_tou_mu": [&"mob"], &"ma_zei": [&"mob"],
	&"ye_lang": [&"pack"],
	&"bang_xian": [&"trip"], &"cha_bo": [&"trip"], &"fu_an_follower": [&"trip"],
}
const FORMATION_GUARD := 0.15
## 掩护：远程（隔 2 格以上）打躲在挡路地形后面的人，伤害 ×这么多
const COVER_MULT := 0.5
## 射手站在土坡上，射程多这么多
const MOUND_RANGE := 1
## 走水路不受水洼拖累的（阮氏三雄、水寇）
const WATER_FOLK: Array[StringName] = [&"ruan_xiaoer", &"ruan_xiaowu", &"ruan_xiaoqi", &"shui_kou", &"shui_kou_jian_shou", &"lang_li_jiao"]
## 齐射：另一个弓手同伴也盯着同一个人时，伤害 ×(1+这么多)
const VOLLEY_BONUS := 0.2
## 一拥而上、狼群走位时，凑成夹击的分 ×这么多
const AI_MOB_FLANK_MULT := 2.5
## 敌人扩编（我方满四人时）：BattleModel 照旧补 REINFORCE 个之后，战棋再补「杂兵」：我方每多一人补一个，
## 没有头目的仗再多补 TAC_EXTRA_MOOKS 个。杂兵照着场上最弱的小兵来、生命攻击 ×TAC_EXTRA_POWER
## （列传里董超薛霸、丘小乙这种有名有姓的不整队复制）。大棋盘站得下，最多 TAC_MAX_ENEMIES 个
const TAC_EXTRA_MOOKS := 1
const TAC_EXTRA_POWER := 0.7
const TAC_MAX_ENEMIES := 8
## 头目单挑（没有小兵可补）：我方每多一人，头目生命再 ×(1+这么多)
const TAC_SOLO_PER_HERO := 0.25
## 旧 2×3 格子摆不下的敌人，按顺序站到这些格子（旧坐标：排, 路；路 -1、3 是棋盘最上、第五行，排 2 是后排再往后一列）
const SPARE_CELLS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 3), Vector2i(1, -1), Vector2i(1, 3), Vector2i(2, 1), Vector2i(2, 0), Vector2i(2, 2), Vector2i(2, -1), Vector2i(2, 3)]
## 夹击要看的四组对面方向
const AXES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]
## 开局站位：旧的 2×3 格子搬上大棋盘。我方前排在第 3 列、后排第 2 列；敌方前排第 6 列、后排第 7 列（两边前排隔两列）；
## 三路放在第 1～3 行。两边身后、棋盘上下都留出空地好绕
const PLAYER_FRONT_COL := 3
const ENEMY_FRONT_COL := 6
const LANE_OFFSET := 1
## 开局布阵：我方能摆在左边这么多列（全部 6 行），编队页摆好的站位开战时照搬（place_players）
const DEPLOY_COLS := 4
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## 自动走位打分：够得着人、别站进红格、远程别被贴身
const AI_REACH := 100.0
const AI_DANGER := 1000.0
const AI_INTENT := 30.0
const AI_SOFT_TARGET := 15.0
## 换位要比走位好这么多分才换（别为一点点好处来回换）
const AI_SWAP_MARGIN := 10.0
## 走位打分：躲在掩护后面（脆皮）、站进水洼
const AI_COVER := 8.0
const AI_WATER := 3.0
## 走位打分：站上去能夹击、背刺，脆皮站在战士身边，搭档站得够近
const AI_FLANK := 12.0
const AI_BACKSTAB := 15.0
const AI_GUARDED := 8.0
const AI_COMBO_NEAR := 10.0

## 这一回合出手的人、他这回合开始时站的格子（出手前走位可以反悔，步数都从这里算）
var turn_origin := Grid.NONE
var _turn_unit: BattleUnit
## 这一回合已经走过（自动战斗就不再替他走）
var _moved := false
## 这一回合已经和队友换过位（换了就不能再走、再换）
var _swapped := false
## 正在放组合技：搭档飞身来援，不论远近都打得到
var _in_combo := false
## 正在结算护卫替挡的那一下（不再算夹击、背刺、护卫）
var _guard_hit := false
## 被绊住（下回合少走 1 格）、被锁住（下回合走不了、换不了位）的人，轮完那一回合就解开
var _tripped := {}
## 棋盘上的地形：格子 → 种类（见 BattleTerrain）。默认没有，开战时 setup_terrain 摆
var terrain := {}
## 这回合自动走位用的「到敌人跟前还要几步」（best_cell 里算一次）
var _approach := {}
var _locked := {}


## 参数和 BattleModel 一样；formation 先不用（见类说明）。
func _init(p_stage: StageData, team: Array[UnitData], hero_level: int, p_combos: Array[ComboData], seed_value: int = -1, _formation: StringName = &"", placement: Array = [], levels: Array = []) -> void:
	super(p_stage, team, hero_level, p_combos, seed_value, &"", placement, levels)
	for u in units:
		_to_board(u)
	for side in [BattleUnit.Side.PLAYER, BattleUnit.Side.ENEMY]:
		_center_side(side)
	for e in alive(BattleUnit.Side.ENEMY):
		_plan_intent(e)


## 战棋人多：BattleModel 扩编完再补杂兵（见 TAC_EXTRA_*）。
func _reinforce(foes: Array[BattleUnit]) -> void:
	super(foes)
	var mooks := foes.filter(func(u: BattleUnit) -> bool: return not u.data.is_boss and not u.reinforcement)
	if mooks.is_empty():
		return
	var weakest: BattleUnit = mooks[0]
	for u: BattleUnit in mooks:
		if u.max_hp * u.atk() < weakest.max_hp * weakest.atk():
			weakest = u
	var n := maxi(team_size - SQUAD_SIZE, 0)
	if not foes.any(func(u: BattleUnit) -> bool: return u.data.is_boss):
		n += TAC_EXTRA_MOOKS
	var target := mini(TAC_MAX_ENEMIES, foes.size() + n)
	while foes.size() < target:
		var e := BattleUnit.new(weakest.data, BattleUnit.Side.ENEMY, foes.size(), weakest.level)
		e.strengthen(stage.enemy_power * TAC_EXTRA_POWER)
		e.scale_squad(SQUAD_HP_SCALE, SQUAD_ATK_SCALE)
		e.reinforcement = true
		foes.append(e)


func _solo_scale() -> float:
	return 1.0 + TAC_SOLO_PER_HERO * maxi(team_size - SQUAD_SIZE, 0)


## 先按旧 2×3 格子摆，摆不下的（扩编多出来的敌人）站到 SPARE_CELLS 里空着的格子。
func _place(list: Array[BattleUnit], wanted: Array, fallback: Array[Vector2i] = []) -> void:
	super(list, wanted, fallback)
	var taken := {}
	for u in list:
		if u.row >= 0:
			for c in u.cells():
				taken[c] = u
	for u in list:
		if u.row >= 0 or u.data.big:
			continue
		for c in SPARE_CELLS:
			if not taken.has(c):
				Grid._put(u, c, taken)
				break


## 旧格子（排, 路）→ 大棋盘（列, 行）。
func _to_board(u: BattleUnit) -> void:
	var front := PLAYER_FRONT_COL if u.side == BattleUnit.Side.PLAYER else ENEMY_FRONT_COL
	var back := -1 if u.side == BattleUnit.Side.PLAYER else 1
	u.row = front + back * (0 if u.data.big else u.row)
	u.lane += LANE_OFFSET
	u.on_board = true


## u 开局能不能站在 anchor：占的格子都在我方布阵区（左 DEPLOY_COLS 列）里。
static func in_deploy(u: BattleUnit, anchor: Vector2i) -> bool:
	for c in cells_at(u, anchor):
		if c.x < 0 or c.x >= DEPLOY_COLS or c.y < 0 or c.y >= ROWS:
			return false
	return true


## 按编队页摆好的站位放我方（cells 和出战名单一一对应，第 i 个是 slot 为 i 的人；Grid.NONE 或摆不下的照默认站位）。
## 默认站位被别人占了的，挪到布阵区里离它最近的空格。要在 setup_terrain 之前调。
func place_players(cells: Array) -> void:
	var team := units.filter(func(u: BattleUnit) -> bool: return u.side == BattleUnit.Side.PLAYER)
	var taken := {}
	var rest: Array[BattleUnit] = []
	for u: BattleUnit in team:
		var c: Vector2i = cells[u.slot] if u.slot < cells.size() and cells[u.slot] is Vector2i else Grid.NONE
		if c != Grid.NONE and in_deploy(u, c) and cells_at(u, c).all(func(k: Vector2i) -> bool: return not taken.has(k)):
			_stand(u, c, taken)
		else:
			rest.append(u)
	for u in rest:
		var home := u.cell()
		var best := Grid.NONE
		var best_d := INF
		for x in DEPLOY_COLS:
			for y in ROWS:
				var c := Vector2i(x, y)
				if not in_deploy(u, c) or cells_at(u, c).any(func(k: Vector2i) -> bool: return taken.has(k)):
					continue
				var d := Vector2(c - home).length() + (0.0 if c == home else 0.01 * x)
				if d < best_d:
					best_d = d
					best = c
		if best != Grid.NONE:
			_stand(u, best, taken)
	for e in alive(BattleUnit.Side.ENEMY):
		_plan_intent(e)


func _stand(u: BattleUnit, anchor: Vector2i, taken: Dictionary) -> void:
	u.row = anchor.x
	u.lane = anchor.y
	for c in u.cells():
		taken[c] = u


## 开局一方整体上下挪到棋盘正中：旧 2×3 格子只占第 1～3 行，人少时全挤在上半边。
## 整队一起挪（站位的形状不变），让占的最上、最下两行的正中尽量落在第 2.5 行；
## 挪多挪少一样近时，看所有人的平均行，哪样更居中挑哪样，再一样就不挪。
func _center_side(side: BattleUnit.Side) -> void:
	var team := units.filter(func(u: BattleUnit) -> bool: return u.side == side)
	if team.is_empty():
		return
	var top := ROWS
	var bottom := -1
	var total := 0.0
	for u: BattleUnit in team:
		top = mini(top, u.lane)
		bottom = maxi(bottom, u.lane)
		total += u.lane
	var mid := (ROWS - 1) / 2.0
	var mean := total / team.size()
	var best := 0
	var best_key := Vector3(INF, INF, INF)
	for shift in range(-top, ROWS - bottom):
		# 比三样：占的行正中离第 2.5 行多远、平均行离多远、挪了几行（越少越好）
		var key := Vector3(absf((top + bottom) / 2.0 + shift - mid), absf(mean + shift - mid), absi(shift))
		if key < best_key:
			best = shift
			best_key = key
	for u: BattleUnit in team:
		u.lane += best


## 按地点随机摆地形（不压开局站人的格子），摆完重定敌人意图。
func setup_terrain(place: String) -> void:
	var occupied: Array[Vector2i] = []
	for u in units:
		occupied.append_array(u.cells())
	terrain = BattleTerrain.generate(place, rng, occupied, COLS, ROWS)
	for e in alive(BattleUnit.Side.ENEMY):
		_plan_intent(e)


# --- 棋盘查询 ---

func terrain_at(c: Vector2i) -> StringName:
	return terrain.get(c, &"")


func blocked(c: Vector2i) -> bool:
	return BattleTerrain.blocks(terrain_at(c))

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


## 两组格子最近隔几格，斜着走一步也算一格（贴身包括斜对角）。
static func king_gap(a: Array[Vector2i], b: Array[Vector2i]) -> int:
	var best := 99
	for p in a:
		for q in b:
			best = mini(best, maxi(absi(p.x - q.x), absi(p.y - q.y)))
	return best


func distance(a: BattleUnit, b: BattleUnit) -> int:
	return gap(a.cells(), b.cells())


## u 的格子 from 打不打得到格子 to：射程 1 的近战斜对角也算，其余按横竖步数。
static func in_reach(u: BattleUnit, from: Array[Vector2i], to: Array[Vector2i], bonus := 0) -> bool:
	var r := attack_range(u) + bonus
	if r <= 1:
		return king_gap(from, to) <= 1
	return gap(from, to) <= r


static func move_range(u: BattleUnit) -> int:
	return MOVE[u.data.role]


## 这回合实际能走几格：被绊少 1，被锁走不了。
func moves_of(u: BattleUnit) -> int:
	if _locked.has(u):
		return 0
	return maxi(0, move_range(u) - (1 if _tripped.has(u) else 0))


## 敌人带的特性（见 TRAITS）；射手敌人自带齐射。
static func traits_of(u: BattleUnit) -> Array:
	if u.side != BattleUnit.Side.ENEMY:
		return []
	var out: Array = TRAITS.get(u.data.id, []).duplicate()
	if u.data.role == UnitData.Role.ARCHER:
		out.append(&"volley")
	return out


static func has_trait(u: BattleUnit, t: StringName) -> bool:
	return t in traits_of(u)


## 结阵：u 带结阵，上下紧挨着站着另一个带结阵的同伴。
func in_formation(u: BattleUnit) -> bool:
	if not has_trait(u, &"formation") or u.data.big:
		return false
	for d in [Vector2i(0, 1), Vector2i(0, -1)]:
		var o := unit_at(u.cell() + d)
		if o != null and o.side == u.side and has_trait(o, &"formation"):
			return true
	return false


static func attack_range(u: BattleUnit) -> int:
	return RANGE[u.data.role]


## 站在 anchor 时射程多几格：射手站土坡 +1。
func range_bonus(u: BattleUnit, anchor: Vector2i) -> int:
	if u.data.role == UnitData.Role.ARCHER and terrain_at(anchor) == BattleTerrain.MOUND:
		return MOUND_RANGE
	return 0


## 站在 cells 的人挨 from 打时有没有掩护：身边一圈有挡路的地形，比他离出手的人更近（挡在两人中间）；贴身打不算。
func covered(cells: Array[Vector2i], from: Array[Vector2i]) -> bool:
	var d := king_gap(cells, from)
	if d < 2:
		return false
	for c in cells:
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var k := c + Vector2i(dx, dy)
				if blocked(k) and king_gap([k], from) < d:
					return true
	return false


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
		if not in_board(c) or blocked(c):
			return false
		var o := unit_at(c)
		if o != null and o != u:
			return false
	return true


## 路过 anchor：都在棋盘里，没有敌人挡着（自己人可以穿过去）。
func _passable(u: BattleUnit, anchor: Vector2i) -> bool:
	for c in cells_at(u, anchor):
		if not in_board(c) or blocked(c):
			return false
		var o := unit_at(c)
		if o != null and o.side != u.side:
			return false
	return true


## u 这一回合走得到的格子（不含起点）。轮到的人从这回合开始时站的地方算。
func move_cells(u: BattleUnit) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if u == _turn_unit and _swapped:
		return out
	var start := turn_origin if u == _turn_unit else u.cell()
	var seen := {start: true}
	var frontier: Array[Vector2i] = [start]
	for i in moves_of(u):
		var next: Array[Vector2i] = []
		for c in frontier:
			for d in DIRS:
				var n := c + d
				if seen.has(n):
					continue
				seen[n] = true
				if not _passable(u, n):
					continue
				if fits(u, n):
					out.append(n)
				# 走进水洼就停（会水的不受影响）
				if terrain_at(n) != BattleTerrain.WATER or u.data.id in WATER_FOLK:
					next.append(n)
		frontier = next
	return out


## 站在 anchor 时打得到的敌人。
func foes_in_range_from(u: BattleUnit, anchor: Vector2i) -> Array[BattleUnit]:
	var cells := cells_at(u, anchor)
	var out: Array[BattleUnit] = []
	for f in foes_of(u):
		if in_reach(u, cells, f.cells(), range_bonus(u, anchor)):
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
		if unit_at(c) == null and not blocked(c):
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
	_swapped = false
	turn_origin = current.cell() if current != null else Grid.NONE
	return events


func _finish_turn(actor: BattleUnit) -> void:
	# 先放下「正在出手」，敌人定下一步意图时才会把走位算进去
	_turn_unit = null
	_tripped.erase(actor)
	_locked.erase(actor)
	super._finish_turn(actor)


## 轮到的人能不能走到 cell（走回起点也行）。
func can_walk(cell: Vector2i) -> bool:
	return current != null and current == _turn_unit and not _swapped and (cell == turn_origin or cell in move_cells(current))


## 轮到的人能不能和 cell 上的队友换位：队友横竖紧挨着他现在站的地方，两人都不是大体型，这回合还没换过。
func can_swap(cell: Vector2i) -> bool:
	if current == null or current != _turn_unit or _swapped or current.data.big or _locked.has(current):
		return false
	var mate := unit_at(cell)
	return mate != null and mate != current and mate.side == current.side and not mate.data.big and gap([current.cell()], [cell]) == 1


## 和 cell 上的队友互换位置，不占出手；换完这回合不能再走。
func swap(cell: Vector2i) -> Array[Dictionary]:
	_events = []
	if not can_swap(cell):
		return _events
	var mate := unit_at(cell)
	var here := current.cell()
	current.row = cell.x
	current.lane = cell.y
	mate.row = here.x
	mate.lane = here.y
	_moved = true
	_swapped = true
	turn_origin = cell
	_emit("walk", current, "换位", "%s 和 %s 换了位置" % [current.display_name(), mate.display_name()])
	_emit("walk", mate, "", "")
	return _events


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


## 敌人定下一步打谁：先照原来的办法，再按特性改——一拥而上的都去打同伴盯着的那个，狼群先挑落单的。
func _plan_intent(enemy: BattleUnit) -> void:
	super._plan_intent(enemy)
	if enemy.charging or (enemy.intent_skill and enemy.data.skill != null and enemy.data.skill.effect == SkillData.Effect.BACKSTAB):
		return
	var pack := has_trait(enemy, &"pack")
	if not pack and not has_trait(enemy, &"mob"):
		return
	var foes := reachable_foes(enemy)
	if foes.is_empty():
		return
	if pack:
		var lone := foes.filter(func(f: BattleUnit) -> bool:
			return not allies_of(f).any(func(a: BattleUnit) -> bool: return a != f and king_gap(a.cells(), f.cells()) <= 1))
		if not lone.is_empty():
			foes.assign(lone)
	var best: BattleUnit = null
	var best_v := -1.0
	for f in foes:
		var v := 0.0
		for o in allies_of(enemy):
			if o != enemy and o.intent_target == f:
				v += 10.0
			if o != enemy and king_gap(o.cells(), f.cells()) <= 1:
				v += 5.0
		v += 1.0 - f.hp_ratio()
		if v > best_v:
			best_v = v
			best = f
	enemy.intent_target = best


## 自动战斗、敌人：先挑一个格子走过去，再照 BattleModel 的办法出手。走完还够不着人、手上也没有不用瞄人的绝招，就原地防御。
func act_ai() -> Array[Dictionary]:
	var actor := current
	if actor == null:
		return []
	var pre: Array[Dictionary] = []
	if not _moved:
		var dest := best_cell(actor)
		var mate_cell := _best_swap(actor, _cell_value(actor, dest))
		if mate_cell != Grid.NONE:
			pre = swap(mate_cell)
		elif dest != actor.cell():
			pre = walk(dest)
		_moved = true
	var events: Array[Dictionary]
	if _healer_should_shield(actor):
		events = act(Action.GUARD)
	elif reachable_foes(actor).is_empty() and not _free_skill(actor):
		events = act(Action.GUARD)
	elif reachable_foes(actor).is_empty() and actor.side == BattleUnit.Side.PLAYER and not can_command():
		events = act(Action.SKILL if _skill_worth_using(actor, foes_of(actor)) else Action.GUARD)
	else:
		events = super.act_ai()
	pre.append_array(events)
	return pre


## 自动换位：和身边哪位队友换最划算（自己换过去的格子比走位最好的格子好，加上队友换过来后的得失）。
## 不划算返回 Grid.NONE。敌人不换（他们没有这个本事）。
func _best_swap(actor: BattleUnit, walk_value: float) -> Vector2i:
	if actor.side != BattleUnit.Side.PLAYER:
		return Grid.NONE
	var best := Grid.NONE
	var best_v := walk_value + AI_SWAP_MARGIN
	for d in DIRS:
		var c := actor.cell() + d
		if not can_swap(c):
			continue
		var mate := unit_at(c)
		var v := _cell_value(actor, c) + _cell_value(mate, actor.cell()) - _cell_value(mate, c)
		if v > best_v:
			best_v = v
			best = c
	return best


## 自动战斗的治疗：有队友被敌人盯上（预告要打他）、自己的绝招又用不上，就防御并给他套护盾。
func _healer_should_shield(actor: BattleUnit) -> bool:
	if actor.side != BattleUnit.Side.PLAYER or actor.data.role != UnitData.Role.HEALER:
		return false
	if actor.skill_ready() and _skill_worth_using(actor, foes_of(actor)):
		return false
	return _shield_target(actor) != null and not in_danger(actor)


## 治疗防御时护谁：被敌人预告要打的次数最多的队友（同样多挑血少的）；没人被盯上返回 null。
func _shield_target(healer: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_n := 0
	for a in allies_of(healer):
		var n := 0
		for e in foes_of(a):
			if e.intent_target == a:
				n += 1
		if n > best_n or (n == best_n and n > 0 and a.hp_ratio() < best.hp_ratio()):
			best_n = n
			best = a
	return best


## 治疗防御：自己照常防御，再给最危险的队友（没人被盯上就给血最少的）套一层护盾。
func act(action: Action, target: BattleUnit = null, cell := Grid.NONE) -> Array[Dictionary]:
	var actor := current
	var shield_for: BattleUnit = null
	if action == Action.GUARD and actor != null and actor.data.role == UnitData.Role.HEALER and actor.can_attack():
		shield_for = _shield_target(actor)
		if shield_for == null:
			var allies := allies_of(actor)
			if not allies.is_empty():
				shield_for = _weakest(allies)
	var events := super.act(action, target, cell)
	if shield_for != null and shield_for.is_alive():
		_events = []
		var amount := roundi(shield_for.max_hp * HEALER_SHIELD)
		if amount > shield_for.shield:
			stats.add(actor, "shielded", amount - shield_for.shield)
			shield_for.shield = amount
			_emit("info", shield_for, "护盾 +%d" % amount, "%s 护住 %s（护盾 %d）" % [actor.display_name(), shield_for.display_name(), amount])
		events.append_array(_events)
	return events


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
	_approach = _approach_field(u)
	var best := u.cell()
	var best_v := _cell_value(u, best)
	for c in move_cells(u):
		var v := _cell_value(u, c)
		if v > best_v:
			best_v = v
			best = c
	return best


## 绕着地形走到敌人跟前要几步：从每个敌人身边的格子往外一圈圈数（挡路的地形不能走，人不算挡）。
## 够不着人时按这个找方向，不会钻进树后面的死角。
func _approach_field(u: BattleUnit) -> Dictionary:
	var field := {}
	var queue: Array[Vector2i] = []
	for f in foes_of(u):
		for c in f.cells():
			for d in DIRS:
				var n := c + d
				if in_board(n) and not blocked(n) and not field.has(n) and not f.occupies(n):
					field[n] = 0
					queue.append(n)
	var i := 0
	while i < queue.size():
		var p := queue[i]
		i += 1
		for d in DIRS:
			var n := p + d
			if in_board(n) and not blocked(n) and not field.has(n):
				field[n] = field[p] + 1
				queue.append(n)
	return field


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
		# 不贴身（贴身就挨打），离敌人 2 格正好能隔格出手
		v -= maxi(0, 2 - near) * 15.0
		if near == 2:
			v += 8.0
		for a in allies_of(u):
			if a != u:
				v -= 0.5 * gap(cells, a.cells())
		return v + _support_value(u, cells)
	var targets := foes_in_range_from(u, anchor)
	if targets.is_empty():
		return v - float(_approach.get(anchor, near)) * 3.0
	v += AI_REACH
	var weakest := 1.0
	var best_pos := 0.0
	for t in targets:
		var pos := 0.0
		if flanked(t, u, anchor):
			pos += AI_FLANK * (AI_MOB_FLANK_MULT if has_trait(u, &"mob") or has_trait(u, &"pack") else 1.0)
		if u.data.role == UnitData.Role.ASSASSIN and behind(t, cells):
			pos += AI_BACKSTAB
		best_pos = maxf(best_pos, pos)
		weakest = minf(weakest, t.hp_ratio())
		if u.side == BattleUnit.Side.ENEMY and t == u.intent_target:
			v += AI_INTENT
		if u.data.role == UnitData.Role.ASSASSIN and t.data.role in [UnitData.Role.ARCHER, UnitData.Role.TAOIST, UnitData.Role.HEALER]:
			v += AI_SOFT_TARGET
	v += (1.0 - weakest) * 20.0 + best_pos
	if not u.is_melee():
		v += mini(near, attack_range(u)) * 5.0
	return v + _support_value(u, cells)


## 不打人的那部分分：脆皮站在战士身边（有人护卫），组合技搭档离得够近。
func _support_value(u: BattleUnit, cells: Array[Vector2i]) -> float:
	var v := 0.0
	if terrain_at(cells[0]) == BattleTerrain.WATER and not u.data.id in WATER_FOLK:
		v -= AI_WATER
	if u.data.role != UnitData.Role.WARRIOR:
		for f in foes_of(u):
			if not f.is_melee() and covered(cells, f.cells()):
				v += AI_COVER
				break
	if u.data.role != UnitData.Role.WARRIOR:
		for a in allies_of(u):
			if a != u and a.data.role == UnitData.Role.WARRIOR and king_gap(cells, a.cells()) <= 1:
				v += AI_GUARDED
				break
	for c in combos:
		var mate := _find_ally(u, c.partner_of(u.data.id))
		if mate != null and mate != u and king_gap(cells, mate.cells()) <= COMBO_RANGE:
			v += AI_COMBO_NEAR
			break
	return v


# --- 站位加成 ---

## target 有没有被夹住：它某一格的两对面都站着打它那一方的活人（attacker 当作站在 at）。
func flanked(target: BattleUnit, attacker: BattleUnit, at := Grid.NONE) -> bool:
	var mine := cells_at(attacker, at) if at != Grid.NONE else attacker.cells()
	var side_cells := {}
	for u in allies_of(attacker):
		if u == attacker:
			continue
		for c in u.cells():
			side_cells[c] = true
	for c in mine:
		side_cells[c] = true
	for c in target.cells():
		for d in AXES:
			var a := c + d
			var b := c - d
			if target.occupies(a) or target.occupies(b):
				continue
			if side_cells.has(a) and side_cells.has(b):
				return true
	return false


## cells 在不在 target 的背后：target 是敌人，背后是右边（更大的列）；是我方，背后是左边。
static func behind(target: BattleUnit, cells: Array[Vector2i]) -> bool:
	var back := 1 if target.side == BattleUnit.Side.ENEMY else -1
	var edge: int = target.cells()[0].x
	for c in target.cells():
		if (c.x - edge) * back > 0:
			edge = c.x
	return cells.any(func(c: Vector2i) -> bool: return (c.x - edge) * back > 0)


## 替 target 挡刀的战士：身边一圈（含斜对角）站着的己方战士，挑血最多的；target 自己是战士就没人护。
func guard_of(target: BattleUnit) -> BattleUnit:
	if target.data.role == UnitData.Role.WARRIOR:
		return null
	var best: BattleUnit = null
	for a in allies_of(target):
		if a == target or a.data.role != UnitData.Role.WARRIOR or a.stun_turns > 0:
			continue
		if king_gap(a.cells(), target.cells()) <= 1 and (best == null or a.hp_ratio() > best.hp_ratio()):
			best = a
	return best


## 组合技：搭档要站在 COMBO_RANGE 格以内（统领在场外的不限）。
func available_combo(actor: BattleUnit) -> ComboData:
	if actor == null or not actor.has_full_rage() or actor.silence_turns > 0:
		return null
	for c in combos:
		var pid := c.partner_of(actor.data.id)
		var partner := _find_ally(actor, pid)
		if partner == null and pid == COMMANDER_ID:
			return c
		if partner != null and partner != actor and partner.silence_turns == 0 and king_gap(actor.cells(), partner.cells()) <= COMBO_RANGE:
			return c
	return null


## actor 的组合技搭档（不管远近）；没有返回 null。棋盘上用来画「靠近才能放」的提示。
func combo_partner(actor: BattleUnit) -> BattleUnit:
	for c in combos:
		var partner := _find_ally(actor, c.partner_of(actor.data.id))
		if partner != null and partner != actor:
			return partner
	return null


# --- 结算 ---

## 组合技：搭档不论站多远都赶来一起打。
func _do_combo(actor: BattleUnit, combo: ComboData, wanted: BattleUnit) -> void:
	_in_combo = true
	super._do_combo(actor, combo, wanted)
	_in_combo = false


## 射手被贴身，伤害减半。
func _deal(attacker: BattleUnit, target: BattleUnit, multiplier: float, force_crit := false, basic := false, pierce := false) -> int:
	if attacker != null and target != null and attacker.data.role == UnitData.Role.ARCHER and king_gap(attacker.cells(), target.cells()) <= 1:
		multiplier *= ARCHER_CLOSE_MULT
	if attacker != null and target != null and attacker.data.role == UnitData.Role.HEALER and basic and distance(attacker, target) >= 2:
		multiplier *= HEALER_FAR_MULT
	if attacker == null or target == null or not target.is_alive() or _guard_hit:
		return super._deal(attacker, target, multiplier, force_crit, basic, pierce)
	if flanked(target, attacker):
		multiplier *= 1.0 + FLANK_BONUS
		_emit("info", target, "夹击", "%s 被两面夹住" % target.display_name())
	if covered(target.cells(), attacker.cells()):
		multiplier *= COVER_MULT
		_emit("info", target, "掩护", "%s 躲在掩体后面，挡掉一半" % target.display_name())
	var formed := in_formation(target)
	if formed:
		multiplier *= 1.0 - FORMATION_GUARD
		_emit("info", target, "结阵", "%s 和同伴并肩结阵" % target.display_name())
	if has_trait(attacker, &"volley") and allies_of(attacker).any(func(o: BattleUnit) -> bool: return o != attacker and has_trait(o, &"volley") and o.intent_target == target):
		multiplier *= 1.0 + VOLLEY_BONUS
		_emit("info", target, "齐射", "%s 和同伴一齐放箭" % attacker.display_name())
	if not formed and attacker.data.role == UnitData.Role.ASSASSIN and behind(target, attacker.cells()):
		multiplier *= 1.0 + BACKSTAB_BONUS
		_emit("info", target, "背刺", "%s 绕到 %s 背后下手" % [attacker.display_name(), target.display_name()])
	var guard := guard_of(target)
	if guard == null:
		var hit := super._deal(attacker, target, multiplier, force_crit, basic, pierce)
		_hobble(attacker, target, hit, basic)
		return hit
	var dealt := super._deal(attacker, target, multiplier * (1.0 - GUARD_SHARE), force_crit, basic, pierce)
	if dealt > 0 and guard.is_alive():
		_emit("info", guard, "护卫", "%s 替 %s 挡下一部分" % [guard.display_name(), target.display_name()])
		_guard_hit = true
		_hobble(attacker, target, dealt, basic)
		dealt += super._deal(attacker, guard, multiplier * GUARD_SHARE, false, basic, pierce)
		_guard_hit = false
	return dealt


## 使绊子、锁人：普攻打中了，挨打的人下回合少走一格或走不了。
func _hobble(attacker: BattleUnit, target: BattleUnit, hit: int, basic: bool) -> void:
	if hit <= 0 or not basic or not target.is_alive():
		return
	if has_trait(attacker, &"lock"):
		_locked[target] = true
		_emit("info", target, "锁住", "%s 被铁尺锁住，下回合走不了" % target.display_name())
	elif has_trait(attacker, &"trip"):
		_tripped[target] = true
		_emit("info", target, "绊", "%s 被使了绊子，下回合少走一格" % target.display_name())


## 召唤物也站上大棋盘。
func _summon(actor: BattleUnit, s: SkillData) -> void:
	var before := units.size()
	super._summon(actor, s)
	for i in range(before, units.size()):
		units[i].on_board = true
