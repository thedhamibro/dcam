#!/usr/bin/env python3
"""Shrinks the bundled fonts in a copy of the UI: slim-fonts.py <ui folder>

dux-qml-common ships 23 MB of fonts for every Dux app. This keeps the icons that the UI names somewhere,
one text font in the weights it uses, and drops the rest. New icons are picked up from the code.
"""

import re
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

WEIGHTS = [500, 600, 700]
UNUSED = {"firaCodeFont": "nerd-fonts", "dmSerifDisplayFont": "dm-serif-display", "notableFont": "notable", "gochiHandFont": "gochi-hand"}


def slim_icons(path, words):
    font = TTFont(path)
    letter = {glyph: chr(code) for code, glyph in font.getBestCmap().items() if code < 128}
    kept = set()
    for lookup in font["GSUB"].table.LookupList.Lookup:
        for table in lookup.SubTable:
            table = getattr(table, "ExtSubTable", table)
            if table.LookupType != 4:
                continue
            for first, ligatures in list(table.ligatures.items()):
                wanted = []
                for ligature in ligatures:
                    name = "".join(letter.get(glyph, "?") for glyph in [first, *ligature.Component])
                    if name in words:
                        wanted.append(ligature)
                        kept.add(name)
                if wanted:
                    table.ligatures[first] = wanted
                else:
                    del table.ligatures[first]
    options = subset.Options(layout_features=["*"], notdef_outline=True, name_IDs=["*"])
    subsetter = subset.Subsetter(options)
    subsetter.populate(text="abcdefghijklmnopqrstuvwxyz0123456789_")
    subsetter.subset(font)
    font.save(path)
    return kept


def main():
    ui = Path(sys.argv[1])
    fonts = ui / "DCommon/assets/fonts"
    before = sum(f.stat().st_size for f in fonts.rglob("*.ttf"))

    words = set()
    for file in [*ui.rglob("*.qml"), *ui.rglob("*.js")]:
        words.update(re.findall(r"""["'`]([a-z0-9_]+)["'`]""", file.read_text()))
    kept = slim_icons(next((fonts / "material-design-icons").rglob("*.ttf")), words)
    if not {"close", "photo_camera", "videocam", "tune"} <= kept:
        sys.exit("slim-fonts: basic icons are missing, the icon font has changed")

    sans = fonts / "google-sans-flex"
    regular = TTFont(sans / "GoogleSansFlex.ttf")
    instancer.instantiateVariableFont(regular, {axis.axisTag: axis.defaultValue for axis in regular["fvar"].axes}, inplace=True)
    regular.save(sans / "GoogleSansFlex.ttf")
    for file in sans.glob("GoogleSansFlex-*.ttf"):
        if int(file.stem.split("-")[1]) not in WEIGHTS:
            file.unlink()

    loader = ui / "DCommon/Common/Fonts.qml"
    code = loader.read_text()
    code, changed = re.subn(r"model: \[100,[^\]]*\]", f"model: {WEIGHTS}", code)
    for loader_id, folder in UNUSED.items():
        code, removed = re.subn(r"    FontLoader \{\n        id: " + loader_id + r"\n[^}]*\}\n\n?", "", code)
        code = code.replace(loader_id + ".name || ", "")
        changed += removed
        for file in (fonts / folder).iterdir():
            file.unlink()
        (fonts / folder).rmdir()
    if changed != 1 + len(UNUSED):
        sys.exit("slim-fonts: Fonts.qml has changed, update this script")
    code = code.replace('"Fira Code"', '"monospace"').replace("[display, notable, gochiHand]", "[]")
    loader.write_text(code)

    after = sum(f.stat().st_size for f in fonts.rglob("*.ttf"))
    print(f"fonts: {before / 1e6:.1f} MB to {after / 1e6:.1f} MB, {len(kept)} icons")


main()
