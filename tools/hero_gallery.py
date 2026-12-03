"""生成本地好汉图鉴网页，逐个检查每位好汉的全部图片（不花 Claude 额度）。

  python3 tools/hero_gallery.py && open art/inbox/_gallery.html

收录 108 位好汉：游戏里已有的（data/heroes/*.tres）加上定装草稿里的（tools/costume_drafts.py）。
每人一张卡片，列出 原图（art/inbox）、立绘（art/portraits）、卡片半身像（art/busts）、头像（art/faces）、
地图小人（art/characters）、战斗小人（art/battle），没有的标「还没有」。
网页放在 art/inbox（不进 git、Godot 不导入），图片用相对路径读项目里的文件，重新出图后刷新网页就是最新的。
每张卡片可以勾「有问题」、写意见，意见存在浏览器里；「复制全部意见」把它们拼成一段文字，贴给 Claude。
"""
import json
import re
from pathlib import Path

import costume_drafts as c

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "art"
OUT = ART / "inbox" / "_gallery.html"

# 每种图：键、标题、文件夹（相对 art/）、在网页上显示的高度
KINDS = [
	("raw", "原图", "inbox", 260),
	("portrait", "立绘", "portraits", 260),
	("bust", "半身像", "busts", 130),
	("face", "头像", "faces", 72),
	("map", "地图小人", "characters", 130),
	("battle", "战斗小人", "battle", 130),
]


def existing_heroes() -> list[dict]:
	"""读 data/heroes/*.tres 里 [resource] 段的 id、名字、绰号、星。"""
	out = []
	for f in sorted((ROOT / "data/heroes").glob("*.tres")):
		text = f.read_text(encoding="utf-8")
		res = text[text.index("[resource]"):]
		get = lambda key: (re.search(rf'^{key} = &?"?([^"\n]*)"?$', res, re.M) or [None, ""])[1]
		out.append({"id": get("id"), "n": get("display_name"), "k": get("nickname"), "s": int(get("rarity") or 1), "order": int(get("sort_order") or 0)})
	return out


def costume_table() -> dict:
	"""art/costumes.md 里已定好汉的身份、主色、点色、标志物，按姓名查。"""
	table = {}
	for line in (ART / "costumes.md").read_text(encoding="utf-8").splitlines():
		cells = [x.strip() for x in line.strip().strip("|").split("|")]
		if len(cells) >= 6 and cells[1] in ("一", "二"):
			table[cells[0].split()[0]] = {"r": cells[2], "mt": cells[3], "at": cells[4], "b": cells[5]}
	return table


def find(folder: str, hero_id: str) -> str:
	for ext in ("png", "jpg", "jpeg", "webp"):
		if (ART / folder / f"{hero_id}.{ext}").exists():
			return ("" if folder == "inbox" else "../" + folder + "/") + f"{hero_id}.{ext}"
	return ""


def main() -> None:
	costumes = costume_table()
	heroes = []
	for h in existing_heroes():
		info = costumes.get(h["n"], {})
		heroes.append({**h, "new": False, **info})
	for h in c.HEROES:
		heroes.append({"id": h[0], "n": h[1], "k": h[2], "s": h[3], "order": 1000, "new": True,
			"r": h[4], "mt": h[6], "at": h[7], "b": h[8]})
	for h in heroes:
		h["img"] = {k: find(folder, h["id"]) for k, _, folder, _ in KINDS}
	data = json.dumps(heroes, ensure_ascii=False)
	kinds = json.dumps([[k, t, hgt] for k, t, _, hgt in KINDS], ensure_ascii=False)
	page = TEMPLATE.replace("/*HEROES*/", f"const HEROES={data};const KINDS={kinds};")
	OUT.write_text(page, encoding="utf-8")
	print(f"{len(heroes)} 位 → {OUT}")


