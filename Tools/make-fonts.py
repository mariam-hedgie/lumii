#!/usr/bin/env python3
"""Regenerate Lumii's static font cuts from the upstream variable fonts.

Lumii ships static instances rather than the variable fonts because SwiftUI's
`Font.custom(_:size:relativeTo:)` resolves a face by name and has no way to set
a variation axis. Instancing here, at development time, is what lets the axis
values Mariam chose actually reach the screen.

Nothing in this script runs in the app. Lumii makes no network call; the
downloads below happen on a developer's machine and the results are committed.

    python3 Tools/make-fonts.py

Requires `fonttools`. Sources are the upstream Google Fonts repository, both
faces under the SIL Open Font License, whose text is committed next to the
fonts in `Lumii/DesignSystem/Fonts/`.
"""

import os
import subprocess
import sys
import tempfile

from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools import subset

RAW = "https://github.com/google/fonts/raw/main/ofl"
SOURCES = {
    "Fraunces-VF.ttf": f"{RAW}/fraunces/Fraunces%5BSOFT%2CWONK%2Copsz%2Cwght%5D.ttf",
    "Nunito-VF.ttf": f"{RAW}/nunito/Nunito%5Bwght%5D.ttf",
}

# Latin, Latin Extended-A/B, combining marks, general punctuation, currency,
# the arrows and maths signs a UI reaches for, and the ligatures. Checked
# against every string literal under `Lumii/`: zero missing glyphs.
KEEP = (
    "U+0000-024F,U+0259,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0300-036F,"
    "U+1E00-1EFF,U+2000-206F,U+2070-209F,U+20A0-20CF,U+2100-2131,"
    "U+2190-21BB,U+2202,U+2212,U+2215,U+2026,U+2122,U+FB00-FB04,U+FEFF,U+FFFD"
)

# The wave 6 cuts. Two Fraunces optical sizes because that is what the `opsz`
# axis is for: 40pt display wants the delicate high-contrast cut, a 27pt title
# wants the sturdier one.
CUTS = [
    ("Fraunces-VF.ttf", {"opsz": 72, "wght": 500, "SOFT": 80, "WONK": 1},
     "LumiiFraunces-Display", "Lumii Fraunces Display", "Regular", 500),
    ("Fraunces-VF.ttf", {"opsz": 24, "wght": 600, "SOFT": 80, "WONK": 1},
     "LumiiFraunces-Title", "Lumii Fraunces Title", "Regular", 600),
    ("Nunito-VF.ttf", {"wght": 400}, "LumiiNunito-Regular", "Lumii Nunito", "Regular", 400),
    ("Nunito-VF.ttf", {"wght": 500}, "LumiiNunito-Medium", "Lumii Nunito", "Medium", 500),
    ("Nunito-VF.ttf", {"wght": 600}, "LumiiNunito-SemiBold", "Lumii Nunito", "SemiBold", 600),
]

DESTINATION = os.path.join(os.path.dirname(__file__), "..", "Lumii", "DesignSystem", "Fonts")


def cut(source_path, axes, postscript_name, family, style, weight_class, destination):
    font = TTFont(source_path)
    instancer.instantiateVariableFont(font, axes, inplace=True, updateFontNames=False)

    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.name_legacy = True
    options.name_languages = ["*"]
    options.notdef_outline = True
    options.recalc_bounds = True
    options.drop_tables = ["DSIG"]
    subsetter = subset.Subsetter(options=options)
    subsetter.populate(unicodes=subset.parse_unicodes(KEEP))
    subsetter.subset(font)

    # `LumiiFontRegistry` reads the PostScript name back off the registered
    # `CGFont` rather than trusting a constant, but a predictable name still
    # makes a font-book listing and a crash log legible.
    names = font["name"]
    names.names = [n for n in names.names if n.nameID not in (1, 2, 3, 4, 6, 16, 17, 21, 22, 25)]
    for identifier, value in (
        (1, family), (2, style), (3, f"{postscript_name};1.000"),
        (4, f"{family} {style}"), (6, postscript_name), (16, family), (17, style),
    ):
        names.setName(value, identifier, 3, 1, 0x409)
        names.setName(value, identifier, 1, 0, 0)
    font["OS/2"].usWeightClass = weight_class

    out = os.path.join(destination, f"{postscript_name}.ttf")
    font.save(out)
    print(f"{postscript_name:24s} {axes}  ->  {os.path.getsize(out) // 1024} KB")


def main():
    with tempfile.TemporaryDirectory() as work:
        for name, url in SOURCES.items():
            subprocess.run(["curl", "-sSL", "--fail", "-o", os.path.join(work, name), url], check=True)
        for source, axes, ps, family, style, weight in CUTS:
            cut(os.path.join(work, source), axes, ps, family, style, weight, DESTINATION)
    return 0


if __name__ == "__main__":
    sys.exit(main())
