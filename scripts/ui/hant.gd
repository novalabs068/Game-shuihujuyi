class_name Hant
## 简体 / 繁体：游戏文字都按简体写，选了繁体就在显示时换成繁体（台湾通行字形）。
##
## 怎么换：往 Godot 的 TranslationServer 挂一个「翻译」（HantTranslation），Label、Button、RichTextLabel 这些控件
## 显示文字前都会过一遍翻译，于是所有界面、剧本、好汉资料一起变成繁体，不用每处单独改。
## 自己用 draw_string 画的字不走翻译，要手动套 Hant.t()。输入框里玩家打的字（起名）不换。
##
## 字表和词表在 data/hant/（tools/make_hant.py 从 OpenCC 生成）：先找最长的词（「头发」→「頭髮」、「皇后」不变），
## 找不到再逐字换。
##
## 选哪种：设置里选过就照选的；没选过（第一次打开）看系统语言，繁体中文（台湾、香港、澳门，或标明 Hant）用繁体，
## 其余都用简体。

const CHARS_PATH := "res://data/hant/chars.txt"
const PHRASES_PATH := "res://data/hant/phrases.txt"
## 设置里记的选择：「hans」简体、「hant」繁体；没有这一项就跟系统
const PREF_SECTION := "ui"
const PREF_KEY := "script"
const HANS := "hans"
const HANT := "hant"
## 系统语言是中文、地区是这几处（或者文字写明 Hant）时，默认繁体
const HANT_REGIONS := ["TW", "HK", "MO"]
## 换过的句子记下来，下次直接用；超过这么多条就清空重记（剧本一句一句往下读，旧句子用不着了）
const CACHE_MAX := 4000

static var _on := false
## 简 → 繁，单字
static var _chars: Dictionary = {}
## 词的第一个字 → 以它开头的词 [简, 繁]，长的在前（最长匹配）
static var _phrases: Dictionary = {}
static var _cache: Dictionary = {}
static var _translation: Translation
static var _added := false


## 系统语言（OS.get_locale() 的写法，如 zh_TW、zh_Hant_HK、zh-HK、zh_CN、en_US）是不是繁体中文。
static func locale_is_hant(locale: String) -> bool:
	var parts := locale.replace("-", "_").split("_")
	if parts.is_empty() or parts[0].to_lower() != "zh":
		return false
	# 写明了文字（Hans / Hant）就听文字的，没写再看地区
	var subtags := Array(parts.slice(1)).map(func(p: String) -> String: return p.to_upper())
	if subtags.has("HANS"):
		return false
	if subtags.has("HANT"):
		return true
	for region: String in HANT_REGIONS:
		if subtags.has(region):
			return true
	return false


## 设置里选过的（HANS / HANT），没选过是空字符串
static func saved_choice() -> String:
	return str(Prefs.get_value(PREF_SECTION, PREF_KEY, ""))


## 该用繁体吗：选过就照选的，没选过看系统语言
static func wanted(saved := saved_choice(), locale := OS.get_locale()) -> bool:
	if saved == HANT:
		return true
	if saved == HANS:
		return false
	return locale_is_hant(locale)


## 现在是不是繁体
static func is_on() -> bool:
	return _on


## 开游戏时调一次：按设置或系统语言切好。
static func apply_saved() -> void:
	apply(wanted())


## 在设置里选了简体或繁体：记下来（以后不再跟系统），马上切换。
static func choose(hant: bool) -> void:
	Prefs.set_value(PREF_SECTION, PREF_KEY, HANT if hant else HANS)
	apply(hant)


## 切到繁体或简体：挂上或摘下翻译，毛笔字换成有繁体字的字体。所有控件会收到「翻译变了」的通知自己重画。
static func apply(hant: bool) -> void:
	_on = hant
	if _translation == null:
		_translation = HantTranslation.new()
		_translation.locale = "zh_TW"
	UiKit.use_hant_fonts(hant)
	if hant:
		_load()
		if not _added:
			TranslationServer.add_translation(_translation)
			_added = true
		TranslationServer.set_locale("zh_TW")
	else:
		if _added:
			TranslationServer.remove_translation(_translation)
			_added = false
		TranslationServer.set_locale("zh_CN")


## 现在是繁体就换成繁体，否则原样。给 draw_string 这类不走翻译的地方用。
static func t(text: String) -> String:
	return to_hant(text) if _on else text


## 简体换成繁体（不管现在选的哪种）。
static func to_hant(text: String) -> String:
	if _cache.has(text):
		return _cache[text]
	_load()
	var out := PackedStringArray()
	var n := text.length()
	var i := 0
	while i < n:
		var c := text[i]
		var matched := false
		if _phrases.has(c):
			for pair: PackedStringArray in _phrases[c]:
				var k := pair[0]
				if k.length() <= n - i and text.substr(i, k.length()) == k:
					out.append(pair[1])
					i += k.length()
					matched = true
					break
		if not matched:
			out.append(_chars.get(c, c))
			i += 1
	var result := "".join(out)
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	_cache[text] = result
	return result


static func _load() -> void:
	if not _chars.is_empty():
		return
	for line in FileAccess.get_file_as_string(CHARS_PATH).split("\n", false):
		var kv := line.split("\t")
		_chars[kv[0]] = kv[1]
	for line in FileAccess.get_file_as_string(PHRASES_PATH).split("\n", false):
		var kv := line.split("\t")
		var first := kv[0][0]
		if not _phrases.has(first):
			_phrases[first] = []
		(_phrases[first] as Array).append(kv)
	for list: Array in _phrases.values():
		list.sort_custom(func(a: PackedStringArray, b: PackedStringArray) -> bool: return a[0].length() > b[0].length())
