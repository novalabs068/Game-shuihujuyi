class_name Opening
## 开局小仗：建好角色第一次踏进东京，两个泼皮抢了卖炊饼老汉的钱袋，统领一个人上前打一仗；
## 打赢了才给开局的聚义令，引去聚义厅招募。输了不记伤，可以再打。

## 新档才有的标记：要打这一仗 / 打赢了 / 老汉道过谢了
const FLAG_ON := "intro_on"
const FLAG_DONE := "intro_done"
const FLAG_THANKED := "intro_thanked"
const SCENE := "dongjing_street"
## 打赢给的聚义令（原来一开局就给）
const TOKENS := 10
const ENEMIES: Array[String] = ["po_pi", "po_pi"]
const ENEMY_LEVEL := 1
## 敌人打几折：统领一个人上，道士、郎中身板弱，也要打得赢
const ENEMY_POWER := 0.7

const BEFORE: Array[String] = [
	"东京街头，人来人往。前头忽然一阵乱，两个泼皮按住一个卖炊饼的老汉，劈手夺了他的钱袋。",
	"卖炊饼老汉：那是小老儿一家的米钱！各位行行好，拦住他们！",
	"泼皮：老东西，这条街上做买卖，不孝敬爷爷们，你还想有米钱？",
	"我：光天化日，抢一个卖炊饼的，好大的本事。把钱袋放下。",
	"泼皮：哪来的野人，也管爷爷的闲事？一起打！",
]
const AFTER: Array[String] = [
	"两个泼皮丢下钱袋，一溜烟跑了。老汉捧着钱袋，连连作揖。",
	"卖炊饼老汉：多谢恩人！小老儿没什么谢你的，这几个炊饼，趁热吃。",
	"茶博士：客官好身手！只是这东京城里，一个人本事再大，也打不过一街的泼皮。",
	"茶博士：城里有座聚义厅，四方好汉都在那里落脚。前些日子有位客人留下这包令牌，说遇上肯管闲事的，就送了。我看，正该给客官。",
	"我：聚义令？好，我去会会这些好汉。",
]


static func stage() -> StageData:
	var st := StageData.new()
	st.id = "opening"
	st.title = "街头不平"
	for id in ENEMIES:
		st.enemies.append(load("res://data/enemies/%s.tres" % id) as UnitData)
	st.enemy_level = ENEMY_LEVEL
	st.recommended_level = ENEMY_LEVEL
	st.enemy_power = ENEMY_POWER
	return st


## 交给 main 的额外奖励：opening 这个键表示不记伤、输了可以再打、随时能退。
static func bonus() -> Dictionary:
	return {"opening": true, "tokens": TOKENS, "flag": FLAG_DONE, "text": ""}
