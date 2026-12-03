#!/usr/bin/env bash
# 用 Cursor 的出图工具重画一张人物小图（地图上走的 characters，或战斗里站的 battle），原图给 tools/sprite_hd.py 处理。
#   tools/gen_sprite.sh <characters|battle> <id> [补充要求] [输出路径]
# 参考图一：旧小图的原图 art/source/<kind>/<id>.jpg 转成灰度，只用来定姿势、朝向、全身构图（灰度是为了不让 AI 照抄旧衣服的颜色）。
#   没有旧小图的（新好汉）改传林冲同类小图的灰度图，只定画风和头身比例，姿势按文字要求画；再在 sizes.json 里补上尺寸。
# 参考图二：这个人的版画立绘原图 art/inbox/<id>.*（没有就用 art/portraits/<id>.png），定长相、衣着颜色和兵器。
# 参考图三：有 art/source/weapons/<id>.png 兵器结构示意图时一起传进去。
# 输出默认 art/source/<kind>/<id>.jpg（会覆盖旧原图，旧图在 git 里）；再跑 python3 tools/sprite_hd.py <kind> <id>。
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
kind="$1"
id="$2"
extra="${3:-}"
out="${4:-$root/art/source/$kind/$id.jpg}"
# 临时文件放在项目里的 art/inbox（不提交、Godot 不导入）：Cursor 读不到工作区外面的参考图
tmp="$root/art/inbox/_sprite_${kind}_${id}"
rm -rf "$tmp"
mkdir -p "$tmp"
trap 'rm -rf "$tmp"' EXIT
name="${kind}_${id}"

old="$root/art/source/$kind/$id.jpg"
pose_ref=""
if [[ -f "$old" ]]; then
	python3 -c "from PIL import Image; Image.open('$old').convert('L').convert('RGB').save('$tmp/pose.jpg', quality=92)"
	pose_ref="参考图一：${tmp}/pose.jpg（灰度图，只参考它的姿势、朝向、身体比例和全身构图；它的衣服样式、颜色、手里的东西都不要照它）。"
else
	# 没有旧小图：拿林冲的同类小图转灰度当画风和头身比例的样子，姿势另按文字画
	python3 -c "from PIL import Image; Image.open('$root/art/source/$kind/lin_chong.jpg').convert('L').convert('RGB').save('$tmp/style.jpg', quality=92)"
	pose_ref="参考图一：${tmp}/style.jpg（灰度图，只参考它的画风、线条粗细、头身比例和画面里人物的大小；它是另一个人，姿势、长相、衣服、手里的东西都不要照它）。"
fi

portrait="$(ls "$root"/art/inbox/"$id".* 2>/dev/null | head -1 || true)"
[[ -n "$portrait" ]] || portrait="$root/art/portraits/$id.png"

weapon="$root/art/source/weapons/$id.png"
weapon_ref=""
if [[ -f "$weapon" ]]; then
	weapon_ref="参考图三：${weapon}（兵器的结构示意：兵器形状、两头的方向和大小比例照这张画，画成真实的铁兵器）。"
fi

if [[ "$kind" == "battle" ]]; then
	what="回合制战斗里站着的人物小图：全身，站姿威武、准备出手，兵器拿在手里"
else
	what="在俯视场景里走动的人物小图：全身站立，自然站姿"
fi

cd "$tmp"
cursor-agent -p --trust --sandbox enabled --output-format text "请使用你的图像生成工具（GenerateImage）生成一张图片，并保存为这个绝对路径：${tmp}/${name}.png（文件名用 ${name}）
${pose_ref}
参考图二：${portrait}（这个人的立绘：长相、年纪、发型、衣服的样式和颜色、手里的兵器和随身物件都照这张画）。
${weapon_ref}
如果图像工具支持传入参考图就把它们都传入。不要修改或创建任何其他文件，不要运行其他命令。完成后只回复保存的文件路径。

图片要求：游戏${what}。精致的高清插画，带木刻版画味道的粗黑轮廓线和平涂颜色，和参考图二同一个人、同样的衣服颜色。三分之四侧身，脸朝画面右侧，从头顶到脚底完整画出，人物居中，四周留白。背景纯白色。只画这一个人物，衣服和物件上不要任何文字、符号。
${extra}"

found="$(ls "$tmp"/"$name".* 2>/dev/null | head -1 || true)"
# Cursor 有时把图存进它自己的素材目录，找回来（同名的会存成 <名字>-2……，取最新的那张）
if [[ -z "$found" ]]; then
	found="$(ls -t "$HOME"/.cursor/projects/*/assets/"$name".* "$HOME"/.cursor/projects/*/assets/"$name"-*.* 2>/dev/null | head -1 || true)"
fi
[[ -n "$found" ]] || { echo "没有拿到 ${kind}/${id} 的图" >&2; exit 1; }
python3 -c "from PIL import Image; Image.open('$found').convert('RGB').save('$out', quality=95)"
echo "$out"
