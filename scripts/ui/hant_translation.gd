class_name HantTranslation
extends Translation
## 挂在 TranslationServer 上的「翻译」：控件要显示的每句文字都从这里过一遍，换成繁体（规则见 Hant）。


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	return StringName(Hant.to_hant(String(src_message)))


func _get_plural_message(src_message: StringName, _src_plural_message: StringName, _n: int, _context: StringName) -> StringName:
	return StringName(Hant.to_hant(String(src_message)))
