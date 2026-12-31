"""화면마다 새기는 글자를 모아 game/content/glyphs.json을 만든다.

    python tools/glyphs.py wide=work/glyphs/wide1,work/glyphs/wide2 tall=work/glyphs/tall1

폴더마다 shots.gd의 glyphdump가 남긴 glyphs_<차례>_<묶음>.json이 있다. 한 번 켠 동안의 누적이므로
앞 화면에 없던 글자만 그 화면의 묶음에 넣는다. 묶음 이름이 같으면 폴더가 달라도 합친다.
"""
import glob, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def collect(folders):
    order, groups, known = [], {}, {}
    # 폴더끼리는 이어지지 않으므로 누적은 폴더마다 새로 센다. 이미 앞 묶음에 넣은 글자는 뺀다.
    steps = []
    for folder in folders:
        before = {}
        for path in sorted(glob.glob(os.path.join(ROOT, folder, "glyphs_*.json"))):
            label = re.sub(r"^glyphs_\d+_", "", os.path.basename(path)[:-5])
            now = json.load(open(path, encoding="utf8"))
            fresh = {}
            for key, sets in now.items():
                old = before.get(key, ["", "", "", ""])
                gain = ["".join(sorted(set(a) - set(b))) for a, b in zip(sets, old)]
                if any(gain):
                    fresh[key] = gain
            before = now
            steps.append((label, fresh))
    for label, _ in steps:
        if label not in order:
            order.append(label)
            groups[label] = {}
    for label in order:
        for name, fresh in steps:
            if name != label:
                continue
            for key, sets in fresh.items():
                bag = groups[label].setdefault(key, [set(), set(), set(), set()])
                done = known.setdefault(key, [set(), set(), set(), set()])
                for i in range(4):
                    gain = set(sets[i]) - done[i]
                    bag[i] |= gain
                    done[i] |= gain
    out = []
    for label in order:
        rows = []
        for key, bag in sorted(groups[label].items()):
            if not any(bag):
                continue
            family, weight, track, px, edge = key.split("/")
            rows.append([family, int(weight), int(track), int(px), int(edge), ["".join(sorted(s)) for s in bag]])
        out.append([label, rows])
    return out


def main():
    table = {}
    for arg in sys.argv[1:]:
        name, folders = arg.split("=")
        table[name] = collect(folders.split(","))
    path = os.path.join(ROOT, "game", "content", "glyphs.json")
    with open(path, "w", encoding="utf8", newline="\n") as f:
        json.dump(table, f, ensure_ascii=False, separators=(",", ":"))
    for name, groups in table.items():
        print(name, [(label, sum(len(s) for r in rows for s in r[5])) for label, rows in groups])
    print("%.0fKB" % (os.path.getsize(path) / 1024))


main()
