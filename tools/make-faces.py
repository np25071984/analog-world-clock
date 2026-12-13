#!/usr/bin/env python3
"""Make the light and dark clock images from Plasma's default clock image.

Plasma paints its clock image with the current Plasma theme's colours. These copies
have their colours fixed instead, so the widget can show a white or a dark clock
whatever the theme is. The colour classes are renamed so Plasma leaves them alone.

Source: plasma-desktoptheme, default/widgets/clock.svgz (LGPL-2.0-or-later).
Usage: tools/make-faces.py [path/to/clock.svgz]
"""
import gzip
import re
import sys
from pathlib import Path

SOURCE = Path(sys.argv[1] if len(sys.argv) > 1 else "/usr/share/plasma/desktoptheme/default/widgets/clock.svgz")
OUT = Path(__file__).resolve().parent.parent / "package" / "contents" / "images"

# Breeze Light and Breeze Dark colours for each class the clock image uses.
PALETTES = {
    "light": {
        "Text": "#232629", "Background": "#eff0f1", "Highlight": "#3daee6",
        "ViewText": "#232629", "ViewBackground": "#fcfcfc", "ViewHover": "#3daee6", "ViewFocus": "#3daee6",
        "ButtonText": "#232629", "ButtonBackground": "#eff0f1", "ButtonHover": "#3daee6", "ButtonFocus": "#3daee6",
    },
    "dark": {
        "Text": "#fcfcfc", "Background": "#2a2e32", "Highlight": "#3daee6",
        "ViewText": "#fcfcfc", "ViewBackground": "#1b1e20", "ViewHover": "#3daee6", "ViewFocus": "#3daee6",
        "ButtonText": "#fcfcfc", "ButtonBackground": "#31363b", "ButtonHover": "#3daee6", "ButtonFocus": "#3daee6",
    },
}

data = SOURCE.read_bytes()
svg = (gzip.decompress(data) if data[:2] == b"\x1f\x8b" else data).decode("utf-8")
OUT.mkdir(parents=True, exist_ok=True)

for name, palette in PALETTES.items():
    css = "\n".join(f"      .Fixed-{cls} {{ color:{color}; }}" for cls, color in palette.items())
    out = re.sub(r'(<style[^>]*?)id="current-color-scheme"([^>]*>).*?(</style>)',
                 lambda m: f'{m.group(1)}id="fixed-colors"{m.group(2)}\n{css}\n    {m.group(3)}',
                 svg, count=1, flags=re.S)
    out = out.replace("ColorScheme-", "Fixed-")
    notice = ("<!-- Based on Plasma's default clock image (plasma-desktoptheme, LGPL-2.0-or-later),\n"
              f"     with the {name} colours fixed by tools/make-faces.py. -->\n")
    out = re.sub(r"(<\?xml[^>]*\?>\s*)", lambda m: m.group(1) + notice, out, count=1)
    (OUT / f"clock-{name}.svg").write_text(out, encoding="utf-8")
    print(OUT / f"clock-{name}.svg")
