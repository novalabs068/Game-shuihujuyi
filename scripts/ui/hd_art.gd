class_name HdArt
## 高清人物小图：art/characters（场景里走的）、art/battle（战斗里站的）、art/skill（绝招里的火炮、青龙、柳树……）
## 是按旧像素图 SCALE 倍画的插画；art/fx 的序列帧特效是放大 FX_SCALE 倍的（tools/fx_hd.py）。
## of() 把它标回旧像素小人的大小（取样还用高清像素），排版、脚底对齐、走路分腿这些按图大小算的地方都不用改；
## 显示时用 apply_filter 换成平滑取样（不能套 pixel_sharp 着色器，它会按标回的大小对齐像素，又变成马赛克）。
## 出图见 tools/sprite_hd.py。

const DIRS: Array[String] = ["res://art/characters/", "res://art/battle/", "res://art/skill/", "res://art/fx/"]
## 和 tools/sprite_hd.py 的 SCALE 一致
const SCALE := 4
## 序列帧特效的倍数，和 tools/fx_hd.py 的 SCALE 一致（大图集放 4 倍会超手机贴图上限）
const FX_DIR := "res://art/fx/"
const FX_SCALE := 2

## 路径 → 弱引用：画面上还有人用着就复用，都不用了就放掉（不然逛久了所有人物图都留在显存里）
static var _cache: Dictionary[String, WeakRef] = {}


## 高清人物图标回旧尺寸的版本（还有人用着的就复用）；别的图原样返回
## 注意：缓存只是弱引用，返回的图要存在变量里（节点成员、texture 属性）；在 _draw 里临时取来就画，
## 画完图就被回收，显卡拿到空贴图会画成白块。
static func of(tex: Texture2D) -> Texture2D:
	if tex == null or tex.has_meta(&"hd"):
		return tex
	var path := tex.resource_path
	if not _in_dirs(path):
		return tex
	if _cache.has(path):
		var alive: Texture2D = _cache[path].get_ref()
		if alive != null:
			return alive
	var image := tex.get_image()
	if not image.has_mipmaps():
		image.generate_mipmaps()
	var hd := ImageTexture.create_from_image(image)
	hd.set_size_override(Vector2i(tex.get_size()) / (FX_SCALE if path.begins_with(FX_DIR) else SCALE))
	hd.set_meta(&"hd", true)
	_cache[path] = weakref(hd)
	return hd


## 是不是高清插画（人物小图、建筑、摆件），不是像素图
static func is_hd(tex: Texture2D) -> bool:
	return tex != null and (tex.has_meta(&"hd") or _in_dirs(tex.resource_path) or PropData.is_hd(tex))


## 按图选取样方式：高清图平滑取样（带多级纹理，缩小了也不闪），像素图用锐利像素着色器
static func apply_filter(item: CanvasItem, tex: Texture2D) -> void:
	if is_hd(tex):
		item.material = null
		item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		UiKit.pixel_crisp(item)


static func _in_dirs(path: String) -> bool:
	for dir in DIRS:
		if path.begins_with(dir):
			return true
	return false
