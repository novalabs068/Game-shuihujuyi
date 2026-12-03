"""把 art/inbox 里新出的立绘原图拼成一张本地看图页，方便用户挑图（不花 Claude 额度）。

  python3 tools/review_sheet.py      # 生成 art/inbox/_review.html，用浏览器打开
  open art/inbox/_review.html

每张图旁边写着名字、绰号、主色、点色、标志物（取自 tools/costume_drafts.py），
还有对应的提示词文件路径：不满意就改那个文件，删掉原图，再跑 tools/gen_portraits_batch.sh <id>。
旁边放林冲样板做对照。
"""
import html
from pathlib import Path

import costume_drafts as c

ROOT = Path(__file__).resolve().parent.parent
INBOX = ROOT / "art/inbox"


def find(id_: str) -> str:
	for ext in ("png", "jpg", "jpeg", "webp"):
		if (INBOX / f"{id_}.{ext}").exists():
			return f"{id_}.{ext}"
	return ""


def main() -> None:
	cards = []
	missing = []
	for h in c.HEROES:
		img = find(h[0])
		if not img:
			missing.append(h[1])
			continue
		e = html.escape
		cards.append(
			f'<figure id="{e(h[0])}"><a href="{e(img)}" target="_blank"><img src="{e(img)}" loading="lazy"></a>'
			f'<figcaption><b>{e(h[1])}</b> {e(h[2])} <small>{"天罡" if h[3] == 2 else "地煞"} · {e(h[0])}</small><br>'
			f'主色：{e(h[6])}　点色：{e(h[7])}<br>认人：{e(h[8])}<br>'
			f'<code>art/prompts/{e(h[0])}.txt</code></figcaption></figure>'
		)
	seed = find("lin_chong")
	page = f"""<!DOCTYPE html><html lang="zh-CN"><meta charset="utf-8"><title>立绘挑图</title>
<style>
body{{margin:0;padding:16px;background:#f4f0e6;font:14px/1.5 "Songti SC",serif;color:#1d1a16}}
h1{{font-size:24px;margin:0 0 6px}}
.top{{display:flex;gap:16px;align-items:flex-start;margin-bottom:16px}}
.top img{{height:220px;border:1px solid #ccc;background:#fff}}
.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:14px}}
figure{{margin:0;background:#fff;border:1px solid #d8d0c0;padding:8px}}
figure img{{width:100%;display:block}}
figcaption{{margin-top:6px}}
small{{color:#777}}
code{{font-size:12px;color:#555}}
</style>
<div class="top">{f'<img src="{seed}" title="样板：林冲">' if seed else ''}
<div><h1>立绘挑图（{len(cards)} 张）</h1>
<p>左边是林冲样板。点图看原图。不满意的：改下面写的提示词文件，删掉 art/inbox 里那张原图，再跑 <code>tools/gen_portraits_batch.sh &lt;id&gt;</code>；或者把名字和问题告诉 Claude。</p>
{'<p>还没有图：' + html.escape('、'.join(missing)) + '</p>' if missing else ''}</div></div>
<div class="grid">{''.join(cards)}</div></html>"""
	(INBOX / "_review.html").write_text(page, encoding="utf-8")
	print(f"{len(cards)} 张，缺 {len(missing)} 张 → {INBOX / '_review.html'}")


if __name__ == "__main__":
	main()
