@tool
class_name JpgTextureLoader
extends ResourceFormatLoader
## 让 load("res://….jpg") 直接读原来的 JPG 文件，变成 ImageTexture。
##
## 为什么：Godot 把 JPG 导入成「无损」纹理时，是先解开成像素再无损重存，体积是原 JPG 的三倍多
## （列传背景、舆图、标题和招募底图原图约 50MB，进包后约 160MB）。现在这些 JPG 的导入方式改成
## 「原样保留」（.import 里 importer="keep"），安装包里放的就是原文件，运行时在这里解码；
## 解出来的像素和以前导入的一模一样（测试 test_jpg_loader 会逐像素比对），画质没有任何损失。
##
## 有 class_name 的 ResourceFormatLoader 一般会被 Godot 自动登记（编辑器里靠这个）；导出后有的启动方式
## 不会自动登记，所以 GameDB 一开始还会调 ensure_registered() 补一次。登记后 load()、
## ResourceLoader.exists()、后台载入 load_threaded_request() 都照常用，别处的代码不用改。

## 不生成多级纹理（mipmap）的图：舆图的分块原样 1:1 显示，以前导入时也没开。
## 其余 JPG（列传背景、标题、招募、舆图总览）缩小显示，跟以前一样生成多级纹理，线条不起锯齿。
const NO_MIPMAP_DIRS: Array[String] = ["res://art/maps/jianghu/"]
## 舆图分块文件名（行_列.jpg），总览图 overview.jpg 不算在内。
const TILE_NAME := "^\\d+_\\d+\\.jpg$"

## 已经有一个本加载器登记过了（自动登记时引擎会 new 一个，_init 里记下）。
static var registered := false


func _init() -> void:
	registered = true


## 还没登记就登记一个（GameDB 是第一个自动加载，在它读数据之前调）。
static func ensure_registered() -> void:
	if not registered:
		ResourceLoader.add_resource_format_loader(JpgTextureLoader.new(), true)


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray(["jpg", "jpeg"])


func _handles_type(type: StringName) -> bool:
	return ClassDB.is_parent_class("ImageTexture", type)


func _get_resource_type(path: String) -> String:
	return "ImageTexture" if path.get_extension().to_lower() in ["jpg", "jpeg"] else ""


func _load(path: String, _original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return ERR_FILE_NOT_FOUND
	var image := Image.new()
	var err := image.load_jpg_from_buffer(bytes)
	if err != OK:
		return err
	if wants_mipmaps(path):
		image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## 这张图要不要多级纹理（规则见 NO_MIPMAP_DIRS）。
static func wants_mipmaps(path: String) -> bool:
	var regex := RegEx.create_from_string(TILE_NAME)
	for dir in NO_MIPMAP_DIRS:
		if path.begins_with(dir) and regex.search(path.get_file()) != null:
			return false
	return true
