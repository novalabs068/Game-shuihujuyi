class_name Prefs
## 玩家设置的读写（user://settings.cfg）：音乐开关和音量、战斗倍速、自动战斗、战棋试玩。和存档分开，重开不清。

const PATH := "user://settings.cfg"


static func get_value(section: String, key: String, default: Variant) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return default
	return cfg.get_value(section, key, default)


static func set_value(section: String, key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value(section, key, value)
	cfg.save(PATH)


## 战斗几倍速（1～3）。老设置只记了「默认 2 倍速」开关，没有新档位时按它算。
static func battle_speed() -> int:
	var old: bool = get_value("battle", "fast", false)
	return clampi(int(get_value("battle", "speed", 2 if old else 1)), 1, 3)


static func set_battle_speed(k: int) -> void:
	set_value("battle", "speed", k)
	set_value("battle", "fast", k > 1)
