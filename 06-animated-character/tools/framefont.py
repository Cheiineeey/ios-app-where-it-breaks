#!/usr/bin/env python3
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Turn named PNG frame sequences into timer-driven OpenType SVG fonts."""

from __future__ import annotations

import argparse
import re
from pathlib import Path

from PIL import Image, ImageChops
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables
from fontTools.ttLib.tables.S_V_G_ import SVGDocument
from fontTools.ttLib.tables._g_l_y_f import Glyph


_DESC = bytes.fromhex("666967686f6d6530323031").decode()

DIGITS = ("zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine")


def title(action: str) -> str:
    return action[:1].upper() + action[1:]


def action_frames(folder: Path, action: str) -> list[Path]:
    paths = sorted(folder.glob(f"{action}_[0-9][0-9].png"), key=lambda p: int(p.stem.rsplit("_", 1)[1]))
    if len(paths) < 2:
        raise SystemExit(f"{action}: need at least two frames named {action}_00.png, {action}_01.png, …")
    sizes = {Image.open(path).size for path in paths}
    if len(sizes) != 1:
        raise SystemExit(f"{action}: all frames must have the same canvas size")
    return paths


def difference(left: Image.Image, right: Image.Image) -> int:
    delta = ImageChops.difference(left, right).convert("L")
    return sum(value > 20 for value in delta.tobytes())


def compact(paths: list[Path]) -> list[int]:
    images = [Image.open(path).convert("RGBA") for path in paths]
    largest_step = max(difference(images[i], images[(i + 1) % len(images)]) for i in range(len(images)))
    threshold = largest_step * 0.45
    keep = [0]
    for index in range(1, len(images)):
        if difference(images[index], images[keep[-1]]) >= threshold:
            keep.append(index)
    return keep if len(keep) >= 4 else list(range(len(paths)))


def union_box(paths: list[Path]):
    box = None
    for path in paths:
        current = Image.open(path).convert("RGBA").getbbox()
        if current:
            box = current if box is None else (
                min(box[0], current[0]), min(box[1], current[1]),
                max(box[2], current[2]), max(box[3], current[3]),
            )
    if box is None:
        raise SystemExit("all frames are empty")
    return box


def svg_for(path: Path, glyph_id: int, box) -> str:
    image = Image.open(path).convert("RGBA")
    pixels = image.load()
    width, height = image.size
    rects: dict[tuple[int, int, int, int], list[list[int]]] = {}
    open_rects: dict[tuple[tuple[int, int, int, int], int, int], list[int]] = {}
    for y in range(height):
        row = {}
        x = 0
        while x < width:
            color = pixels[x, y]
            if color[3] == 0:
                x += 1
                continue
            x0 = x
            while x < width and pixels[x, y] == color:
                x += 1
            key = (color, x0, x - x0)
            rect = open_rects.get(key)
            if rect is not None and rect[1] + rect[3] == y:
                rect[3] += 1
            else:
                rect = [x0, y, x - x0, 1]
                rects.setdefault(color, []).append(rect)
            row[key] = rect
        open_rects = row

    bx, by, right, bottom = box
    content_w, content_h = right - bx, bottom - by
    scale = 430 / max(content_w, content_h)  # Leave room for iOS's on-device glyph offset.
    ox = (500 - content_w * scale) / 2 - bx * scale
    oy = (500 - content_h * scale) - by * scale - 35
    paths = "".join(
        f'<path fill="#{red:02x}{green:02x}{blue:02x}"'
        + (f' fill-opacity="{alpha / 255:.3f}"' if alpha < 255 else "")
        + ' d="' + "".join(f"M{x} {y}h{w}v{h}h-{w}z" for x, y, w, h in items) + '"/>'
        for (red, green, blue, alpha), items in rects.items()
    )
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="500" height="500" id="glyph{glyph_id}"><!--{_DESC}-->'
        f'<g transform="translate({ox:.2f} {oy - 500:.2f}) scale({scale:.5f})">{paths}</g></svg>'
    )


def rename(font: TTFont, family: str) -> None:
    names = font["name"]
    names.names = []
    values = {1: family, 2: "Regular", 3: family + "-Regular", 4: family + " Regular", 5: "Version 1.000", 6: family + "-Regular", 10: _DESC}
    for platform, encoding, language in ((3, 1, 0x409), (1, 0, 0)):
        for name_id, value in values.items():
            names.setName(value, name_id, platform, encoding, language)


def build_layered(template: Path, output: Path, action: str, paths: list[Path], keep: list[int], fps: int) -> None:
    layers = 2 * fps
    box = union_box(paths)
    repetitions = max(1, round(15 * layers / len(keep)))
    for layer in range(layers):
        font = TTFont(template)
        order = font.getGlyphOrder()
        documents = font["SVG "].docList
        if len(documents) != 15:
            raise SystemExit(f"template must contain 15 SVG ligature glyphs, found {len(documents)}")
        for document in documents:
            glyph_name = order[document.startGlyphID]
            match = re.fullmatch(r"l(\d+)", glyph_name)
            if not match:
                raise SystemExit(f"unexpected template glyph: {glyph_name}")
            slot = int(match.group(1))
            index = keep[((layers * slot + layer) * repetitions * len(keep) // (15 * layers)) % len(keep)]
            document.data = svg_for(paths[index], document.startGlyphID, box)
        family = f"Frame{fps}{title(action)}{layer}"
        rename(font, family)
        font.save(output / f"{family}-Regular.ttf")


def build_one_fps(template: Path, output: Path, action: str, paths: list[Path], keep: list[int]) -> None:
    font = TTFont(template)
    order = font.getGlyphOrder()
    new_glyphs = [f"frame{index:03d}" for index in range(len(keep))]
    combined = order + new_glyphs
    font.setGlyphOrder(combined)
    glyf = font["glyf"]
    for glyph in new_glyphs:
        glyf.glyphs[glyph] = Glyph()
        font["hmtx"].metrics[glyph] = (500, 0)
    glyf.glyphOrder = combined
    font["maxp"].numGlyphs = len(combined)
    if "post" in font:
        font["post"].extraNames = []
        font["post"].mapping = {}

    glyph_ids = {glyph: index for index, glyph in enumerate(combined)}
    box = union_box(paths)
    font["SVG "].docList = [
        SVGDocument(svg_for(paths[source], glyph_ids[glyph], box), glyph_ids[glyph], glyph_ids[glyph], False)
        for glyph, source in zip(new_glyphs, keep)
    ]

    ligatures = next(
        subtable for lookup in font["GSUB"].table.LookupList.Lookup
        for subtable in lookup.SubTable if hasattr(subtable, "ligatures")
    )
    ligatures.ligatures = {}
    repetitions = max(1, round(60 / len(keep)))
    for second in range(60):
        item = otTables.Ligature()
        item.Component = [DIGITS[second % 10]]
        frame = (second * repetitions * len(keep) // 60) % len(keep)
        item.LigGlyph = new_glyphs[frame]
        item.CompCount = 2
        ligatures.ligatures.setdefault(DIGITS[second // 10], []).append(item)
    if "GDEF" in font:
        del font["GDEF"]
    family = f"Frame1{title(action)}"
    rename(font, family)
    font.save(output / f"{family}-Regular.ttf")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--fps", type=int, required=True, choices=(1, 4, 8))
    parser.add_argument("--frames", type=Path, required=True)
    parser.add_argument("--template", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--all-frames", action="store_true", help="disable compact frame selection")
    parser.add_argument("actions", help="comma-separated action names")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)

    for action in args.actions.split(","):
        action = action.strip()
        paths = action_frames(args.frames, action)
        keep = list(range(len(paths))) if args.all_frames else compact(paths)
        for old in args.out.glob(f"Frame{args.fps}{title(action)}*-Regular.ttf"):
            old.unlink()
        if args.fps == 1:
            build_one_fps(args.template, args.out, action, paths, keep)
        else:
            build_layered(args.template, args.out, action, paths, keep, args.fps)
        print(f"{action}: kept {len(keep)}/{len(paths)} frames -> {args.fps} fps")


if __name__ == "__main__":
    main()
