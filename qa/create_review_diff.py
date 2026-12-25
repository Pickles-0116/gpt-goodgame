from pathlib import Path
import difflib
import re

root = Path(__file__).resolve().parents[1]
raw = (root / "qa/pre-fix-package.txt").read_text(encoding="utf-8-sig")
parts = re.split(r"\nFILE: ([^\r\n]+)\r?\n", raw)
previous = {parts[i].strip(): parts[i+1] for i in range(1, len(parts)-1, 2)}
targets = ["game/scripts/main.gd", "game/scripts/game_state.gd", "game/scripts/hud.gd", "game/tests/regressions.gd"]
output = []
for path in targets:
    before = previous.get(path, "").splitlines(keepends=True)
    after = (root / path).read_text(encoding="utf-8").splitlines(keepends=True)
    output.extend(difflib.unified_diff(before, after, fromfile="before/"+path, tofile="after/"+path, n=5))
target = root / "qa/fix-diff.txt"
target.write_text("".join(output), encoding="utf-8")
print(str(target))
