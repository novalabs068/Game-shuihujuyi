#!/usr/bin/env bash
# 批量出立绘：逐个调用 tools/gen_portrait.sh（用 Cursor 出图，不花 Claude 额度）。
#   tools/gen_portraits_batch.sh            # 出 tools/costume_drafts.py 里所有还没有原图的好汉
#   tools/gen_portraits_batch.sh song_jiang lu_junyi   # 只出指定的几位
# 已经有 art/inbox/<id>.* 的跳过（想重出就先删掉那张）。出完自己挑，不满意的改 art/prompts/<id>.txt 再出。
# 某一位失败不会中断，最后列出失败名单。
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
inbox="$root/art/inbox"
mkdir -p "$inbox"
touch "$inbox/.gdignore"   # Godot 不导入这个文件夹

# 样板图：worktree 里没有 art/inbox，要先从主仓库拷一份
if [[ ! -f "$inbox/lin_chong.jpg" ]]; then
	echo "缺样板图 art/inbox/lin_chong.jpg，先运行：cp ~/Projects/shuihu/art/inbox/lin_chong.jpg \"$inbox/\"" >&2
	exit 1
fi

if [[ $# -gt 0 ]]; then
	ids=("$@")
else
	ids=($(python3 -c "import sys; sys.path.insert(0, '$root/tools'); import costume_drafts as c; print(' '.join(h[0] for h in c.HEROES))"))
fi

failed=()
done_n=0
for id in "${ids[@]}"; do
	if ls "$inbox/$id".* >/dev/null 2>&1; then
		echo "跳过 ${id}（已有原图）"
		continue
	fi
	echo "── 出图 ${id} ──"
	if "$root/tools/gen_portrait.sh" "$id"; then
		done_n=$((done_n + 1))
	else
		failed+=("$id")
	fi
done

echo "完成 ${done_n} 张。"
[[ ${#failed[@]} -eq 0 ]] || echo "失败：${failed[*]}（可以单独重跑：tools/gen_portraits_batch.sh ${failed[*]}）"
