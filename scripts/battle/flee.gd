class_name Flee
## 撤退的规则（纯规则）：不一定走得脱。走不脱，全队乱了阵脚，各错过一次出手，等于白挨敌人一轮；
## 每失手一次下次就更容易走脱，不会一直困着。列传、擂台、投名状、开局小仗随时能退，不走这里。

## 第一次撤退的成算
const BASE_CHANCE := 0.6
## 每失手一次，下次多这么多（第三次必定走脱）
const CHANCE_PER_FAIL := 0.2


## 已经失手 fails 次之后，这一次的成算（0～1）。
static func chance(fails: int) -> float:
	return minf(BASE_CHANCE + CHANCE_PER_FAIL * fails, 1.0)


static func confirm_text(fails: int) -> String:
	return "要撤吗？有%s成把握走脱。走不脱，全队各错过一次出手，白挨敌人一轮。" % UiKit.cn_number(roundi(chance(fails) * 10)) if chance(fails) < 1.0 else "要撤吗？这一次一定走得脱。"
