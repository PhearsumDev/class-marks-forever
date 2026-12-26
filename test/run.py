"""Runs every check: python3 test/run.py   (needs: pip install lupa)

-v lists each check. The Lua dialect is LuaJIT's 5.1, the closest to the game's.
"""
import pathlib, sys
from lupa import luajit21 as lua
ROOT = pathlib.Path(__file__).resolve().parent.parent
ADDON = ROOT / "ClassMarks"
FILES = [l.strip() for l in (ADDON / "ClassMarks.toc").read_text(encoding="utf-8").splitlines() if l.strip().endswith(".lua")]
GAME = (ROOT / "test/game.lua").read_text(encoding="utf-8")
failed = passed = 0
for suite in ("settings", "options", "healers"):
    L = lua.LuaRuntime(unpack_returned_tuples=True)
    src = GAME + "\n" + (ROOT / f"test/{suite}.lua").read_text(encoding="utf-8") + '\nreturn table.concat(out, "\\n")'
    run = L.eval("function(src, name, ...) local a = { ... } local f, e = loadstring(src, name) if not f then return false, e end return xpcall(function() return f(unpack(a)) end, debug.traceback) end")
    ok, result = run(src, "=" + suite, str(ADDON), ";".join(FILES), L.table())
    if ok:
        passed += result.count("ok   ")
        print(f"{suite}: ok")
        if "-v" in sys.argv: print(result)
    else:
        failed += 1
        print(f"{suite}: FAILED\n{result}")
# the version is the same everywhere
toc = (ADDON / "ClassMarks.toc").read_text(encoding="utf-8").split("## Version: ")[1].split()[0]
if f'CM.VERSION = "{toc}"' not in (ADDON / "ClassMarks.lua").read_text(encoding="utf-8") or f"## {toc}\n" not in (ROOT / "CHANGELOG.md").read_text(encoding="utf-8"):
    failed += 1
    print(f"version: ClassMarks.lua or CHANGELOG.md doesn't match {toc}")
print(f"{passed} checks passed" + (f", {failed} failed" if failed else ""))
sys.exit(1 if failed else 0)
