"""Materialize the 36-stage tester outside the checkout. Requires Python 3.10+."""
import argparse
from pathlib import Path
import shutil

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game"
EDITION = "claude_tester_36"


def render(destination):
    changes = {}

    def change(file, old, new):
        text = changes.get(file)
        if text is None:
            text = (GAME / file).read_text(encoding="utf-8")
        if text.count(old) != 1:
            raise ValueError(f"{file} changed. Check tester hook {old!r}")
        changes[file] = text.replace(old, new)

    def include(file, name):
        changes[file] += "\n" + (HERE / name).read_text(encoding="utf-8")

    change("project.godot", 'config/name="Star Garden Renewal"',
           'config/name="Star Garden Claude Tester"\nconfig/use_custom_user_dir=true\n'
           'config/custom_user_dir_name="StarGardenQA0102/tester"')
    change("project.godot", "Star Garden • Renewal", "Star Garden • TEST")
    change("project.godot", "별빛 정원 · 체험판", "별빛 정원 · 테스트 전용")
    change("export_presets.cfg", "../Windows/StarGarden.exe", "../Tester/StarGardenTest.exe")
    # Keep the APK installable beside the public edition. Use the original
    # tester application ID and a higher version code for in-place upgrades.
    change("export_presets.cfg", "local.stargarden.renewal36", "local.stargarden.claude36.tester")
    change("export_presets.cfg", 'package/name="별빛 정원 체험판"', 'package/name="별빛 정원 테스트"')
    change("export_presets.cfg", "StarGarden-unsigned.apk", "StarGardenTest-unsigned.apk")
    change("export_presets.cfg", "version/code=6", "version/code=7")
    change("export_presets.cfg", 'version/name="1.2.0"', 'version/name="1.2.0-test.2"')
    edition = "core/edition.gd"
    change(edition, "TESTER = false", "TESTER = true")
    change(edition, 'ID = "public"', f'ID = "{EDITION}"')
    change(edition, "체험판", "테스트 전용")
    change(edition, "astra.star-garden.public.v1", "astra.star-garden.claude-tester-36.v1")
    # Public stage compression, availability and rewards stay in force.
    change("profile/progress.gd", "func create_profile(", "func plain_profile(")
    include("profile/progress.gd", "defaults.gdinc")
    change("profile/validation.gd", "static func validate_profile(p) -> bool:",
           'static func validate_profile(p) -> bool:\n\tif not p is Dictionary or p.get("godotEdition")!=Edition.ID:return false')
    change("profile/migration.gd", 'p.has("godotEdition") and p.godotEdition!=Edition.ID',
           'p.get("godotEdition")!=Edition.ID')
    change("profile/journal.gd", 'path_join("GardenSave")', 'path_join("TesterSave")')
    change("profile/journal.gd", "if not _commit(next): return no(warning)\n\tchanged.emit(action,receipt)",
           'if not _commit(next,action=="lab" and args.get("op") in ["trial","return","reset"]): return no(warning)\n'
           '\tchanged.emit(action,receipt)')
    change("profile/actions.gd", '"tick":pass',
           '"lab":return laboratory(p,args.get("op",""),args.get("data",{}),now)\n\t\t"tick":pass')
    include("profile/actions.gd", "commands.gdinc")
    change("game.gd", 'const SHEETS={"study":Study',
           'const TestTools=preload("res://ui/test_tools.gd")\n'
           'const SHEETS={"laboratory":TestTools,"laboratory_confirm":TestTools,"study":Study')
    change("ui/settings.gd", "func play_tab():", '''func play_tab():
	if not app.store.broken and not app.store.conflict:
		choice_row("lab_tools","전투 실험" if app.run else "테스트 도구","별빛 · 골드 · 지정 소환" if app.run else "진행도 · 재화 · 신규 체험",show_sheet.bind("laboratory"),true,"settings")''')
    change("ui/shell.gd", 'show_sheet.bind("balances",{"key":key})', "lab_wallet")
    change("ui/shell.gd", 'var logo=click(bar,Rect2(edge-4,y-28,minf(214. if wide else 138.,left-edge-12.),56),"header",func():app.go("home"))\n\tlogo_mark(logo,Rect2(0,0,logo.size.x,56))',
           '''var space_=left-edge-7.
	var label="체험 종료" if p.trial else "테스트 도구"
	btn(bar,Rect2(edge-4,y-21,minf(151.,space_),42),"lab_tools",label if space_>=90 else "TEST",show_sheet.bind("laboratory",{"tab":"reset" if p.trial else "lab"}),"teal",17 if space_>=90 else 14)

func lab_wallet():
	var result=act("lab",{"op":"wallet"})
	if result.ok:
		refresh()
		note(result.message)''')
    # F8 remains reachable even while the introductory coach captures taps.
    change("game.gd", "if guide and guide.key_event(e):", '''if e.keycode==KEY_F8 and not store.broken and not store.conflict:
		if not stack and not run and base.page_id=="home":
			open("laboratory",{"tab":"reset" if store.value.trial else "lab"})
		elif top().page_id=="laboratory":
			close()
		get_viewport().set_input_as_handled()
		return
	if guide and guide.key_event(e):''')
    change("ui/mentor.gd", 'if sheet in ["splash","recovery"',
           'if sheet in ["laboratory","laboratory_confirm","splash","recovery"')
    changes["ui/test_tools.gd"] = (HERE / "test_tools.gd").read_text(encoding="utf-8")
    for name, content in changes.items():
        (destination / name).write_text(content, encoding="utf-8", newline="\n")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("directory", type=Path, help="New, isolated Godot project directory")
    args = cli.parse_args()
    dest = args.directory.resolve()
    if dest.is_relative_to(GAME.parents[1]) or GAME.is_relative_to(dest):
        cli.error("Choose a location outside the checkout")
    if dest.exists():
        cli.error("Choose a new directory")
    shutil.copytree(GAME, dest, ignore=shutil.ignore_patterns(
        ".godot", "override.cfg", "GardenSave", "TesterSave", "*.exe", "*.pck", "*.log"))
    render(dest)
    print(dest / "project.godot")


if __name__ == "__main__":
    main()