TEMPLATE = r"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>好汉图鉴</title>
<style>
:root{--bg:#f4f0e6;--card:#fff;--ink:#1d1a16;--mute:#6b6358;--line:#ddd3c1;--red:#b8321f;--stage:#2a463c}
*{box-sizing:border-box;min-width:0}
body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.5 "Songti SC","Noto Serif SC",serif}
header{position:sticky;top:0;z-index:5;background:var(--bg);border-bottom:2px solid var(--ink);padding:12px 16px}
h1{font-size:24px;margin:0 0 8px}
.bar{display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.bar button,.bar input,.bar select{font:inherit;font-size:14px;min-height:36px;padding:0 12px;border:1.5px solid var(--ink);background:var(--card);color:var(--ink)}
.bar button[aria-pressed=true]{background:var(--ink);color:var(--bg)}
.bar input{width:12em}
.count{color:var(--mute);font-size:14px}
.copy{margin-left:auto;background:var(--red)!important;color:#fff!important;border-color:var(--red)!important}
main{padding:16px;display:grid;gap:16px}
.card{background:var(--card);border:1px solid var(--line);padding:12px 14px}
.card.bad{border:2px solid var(--red)}
.head{display:flex;flex-wrap:wrap;gap:4px 14px;align-items:baseline}
.nm{font-size:22px;font-weight:700}
.tag{font-size:13px;color:var(--mute)}
.tag b{color:var(--red);font-weight:400}
.info{font-size:14px;color:var(--mute);margin:4px 0 10px}
.imgs{display:flex;flex-wrap:wrap;gap:12px;align-items:flex-end}
figure{margin:0;text-align:center}
figure .box{background:var(--stage);display:flex;align-items:flex-end;justify-content:center;padding:4px}
figure img{display:block;cursor:zoom-in}
figure.none .box{width:90px;height:90px;align-items:center;color:#aab;font-size:13px}
figcaption{font-size:12px;color:var(--mute);margin-top:3px}
.note{display:flex;gap:8px;align-items:center;margin-top:10px}
.note label{white-space:nowrap;font-size:14px}
.note input[type=text]{flex:1;font:inherit;font-size:14px;padding:6px 8px;border:1px solid var(--line)}
#lb{position:fixed;inset:0;background:rgba(0,0,0,.85);display:none;align-items:center;justify-content:center;z-index:9;cursor:zoom-out}
#lb.on{display:flex}
#lb img{max-width:94vw;max-height:94vh;background:var(--stage)}
.toast{position:fixed;bottom:20px;left:50%;transform:translateX(-50%);background:var(--ink);color:var(--bg);padding:8px 16px;display:none;z-index:10}
</style>
</head>
<body>
<header>
<h1>好汉图鉴</h1>
<div class="bar">
<span id="grp"></span>
<input id="q" type="search" placeholder="搜名字或绰号">
<select id="bg" aria-label="图片底色">
<option value="#2a463c">墨绿底</option><option value="#1d1a16">黑底</option><option value="#ffffff">白底</option><option value="#c23a2b">红底</option><option value="checker">棋盘格</option>
</select>
<button type="button" id="onlybad" aria-pressed="false">只看有问题的</button>
<span class="count" id="count"></span>
<button type="button" class="copy" id="copy">复制全部意见</button>
</div>
</header>
<main id="list"></main>
<div id="lb"><img alt=""></div>
<div class="toast" id="toast"></div>
<script>
{
/*HEROES*/
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
let notes={};try{notes=JSON.parse(localStorage.getItem('hero_gallery_notes')||'{}')}catch(e){}
const save=()=>{try{localStorage.setItem('hero_gallery_notes',JSON.stringify(notes))}catch(e){}};
HEROES.sort((a,b)=>(a.new-b.new)||(b.s-a.s)||(a.order-b.order));
const GROUPS=["全部","已在游戏","新做的","天罡","地煞"];
let grp="全部",onlyBad=false;
const grpEl=document.getElementById('grp'),list=document.getElementById('list');
const fig=(h,[k,t,hgt])=>{
  const src=h.img[k];
  if(!src) return `<figure class="none"><div class="box">还没有</div><figcaption>${esc(t)}</figcaption></figure>`;
  return `<figure><div class="box"><img src="${esc(src)}" style="height:${hgt}px" loading="lazy" alt="${esc(h.n+t)}"></div><figcaption>${esc(t)}</figcaption></figure>`;
};
const card=h=>{
  const n=notes[h.id]||{};
  return `<article class="card${n.bad?' bad':''}" data-id="${esc(h.id)}">
<div class="head"><span class="nm">${esc(h.n)}</span><span class="tag">${esc(h.k)} · ${h.s===2?'天罡 二星':'地煞 一星'} · ${h.new?'<b>新做的</b>':'已在游戏'} · ${esc(h.id)}</span></div>
<div class="info">${h.r?esc(h.r)+'　':''}${h.mt?'主色：'+esc(h.mt)+'　':''}${h.at?'点色：'+esc(h.at)+'　':''}${h.b?'认人：'+esc(h.b):''}</div>
<div class="imgs">${KINDS.map(kd=>fig(h,kd)).join('')}</div>
<div class="note"><label><input type="checkbox" class="bad"${n.bad?' checked':''}> 有问题</label><input type="text" class="txt" placeholder="写意见，比如：头像裁歪了、兵器不对" value="${esc(n.t||'')}"></div>
</article>`};
const render=()=>{
  const q=document.getElementById('q').value.trim();
  const shown=HEROES.filter(h=>(grp==="全部"||(grp==="已在游戏"&&!h.new)||(grp==="新做的"&&h.new)||(grp==="天罡"&&h.s===2)||(grp==="地煞"&&h.s===1))
    &&(!q||h.n.includes(q)||h.k.includes(q)||h.id.includes(q))&&(!onlyBad||(notes[h.id]&&(notes[h.id].bad||notes[h.id].t))));
  grpEl.innerHTML=GROUPS.map(g=>`<button type="button" data-g="${g}" aria-pressed="${g===grp}">${g}</button>`).join(' ');
  list.innerHTML=shown.map(card).join('')||'<p>没有符合的好汉</p>';
  document.getElementById('count').textContent=`${shown.length} 位`;
  applyBg();
};
const applyBg=()=>{
  const v=document.getElementById('bg').value;
  for(const b of document.querySelectorAll('figure:not(.none) .box')){
    b.style.background=v==='checker'?'repeating-conic-gradient(#bbb 0 25%,#eee 0 50%) 0 0/16px 16px':v;
  }
};
grpEl.addEventListener('click',e=>{const b=e.target.closest('button');if(b){grp=b.dataset.g;render();}});
document.getElementById('q').addEventListener('input',render);
document.getElementById('bg').addEventListener('change',applyBg);
document.getElementById('onlybad').addEventListener('click',e=>{onlyBad=!onlyBad;e.target.setAttribute('aria-pressed',onlyBad);render();});
list.addEventListener('change',e=>{
  const c=e.target.closest('.card');if(!c)return;const id=c.dataset.id;
  notes[id]=notes[id]||{};
  if(e.target.classList.contains('bad')){notes[id].bad=e.target.checked;c.classList.toggle('bad',e.target.checked);}
  if(e.target.classList.contains('txt')){notes[id].t=e.target.value;}
  save();
});
list.addEventListener('input',e=>{if(e.target.classList.contains('txt')){const id=e.target.closest('.card').dataset.id;notes[id]=notes[id]||{};notes[id].t=e.target.value;save();}});
const lb=document.getElementById('lb');
list.addEventListener('click',e=>{if(e.target.tagName==='IMG'){lb.querySelector('img').src=e.target.src;lb.classList.add('on');}});
lb.addEventListener('click',()=>lb.classList.remove('on'));
document.addEventListener('keydown',e=>{if(e.key==='Escape')lb.classList.remove('on');});
const toast=t=>{const el=document.getElementById('toast');el.textContent=t;el.style.display='block';setTimeout(()=>el.style.display='none',2000);};
document.getElementById('copy').addEventListener('click',async()=>{
  const lines=HEROES.filter(h=>notes[h.id]&&(notes[h.id].bad||notes[h.id].t)).map(h=>`${h.n}（${h.id}）：${notes[h.id].t||'有问题'}`);
  if(!lines.length){toast('还没有写任何意见');return;}
  const text='好汉图鉴意见：\n'+lines.join('\n');
  try{await navigator.clipboard.writeText(text);toast(`已复制 ${lines.length} 条意见`);}
  catch(err){prompt('复制下面的文字：',text);}
});
render();
}
</script>
</body>
</html>
"""


if __name__ == "__main__":
	main()
