"""Recreate the external SceneTree probes for the HANA comparison. No game edits."""
import argparse
from pathlib import Path
import subprocess

BASE = "0c51d2462e243d7c224dc51cad5505b3d80d7829"
PROBE = "star_garden_claude_godot/tools/art/visual_probe.gd"


def generate(kind):
    # Use a single probe revision even for the earlier PCKs.
    script = subprocess.check_output(
        ["git", "show", f"{BASE}:{PROBE}"], cwd=Path(__file__).resolve().parent
    ).decode("utf8")

    def replace(before, after):
        nonlocal script
        if script.count(before) != 1:
            raise ValueError(before)
        script = script.replace(before, after)

    impact = kind == "impact"
    full = kind == "final"
    replace('for id in ["gold_dragon","guardian"]:await attack(id)',
            'pass' if impact else 'await attack("guardian")')
    replace('for id in ["red_dragon","gold_dragon","luna","zeke"]:await ultimate(id)',
            'for id in ["red_dragon","gold_dragon","star_boy","behemoth","zeke"]:await ultimate(id)'
            if impact else 'for id in ["red_dragon","gold_dragon"]:await ultimate(id)')
    replace('series(id+"_attack",[1,3,5,7,9,12,17,23])',
            'series(id+"_attack",range(1,45))' if full else 'series(id+"_attack",range(1,44,2))')
    moments = 'var moments=range(1,102,2)\n\tif id=="gold_dragon":moments=range(1,406,2)'
    if full:
        # The last even sample uses one tick from each inter-shot pause.
        replace('await wait_frames(55)', 'await wait_frames(54)')
        replace('await wait_frames(120)\n\nfunc series(', 'await wait_frames(119)\n\nfunc series(')
        moments = 'var moments=range(1,103)\n\tif id=="gold_dragon":moments=range(1,407)'
    if impact:
        replace('const DECK=["guardian","gold_dragon","red_dragon","luna","zeke"]',
                'const DECK=["star_boy","gold_dragon","red_dragon","behemoth","zeke"]')
        replace('for i in (52 if dense else ROAD.size()):', 'for i in (52 if dense else 7):')
        replace('if dense else ROAD[i]', 'if dense else 1394.+(i-3)*44.')
        replace('populate(id,false,17)', 'populate(id,false,7)')
        moments = ('var peak={"red_dragon":25,"gold_dragon":351,"star_boy":19,"behemoth":16,"zeke":38}[id]'
                   '\n\tvar moments=[peak-4,peak,peak+4,peak+9,peak+15,peak+22,peak+30,peak+38]'
                   '\n\tif id=="gold_dragon":moments=[7,103,219,301,315,321,325,329,333,337,341,343,345]+moments'
                   '\n\tif id=="red_dragon":moments=[4,9,13,15,17,19]+moments')
    replace('var moments=[5,13,19,24,31,43,58,76]\n\t'
            'if id=="gold_dragon":moments=[12,29,59,272,287,293,298,302,307,313,319,327,334,342,357,373,389]',
            moments)
    return script


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="New folder outside the repository")
    target = parser.parse_args().directory.resolve()
    if target.is_relative_to(Path(__file__).resolve().parents[3]):
        parser.error("Use an external path")
    target.mkdir(parents=True, exist_ok=False)
    for name in ("sequence", "final", "impact"):
        (target / f"{name}.gd").write_text(generate(name), encoding="utf-8", newline="\r\n")


if __name__ == "__main__":
    main()
