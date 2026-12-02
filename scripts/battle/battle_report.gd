class_name BattleReport
## 战报：一场仗打完（赢、输、撤退都算）记一份，存进存档，在「江湖榜 · 战报」里翻看。
## 记的是：什么时候、在哪、打的谁、结果、几回合、几颗星，我方每人输出 / 承伤 / 治疗 / 击倒，以及这一仗的所得。
## 纯数据（只用 JSON 认得的字典、数组、字符串、数字），不碰 GameState，方便测试。

## 存档里最多留几份战报（新的在前，多了把最老的丢掉），免得存档越存越大
const KEEP := 50
## 结果
const WIN := "win"
const LOSE := "lose"
const FLEE := "flee"
## 结果 → 显示的字（印章上的字）
const RESULT_NAMES := {WIN: "胜", LOSE: "败", FLEE: "撤"}
## 我方每人记的统计项（BattleStats 的键），顺序就是战报表格的列
const UNIT_KEYS: Array[String] = ["dealt", "taken", "healed", "kills"]


## 从打完的这一仗生成一份战报。kind 是这仗的来历（遇敌、悬赏、擂台、列传……），
## place 是地点名，result 是 WIN / LOSE / FLEE；所得之后用 add_gain 补。
static func build(model: BattleModel, kind: String, place: String, result: String, unix_time := 0) -> Dictionary:
	var team: Array = []
	var foes: Array = []
	for u in model.units:
		if u.is_summon():
			continue
		if u.side == BattleUnit.Side.PLAYER:
			var row := {"name": u.display_name(), "level": u.level, "down": not u.is_alive()}
			for key in UNIT_KEYS:
				row[key] = model.stats.total(u, key)
			team.append(row)
		else:
			foes.append({"name": u.display_name(), "level": u.level, "boss": u.data.is_boss})
	var title := model.stage.title if model.stage != null and model.stage.title != "" else foe_text(foes)
	return {
		"time": unix_time,
		"kind": kind,
		"title": title,
		"place": place,
		"result": result,
		"rounds": model.round_number(),
		"stars": model.stars() if result == WIN else 0,
		"team": team,
		"foes": foes,
		"gains": [],
	}


## 记一项所得（「经验 +120」「得到凡品「铁脊弓」」这样一句）；空的不记。
## 一句里用全角空格隔开的几项（Rewards.grant 的返回）拆开分别记。
static func add_gain(report: Dictionary, text: String) -> void:
	for part in text.split("　", false):
		report["gains"].append(part)


## 把新战报放到最前面，超过 KEEP 份把最老的丢掉。
static func push(reports: Array, report: Dictionary) -> void:
	reports.push_front(report)
	while reports.size() > KEEP:
		reports.pop_back()


## 敌人一栏：同名的合起来写「喽啰 ×3」，头目排前面。
static func foe_text(foes: Array) -> String:
	var counts := {}
	var bosses := PackedStringArray()
	for f: Dictionary in foes:
		var n: String = f["name"]
		if f.get("boss", false) and not n in bosses:
			bosses.append(n)
		counts[n] = int(counts.get(n, 0)) + 1
	var names := PackedStringArray()
	var order := Array(bosses)
	for n: String in counts:
		if not n in order:
			order.append(n)
	for n: String in order:
		names.append(n if counts[n] == 1 else "%s ×%d" % [n, counts[n]])
	return "、".join(names)


## 头功：我方输出最多的那位（没人出过手返回空）。
static func top_dealer(report: Dictionary) -> String:
	var best := ""
	var most := 0
	for row: Dictionary in report.get("team", []):
		if int(row.get("dealt", 0)) > most:
			most = int(row["dealt"])
			best = row["name"]
	return best


## 几份战报里胜、败、撤各几场：{"win": n, "lose": n, "flee": n}。
static func tally(reports: Array) -> Dictionary:
	var out := {WIN: 0, LOSE: 0, FLEE: 0}
	for r: Dictionary in reports:
		var key: String = r.get("result", LOSE)
		if out.has(key):
			out[key] += 1
	return out


## 「12-02 14:30」这样的时间（存的是 unix 秒，按本地时区显示）；没记时间返回空。
static func time_text(unix_time: int) -> String:
	if unix_time <= 0:
		return ""
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	var d := Time.get_datetime_dict_from_unix_time(unix_time + bias * 60)
	return "%02d-%02d %02d:%02d" % [d["month"], d["day"], d["hour"], d["minute"]]
