"""把东京、渭州的城墙换成灰砖高墙（地形 M）、城门换成正面城门楼。

    python3 tools/city_walls.py    # 在项目根目录跑；改过了再跑就什么也不做

world_gen.gd 重新生成以后要再跑一遍（东京先跑 tools/dongjing_city.gd）。
"""
import re
from pathlib import Path

SCENES = Path("data/scenes")
WALKABLE = ".,_"


def gate_road(rows, wall_y, outside):
    """门洞三格铺石板，门外的土路跟门洞一样宽。outside：城外在墙的下面 1 还是上面 -1。"""
    for x in (54, 55, 56):
        rows[wall_y][x] = "_"
    for d in range(1, 7):
        row = rows[wall_y + outside * d]
        for x in (54, 55, 56):
            if row[x] == ".":
                row[x] = ","


def dongjing(rows):
    left, right, top, bottom = 28, 83, 24, 55
    for x in range(left, right + 1):
        for y in (top, bottom):
            if rows[y][x] == "#":
                rows[y][x] = "M"
    for y in range(top, bottom + 1):
        rows[y][left] = rows[y][right] = "M"
    # 东西便门：正对横街的三格；下面两格被抬高的矮墩挡着，不让走
    for x in (left, right):
        for y in (32, 33, 34):
            rows[y][x] = "_"
        for y in (35, 36):
            rows[y][x] = "h"
        # 敌楼墩台、矮墩比墙宽，两边各占一格
        for y in (31, 35, 36):
            for nx in (x - 1, x + 1):
                if rows[y][nx] in WALKABLE:
                    rows[y][nx] = "h"
    for y in (32, 33, 34):
        for x in (84, 85):
            if rows[y][x] == ".":
                rows[y][x] = ","
    # 石狮子从城里（被门楼挡住）挪到城门外两边
    for x in (52, 58):
        rows[52][x] = "_"
        rows[bottom + 1][x] = "h"
    gate_road(rows, bottom, 1)


def weizhou(rows):
    y = 32
    for x in range(len(rows[y])):
        if rows[y][x] == "#":
            rows[y][x] = "M"
    for x in list(range(49, 54)) + list(range(57, 62)):
        rows[y][x] = "M"
    gate_road(rows, y, -1)


def add_props(text, items):
    """加几个建筑图：[(图路径, 格子, 偏移)]。"""
    script = re.search(r'path="res://scripts/data/prop_data.gd" id="([^"]+)"', text).group(1)
    ext, sub, refs = "", "", ""
    for i, (path, cell, offset) in enumerate(items):
        tid = "citygate_%d" % i
        for j, other in enumerate(items[:i]):
            if other[0] == path:
                tid = "citygate_%d" % j
        if 'id="%s"' % tid not in ext:
            ext += '[ext_resource type="Texture2D" path="%s" id="%s"]\n' % (path, tid)
        sub += '[sub_resource type="Resource" id="Resource_citygate_%d"]\nscript = ExtResource("%s")\ntexture = ExtResource("%s")\ncell = Vector2i(%d, %d)\noffset = Vector2(%d, %d)\n\n' % (i, script, tid, *cell, *offset)
        refs += ', SubResource("Resource_citygate_%d")' % i
    first = text.index("[sub_resource")
    text = text[:first].rstrip("\n") + "\n" + ext + "\n" + text[first:]
    text = text.replace("[resource]\n", sub + "[resource]\n", 1)
    return re.sub(r'(\nprops = Array\[[^\]]*\]\(\[.*?)\]\)', lambda m: m.group(1) + refs + "])", text, count=1)


def main():
    for name, change in (("dongjing_street.tres", dongjing), ("weizhou.tres", weizhou)):
        path = SCENES / name
        text = path.read_text()
        if "city_gate.png" in text:
            print(name, "已经改过了")
            continue
        found = re.search(r'layout = "([^"]*)"', text)
        rows = [list(r) for r in found.group(1).split("\n")]
        change(rows)
        text = text[:found.start(1)] + "\n".join("".join(r) for r in rows) + text[found.end(1):]
        # 图换了名字，uid 也不要了
        text = re.sub(r'(<?)( uid="[^"]*")?( path="res://art/pixel/buildings/)cheng_men\.png"', r'\1\3city_gate.png"', text)
        if name.startswith("dongjing"):
            text = text.replace("cell = Vector2i(55, 55)\noffset = Vector2(0, 24)", "cell = Vector2i(55, 55)", 1)
            for x in (52, 58):
                text = text.replace("cell = Vector2i(%d, 51)" % x, "cell = Vector2i(%d, 56)" % x, 1)
            gate = "res://art/pixel/buildings/city_side_gate.png"
            pier = "res://art/pixel/props/city_pier.png"
            text = add_props(text, [(gate, (28, 31), (0, 4)), (gate, (83, 31), (0, 4)), (pier, (28, 38), (0, 2)), (pier, (83, 38), (0, 2))])
        else:
            # 宝箱原来在门楼背后，看不见，往西挪几格
            text = text.replace("cell = Vector2i(50, 27)", "cell = Vector2i(46, 27)", 1)
            # 城门背后的马贼出生点挪开，不然从门楼后面突然冲出来
            text = text.replace("Vector2i(55, 25), Vector2i(38, 23)", "Vector2i(64, 25), Vector2i(38, 23)", 1)
        path.write_text(text)
        print(name, "改好了")


if __name__ == "__main__":
    main()
