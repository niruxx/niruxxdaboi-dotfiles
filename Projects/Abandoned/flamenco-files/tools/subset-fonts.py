#!/usr/bin/env python3
"""Build the fonts that are compiled into Flamenco Files (data/fonts/*.ttf).

Material Symbols Rounded is ~15 MB with its 3,000+ icons. This keeps only the
icons the app uses, found by scanning qml/ and src/ for every string that's also
an icon name (a few extra matches cost nothing), and writes data/icons.json
(name → codepoint), which FIcon uses to show them. Google Sans Flex and Google
Sans Code are cut down to Latin text. Variable axes (fill, weight, optical
size) are kept, so icons still animate between outlined and filled.

  tools/subset-fonts.py [FONT_DIR]

FONT_DIR holds the full fonts (MaterialSymbolsRounded.ttf, GoogleSansFlex.ttf,
GoogleSansCode.ttf). By default it's Flamenco Shell's assets/fonts. Needs
fontTools (pip install fonttools).

Run it again after using a new icon anywhere; at runtime a missing icon is
reported once as "flamenco-files: icon not in the bundled font: …".
"""
import json
import re
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

root = Path(__file__).resolve().parent.parent
candidates = [Path(sys.argv[1])] if len(sys.argv) > 1 else [
    Path("/usr/share/flamenco-shell/shell/assets/fonts"),
    Path.home() / "Documents/GitHub/flamenco-shell/shell/assets/fonts",
]
src = next((c for c in candidates if (c / "MaterialSymbolsRounded.ttf").exists()), None)
if not src:
    sys.exit("full fonts not found; pass the folder with MaterialSymbolsRounded.ttf")
out = root / "data/fonts"
out.mkdir(parents=True, exist_ok=True)


def ligatures(font):
    """icon name → glyph name, from the font's ligature lookups."""
    rev = {g: chr(c) for c, g in font.getBestCmap().items()}
    names = {}
    for lookup in font["GSUB"].table.LookupList.Lookup:
        for st in lookup.SubTable:
            if st.LookupType == 7:  # extension
                st = st.ExtSubTable
            if getattr(st, "LookupType", 0) != 4:
                continue
            for first, ligs in st.ligatures.items():
                for lig in ligs:
                    chars = [rev.get(g) for g in [first] + lig.Component]
                    if None not in chars:
                        names["".join(chars)] = lig.LigGlyph
    return names


# every string literal in the code that could be an icon name
used = set()
for f in list((root / "qml").rglob("*.qml")) + list((root / "src").glob("*.cpp")):
    used.update(re.findall(r'"([a-z0-9_]{2,40})"', f.read_text()))

icon_font = TTFont(src / "MaterialSymbolsRounded.ttf")
ligs = ligatures(icon_font)
by_glyph = {}
for cp, glyph in icon_font.getBestCmap().items():
    if cp >= 0xE000:  # the private-use codepoints, one per icon
        by_glyph.setdefault(glyph, cp)

icons = {}
for name in sorted(used & ligs.keys()):
    cp = by_glyph.get(ligs[name])
    if cp:
        icons[name] = cp
(root / "data/icons.json").write_text(json.dumps(icons, indent=0, sort_keys=True) + "\n")


def cut(name, unicodes, features, out_name, pin=None):
    """Keep `unicodes`; `pin` fixes variable axes the app never changes (smaller file)."""
    opts = subset.Options()
    opts.layout_features = features
    opts.name_IDs = ["*"]
    opts.name_languages = ["*"]
    opts.notdef_outline = True
    opts.glyph_names = False
    font = TTFont(src / name, lazy=False)
    sub = subset.Subsetter(opts)
    sub.populate(unicodes=unicodes)
    sub.subset(font)
    if pin:
        font = instancer.instantiateVariableFont(font, pin)
    font.save(out / out_name)
    return (out / out_name).stat().st_size


# the icons are reached by codepoint, so no ligature tables are needed
# FILL and wght animate (Theme.iconFill / iconWeight) and opsz follows the size; GRAD is unused
size = cut("MaterialSymbolsRounded.ttf", list(icons.values()), [], "MaterialSymbolsRounded.ttf", pin={"GRAD": 0})
print(f"Material Symbols: {len(icons)} icons, {size // 1024} KiB")

latin = list(range(0x20, 0x250)) + list(range(0x2000, 0x2070)) + list(range(0x20A0, 0x20C1)) \
    + list(range(0x2100, 0x2200)) + list(range(0x2190, 0x2200)) + [0x2212, 0x2318, 0x22EF, 0x2026, 0x25B8, 0x25BE, 0xFFFD]
features = ["kern", "liga", "calt", "ccmp", "locl", "mark", "mkmk", "tnum", "lnum", "case", "frac", "sups"]
# text only ever changes weight
pins = {"GoogleSansFlex.ttf": {"opsz": 18, "wdth": 100, "ROND": 0, "slnt": 0, "wght": (300, 900)}, "GoogleSansCode.ttf": None}
for name, pin in pins.items():
    print(f"{name}: {cut(name, latin, features, name, pin) // 1024} KiB")

for lic in ("MaterialSymbols-LICENSE.txt", "GoogleSansFlex-OFL.txt", "GoogleSansCode-OFL.txt"):
    if (src / lic).exists():
        (out / lic).write_bytes((src / lic).read_bytes())
