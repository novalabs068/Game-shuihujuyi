#!/usr/bin/env bash
# 用 Cursor 的出图工具，按版画风格样板生成一张人物立绘。
#   tools/gen_portrait.sh <id>
# 人物描述在 art/prompts/<id>.txt，风格固定段在 art/STYLE.md，原图存到 art/inbox/<id>.png 或 .jpg。
# 兵器形状光靠文字 AI 常画错（鲁智深的月牙铲画成偃月刀）：有 art/source/weapons/<id>.png 兵器结构示意图时一起当参考图传进去。
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
id="$1"
inbox="$root/art/inbox"
seed="$inbox/lin_chong.jpg"
character="$(cat "$root/art/prompts/$id.txt")"
weapon="$root/art/source/weapons/$id.png"
weapon_ref=""
if [[ -f "$weapon" ]]; then
	weapon_ref="参考图二：${weapon}（这是人物手里兵器的结构示意：兵器的形状、两头的方向和大小比例要照这张画，但要画成木刻版画风格的铁兵器，不要照抄它的灰色平涂）。"
fi
style="$(sed -n '/<!-- prompt:begin -->/,/<!-- prompt:end -->/p' "$root/art/STYLE.md" | sed '1d;$d')"

cd "$inbox"
cursor-agent -p --trust --sandbox enabled --output-format text "请使用你的图像生成工具（GenerateImage）生成一张图片，并保存为这个绝对路径：${inbox}/${id}.png
参考图：${seed}（如果图像工具支持传入参考图就传入它；只参考画风，不要参考人物长相、衣服和手里的东西：参考图里的斗篷、雪花、花枪和酒葫芦都不要画，人物拿什么只看下面的描述）。
${weapon_ref}
不要修改或创建任何其他文件，不要运行其他命令。完成后只回复保存的文件路径。

图片要求：
${character}
${style}"

# Cursor 有时把图存进它自己的素材目录，找回来（同名的会存成 <名字>-2、<名字>-3……，取最新的那张）
if ! ls "$inbox/$id".* >/dev/null 2>&1; then
	found="$(ls -t "$HOME"/.cursor/projects/*/assets/"$id".* "$HOME"/.cursor/projects/*/assets/"$id"-*.* 2>/dev/null | head -1 || true)"
	if [[ -n "$found" ]]; then
		cp "$found" "$inbox/$id.${found##*.}"
	fi
fi
ls "$inbox/$id".* >/dev/null 2>&1 || { echo "没有拿到 ${id} 的图" >&2; exit 1; }
