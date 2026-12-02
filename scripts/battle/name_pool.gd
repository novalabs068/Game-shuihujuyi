class_name NamePool
extends RefCounted
## 古典名字库（纯规则）：新玩家起名时没填名字，就从这里随机拼一个「姓 + 名」，免得人人都叫「无名」。
## 男女各用一套名字；拼出来要是撞上水浒好汉或名人（如「林冲」「韩信」），就重新抽。

## 单姓：常见又有江湖味的
const SURNAMES: Array[String] = [
	"林", "沈", "顾", "陆", "叶", "萧", "裴", "苏", "韩", "秦",
	"柳", "楚", "谢", "江", "温", "薛", "方", "孟", "程", "杜",
	"唐", "白", "贺", "卫", "严", "傅", "陶", "云", "庄", "凌",
]
## 复姓：少放几个，抽到的机会和单姓一样按个数算
const COMPOUND_SURNAMES: Array[String] = [
	"慕容", "欧阳", "上官", "司马", "独孤", "令狐", "南宫", "东方", "长孙", "皇甫",
]
## 男子名（两字为主，夹几个单字）
const MALE_GIVEN: Array[String] = [
	"怀远", "守拙", "长风", "云起", "行之", "景明", "承远", "思齐", "知微", "沧澜",
	"子安", "叔夜", "仲平", "伯阳", "明远", "致远", "君实", "鸿渐", "孤城", "寒山",
	"不疑", "无忌", "一苇", "听松", "抱朴", "惊澜", "望岳", "临川", "少卿", "重光",
	"恒", "毅", "川", "昭", "钧", "衡", "峻", "朗",
]
## 女子名
const FEMALE_GIVEN: Array[String] = [
	"若兰", "婉清", "素心", "映雪", "听雨", "晚晴", "疏影", "青萝", "云裳", "采莲",
	"凝霜", "惊鸿", "红缨", "飞霜", "月华", "秋水", "灵犀", "如是", "清欢", "南枝",
	"含章", "折梅", "照影", "流萤", "念慈", "怀素", "知秋", "雁回", "初晴", "挽月",
	"婉", "瑶", "琴", "兰", "霜", "宁",
]
## 不能拼出来的名字：水浒好汉之外的名人、奸臣（好汉名字由调用方另外传进来）
const BLOCKED: Array[String] = [
	"韩信", "萧何", "白起", "唐婉", "苏宁", "柳如是", "方鸿渐", "司马君实", "长孙无忌",
]
## 换名字时最多重抽几次（名字库很大，几乎用不到）
const MAX_TRIES := 50


## 随机一个名字。female 为真用女子名；avoid 里的名字（如水浒好汉）不会抽到；last 不想和上一个一样时传进来。
static func random_name(female: bool, rng: RandomNumberGenerator, avoid: Array = [], last := "") -> String:
	var given := FEMALE_GIVEN if female else MALE_GIVEN
	var name := ""
	for i in MAX_TRIES:
		var k := rng.randi_range(0, SURNAMES.size() + COMPOUND_SURNAMES.size() - 1)
		var surname := SURNAMES[k] if k < SURNAMES.size() else COMPOUND_SURNAMES[k - SURNAMES.size()]
		name = surname + given[rng.randi_range(0, given.size() - 1)]
		if not blocked(name, avoid) and name != last:
			return name
	return name


## 这个名字不能用：在黑名单里，或者撞上要避开的名字。
static func blocked(name: String, avoid: Array = []) -> bool:
	return BLOCKED.has(name) or avoid.has(name)
