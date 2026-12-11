#!/usr/bin/env python3
"""Regenerate data/palettes.json from Flamenco Shell's Commons/Palettes.qml.

The app reads the installed shell's palettes at runtime; this bundled copy is
the fallback for when the shell isn't installed.

  tools/sync-palettes.py [PATH/TO/Palettes.qml]
"""
import json
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
src = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("/usr/share/flamenco-shell/shell/Commons/Palettes.qml")
text = src.read_text()


def literal(name):
    m = re.search(r"property var " + name + r":\s*\(", text)
    if not m:
        sys.exit(f"{name} not found in {src}")
    i, depth = m.end() - 1, 0
    for j in range(i, len(text)):
        depth += {"(": 1, ")": -1}.get(text[j], 0)
        if depth == 0:
            body = text[i + 1:j]
            body = re.sub(r"//[^\n]*", "", body)
            body = re.sub(r"([A-Za-z_]\w*)\s*:", r'"\1":', body)
            body = re.sub(r",(\s*[}\]])", r"\1", body)
            return json.loads(body)
    sys.exit(f"unbalanced {name}")


out = {"labels": literal("labels"), "schemes": literal("schemes")}
(root / "data/palettes.json").write_text(json.dumps(out, indent=1) + "\n")
print(f"wrote {len(out['schemes'])} palettes")
