#!/usr/bin/env python3
"""生成游戏里简体转繁体用的字表和词表（data/hant/），并把繁体字补进 art/fonts/chars.txt。

    python3 tools/make_hant.py <OpenCC 字典目录>

字典从 OpenCC（Apache 2.0，github.com/BYVoid/OpenCC 的 data/dictionary/）下载：
  STCharacters.txt（简→繁 单字）、STPhrases.txt（简→繁 词组，解决「后/後」「发/髮」这类一对多）、
  TWVariants.txt（台湾通行字形，如 着→著、裏→裡）。
做法和 OpenCC 的 s2tw 一样：先按词组最长匹配，剩下的逐字换，最后换成台湾通行字形。
- data/hant/chars.txt：每行「简<Tab>繁」，只收换了以后不一样的字（一对多取第一个）
- data/hant/phrases.txt：每行「简词<Tab>繁词」，只收游戏文字里出现过的词。和逐字换一样的词也要留着：
  最长匹配要靠它们分词（「战斗的」先认出「战斗」，才不会被「斗的」抢走）
- OVERRIDES 是本游戏自己的改正（OpenCC 的词放在水浒里会换错的，比如「孙二娘」不能写成「二孃」）
加 --check 时把游戏文字里词表和逐字换结果不同的地方都列出来（带上下文），方便检查有没有换错。
游戏文字改了（新剧本、新好汉）以后重跑一次，再跑 tools/make_fonts.py 重新生成字体。
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data" / "hant"
CHARS_TXT = ROOT / "art" / "fonts" / "chars.txt"
## 扫这些目录里的脚本和数据，找游戏里出现过的词
CORPUS_DIRS = [ROOT / "scripts", ROOT / "data"]
CORPUS_EXT = {".gd", ".tres", ".txt"}
## 本游戏的改正：词 → 繁体（会盖掉 OpenCC 的词；和逐字换一样的也照收，用来分词）
OVERRIDES = {
    # 白面郎君郑天寿：脸白，不是面粉的「麵」
    "白面": "白面",
    # 「娘」在台湾通行写法里就是「娘」，孙二娘、扈三娘、爹娘都不写「孃」
    "二娘": "二娘", "三娘": "三娘", "娘的": "娘的", "爹娘": "爹娘", "老娘": "老娘", "大娘": "大娘", "姑娘": "姑娘",
    # 「里」在这些地方是「裡面」的意思，不是「公里」「里正」
    "日里": "日裡", "本里": "本裡", "格里": "格裡", "卡里": "卡裡", "里人": "裡人", "下里": "下裡",
    # 「三星回合」不是「星迴」；「要是只有」不是「是隻」；「最长几秒」「高几级」的「几」是「幾」
    "星回": "星回", "是只": "是只", "长几": "長幾", "高几": "高幾",
    # 台湾通行「挨打」「朱紅」「朱筆」
    # 「冲击波」是「衝擊」（「一道冲」会先被认成「道沖」）；回血的「回复」是「回復」（「回覆」是答复）
    "道冲": "道衝", "冲击": "衝擊", "回复": "回復", "克制": "克制", "和克制": "和克制", "中游荡": "中遊蕩", "游荡": "遊蕩",
    # 人名、兵器：郁保四姓「郁」；白蜡杆枪的「杆」是「桿」
    "郁保四": "郁保四", "白蜡杆": "白蠟桿",
    "挨了": "挨了", "挨打": "挨打", "朱红": "朱紅", "朱笔": "朱筆",
}


def read_dict(path: Path) -> dict[str, str]:
    """OpenCC 字典：每行「键<Tab>值 [值…]」，取第一个值。"""
    out: dict[str, str] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        key, values = line.split("\t", 1)
        out[key] = values.split(" ")[0]
    return out


def corpus() -> str:
    parts = []
    for d in CORPUS_DIRS:
        for f in sorted(d.rglob("*")):
            if f.suffix in CORPUS_EXT and OUT not in f.parents:
                parts.append(f.read_text(encoding="utf-8", errors="ignore"))
    return "\n".join(parts)


def convert(s: str, chars: dict[str, str], phrases: dict[str, str], max_len: int) -> str:
    """和游戏里 Hant.convert 一样：从左往右，先找最长的词，找不到就逐字换。"""
    out = []
    i = 0
    while i < len(s):
        for n in range(min(max_len, len(s) - i), 1, -1):
            if s[i:i + n] in phrases:
                out.append(phrases[s[i:i + n]])
                i += n
                break
        else:
            out.append(chars.get(s[i], s[i]))
            i += 1
    return "".join(out)


def check(text: str, chars: dict[str, str], phrases: dict[str, str]) -> None:
    """列出词表起了作用（结果和逐字换不同）的每处，带前后几个字。"""
    max_len = max(len(k) for k in phrases)
    found: dict[str, set[str]] = {}
    for run in set(re.findall(r"[\u3400-\u9fff]{2,}", text)):
        a = convert(run, chars, phrases, max_len)
        b = "".join(chars.get(c, c) for c in run)
        for i, (x, y) in enumerate(zip(a, b)):
            if x != y:
                found.setdefault(run[i] + "→" + x, set()).add(a[max(0, i - 4):i + 5])
    for k in sorted(found):
        print(k, "　".join(sorted(found[k])[:6]))


def main() -> None:
    src = Path([a for a in sys.argv[1:] if not a.startswith("--")][0])
    st_chars = read_dict(src / "STCharacters.txt")
    st_phrases = read_dict(src / "STPhrases.txt")
    tw = read_dict(src / "TWVariants.txt")

    def tw_form(s: str) -> str:
        return "".join(tw.get(c, c) for c in s)

    def by_char(s: str) -> str:
        return tw_form("".join(st_chars.get(c, c) for c in s))

    # 台湾字形表里有、简繁表里没有的字（比如「着」两边都算规范字）也要换
    chars = {k: tw_form(st_chars.get(k, k)) for k in set(st_chars) | set(tw) if len(k) == 1}
    chars = {k: v for k, v in chars.items() if k != v}

    # 游戏文字里所有汉字连成的段，切出长度 2～最长词长 的全部片段，用来筛词表
    text = corpus()
    max_len = max(len(k) for k in st_phrases)
    seen: set[str] = set()
    for run in re.findall(r"[㐀-鿿]{2,}", text):
        for i in range(len(run)):
            for n in range(2, min(max_len, len(run) - i) + 1):
                seen.add(run[i:i + n])
    phrases = {k: tw_form(v) for k, v in st_phrases.items() if k in seen}
    phrases.update(OVERRIDES)

    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "chars.txt").write_text("".join(f"{k}\t{v}\n" for k, v in sorted(chars.items())), encoding="utf-8")
    (OUT / "phrases.txt").write_text("".join(f"{k}\t{v}\n" for k, v in sorted(phrases.items())), encoding="utf-8")
    if "--check" in sys.argv:
        check(text, chars, phrases)
    print(f"data/hant/chars.txt: {len(chars)} 字；data/hant/phrases.txt: {len(phrases)} 词")

    # 字体要收的字：原来的字 + 它们的繁体 + 词表里的繁体
    have = CHARS_TXT.read_text(encoding="utf-8")
    add = {chars.get(c, c) for c in have} | set("".join(phrases.values()))
    new = sorted(c for c in add if c not in have and c.strip())
    if new:
        CHARS_TXT.write_text(have.rstrip("\n") + "\n" + "".join(new) + "\n", encoding="utf-8")
    print(f"art/fonts/chars.txt: 补了 {len(new)} 个繁体字")


if __name__ == "__main__":
    main()
