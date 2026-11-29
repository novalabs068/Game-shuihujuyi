class_name ItemIcons
## 行囊里的木刻小图标（art/icons/<名字>.png）：兵甲按样子归类，几十件兵器共用一套单刀、枪、斧……的图。

const DIR := "res://art/icons/"
## 装备 id → 图标名；没写的按栏位用 SLOT_DEFAULT
const EQUIP := {
	&"ba_leng_shui_mo_bian": "bang", &"bin_tie_lian_huan_jian": "bang",
	&"bai_la_qiang": "qiang", &"mo_tian_chang_qiang": "qiang", &"zhang_ba_she_mao": "qiang",
	&"po_zhen_tie_zhui": "qiang", &"shuai_zi_da_qi": "qiang", &"ye_xing_gou_suo": "lian", &"xing_dou_shuang_lian": "lian",
	&"shao_hua_san_jian_dao": "qiang", &"da_hu_qiang_bang": "bang", &"shan_dian_duan_bang": "bang", &"cai_yuan_tie_chu": "bang",
	&"huang_ni_gang_jiu_dan": "bang", &"pi_li_lang_ya_bang": "chui", &"liu_xing_tong_chui": "chui", &"jin_lun_pao": "chui",
	&"hei_xuan_feng_shuang_fu": "fu", &"chuan_yang_diao_gong": "gong", &"hao_ling_xiang_jian": "gong",
	&"qing_feng_jian": "jian", &"song_wen_gu_tong_jian": "jian",
	&"shen_ji_shuang_dao": "shuangdao", &"yan_ling_shuang_dao": "shuangdao", &"xue_hua_jie_dao": "shuangdao",
	&"shui_mo_chan_zhang": "chanzhang", &"hui_chun_jin_zhen": "yaoping", &"shen_xing_jia_ma": "hufu",
	&"mian_jia": "bujia", &"niu_pi_jia": "bujia", &"xi_pi_jia": "bujia", &"suo_zi_jia": "tiejia", &"wu_jin_ruan_jia": "tiejia",
	&"hu_fu_yu_pei": "yupei", &"tong_ling": "ling", &"hui_chun_xiang_nang": "xiangnang", &"ping_an_fu": "hufu",
	&"qian_li_xue": "zhanpao", &"huang_biao_ma": "ma", &"zao_hong_ma": "ma", &"ti_xue_wu_zhui": "ma",
	&"qing_cong_ma": "baima", &"zhao_ye_yu_shi_zi": "baima",
}
const SLOT_DEFAULT := ["dandao", "bujia", "yupei", "ma"]
const MEDICINE := {
	&"zhi_xue_cao": "caoyao", &"jin_chuang_yao": "yaoping", &"hui_chun_san": "yaoping",
	&"xu_ming_gao": "yaowan", &"huan_hun_dan": "yaowan",
}


static func get_icon(icon_name: String) -> Texture2D:
	var path := DIR + icon_name + ".png"
	return load(path) if ResourceLoader.exists(path) else null


static func equip(d: EquipData) -> Texture2D:
	return get_icon(EQUIP.get(d.id, SLOT_DEFAULT[d.slot]))


static func medicine(id: StringName) -> Texture2D:
	return get_icon(MEDICINE.get(id, "yaoping"))
