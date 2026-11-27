#!/usr/bin/env python3
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Offline structural and size checks for the generated example fonts."""

from __future__ import annotations

import argparse
import re
from collections import defaultdict
from pathlib import Path

from fontTools.ttLib import TTFont


EXPECTED_ACTIONS = ("Idle", "Happy", "Sleep")
EXPECTED_LAYERS = {1: 1, 4: 8, 8: 16}
SAFE_FOUR_FPS_BYTES = 2 * 1024 * 1024
PATTERN = re.compile(r"Frame(1|4|8)(Idle|Happy|Sleep)(\d*)-Regular\.ttf$")


def postscript_name(font: TTFont) -> str | None:
    for record in font["name"].names:
        if record.nameID == 6:
            return record.toUnicode()
    return None


def ligature_stats(font: TTFont) -> tuple[int, set[str]]:
    items = [
        ligature
        for lookup in font["GSUB"].table.LookupList.Lookup
        for subtable in lookup.SubTable
        for ligatures in getattr(subtable, "ligatures", {}).values()
        for ligature in ligatures
    ]
    return len(items), {item.LigGlyph for item in items}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--fonts", type=Path, default=Path(__file__).resolve().parents[1] / "fonts")
    parser.add_argument("--third-party", type=Path, default=Path(__file__).resolve().parents[1] / "third_party/WidgetAnimation")
    args = parser.parse_args()

    errors: list[str] = []
    groups: dict[tuple[int, str], list[tuple[int, Path]]] = defaultdict(list)
    for path in sorted(args.fonts.glob("*.ttf")):
        match = PATTERN.fullmatch(path.name)
        if not match:
            errors.append(f"unexpected font name: {path.name}")
            continue
        fps, action, layer_text = int(match.group(1)), match.group(2), match.group(3)
        layer = int(layer_text) if layer_text else 0
        groups[(fps, action)].append((layer, path))
        font = TTFont(path)
        if "SVG " not in font or not font["SVG "].docList:
            errors.append(f"{path.name}: missing SVG table")
        rules, targets = ligature_stats(font)
        if rules != 60:
            errors.append(f"{path.name}: {rules} second-pair ligature rules, expected 60")
        expected_targets = len(font["SVG "].docList)
        if len(targets) != expected_targets:
            errors.append(f"{path.name}: {len(targets)} ligature glyphs, expected {expected_targets}")
        if fps != 1 and len(targets) != 15:
            errors.append(f"{path.name}: layered font must have 15 ligature glyphs")
        if postscript_name(font) != path.stem:
            errors.append(f"{path.name}: filename and PostScript name differ")

    for fps, layer_count in EXPECTED_LAYERS.items():
        for action in EXPECTED_ACTIONS:
            files = groups.get((fps, action), [])
            expected = list(range(layer_count))
            actual = sorted(layer for layer, _ in files)
            if actual != expected:
                errors.append(f"{fps}fps {action}: layers {actual}, expected {expected}")
                continue
            size = sum(path.stat().st_size for _, path in files)
            print(f"{fps}fps {action.lower():5}: {len(files):2} fonts, {size / 1024:.1f} KiB")

    totals = {
        fps: sum(path.stat().st_size for (group_fps, _), files in groups.items() if group_fps == fps for _, path in files)
        for fps in EXPECTED_LAYERS
    }
    for fps, size in totals.items():
        print(f"{fps}fps all actions: {size / 1024:.1f} KiB")
    four_fps_total = totals[4]
    if four_fps_total >= SAFE_FOUR_FPS_BYTES:
        errors.append("4fps fonts exceed 2 MiB; that leaves too little room below the observed ~2.5 MB Live Activity archive limit")

    blink = args.third_party / "Blink-Regular.otf"
    if not blink.exists():
        errors.append("missing third_party/WidgetAnimation/Blink-Regular.otf")
    else:
        font = TTFont(blink)
        if postscript_name(font) != "Blink-Regular":
            errors.append("Blink-Regular.otf: PostScript name is not Blink-Regular")

    if errors:
        raise SystemExit("\n".join(f"ERROR: {error}" for error in errors))
    print("OK: SVG tables, ligatures, names, layer counts, and size budget")


if __name__ == "__main__":
    main()
