#!/usr/bin/env python3
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Draw the chapter's original pixel character frames. No downloaded artwork."""

from __future__ import annotations

import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw


SIZE = 96
FRAME_COUNT = 12
ACTIONS = ("idle", "happy", "sleep")
INK = (35, 33, 55, 255)
BODY = (116, 214, 203, 255)
SHADOW = (66, 168, 168, 255)
BLUSH = (255, 130, 154, 255)
SHINE = (255, 247, 209, 255)


def _jelly(action: str, frame: int) -> Image.Image:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    phase = 2 * math.pi * frame / FRAME_COUNT

    if action == "happy":
        jump = round(18 * max(0, math.sin(phase)))
        width, height = 54, 50 - round(5 * max(0, math.sin(phase)))
        x, y = 21, 31 - jump
    elif action == "sleep":
        jump = 0
        width, height = 60, 38 + round(3 * math.sin(phase))
        x, y = 18, 45 - round(2 * math.sin(phase))
    else:
        jump = 0
        width, height = 52 + round(4 * math.sin(phase)), 49 + round(6 * math.sin(phase))
        x, y = (SIZE - width) // 2, 32 - round(3 * math.sin(phase))

    # A dark outline and a smaller coloured body keep the sprite readable at island size.
    draw.rounded_rectangle((x, y, x + width, y + height), radius=15, fill=INK)
    draw.rounded_rectangle((x + 4, y + 4, x + width - 4, y + height - 5), radius=12, fill=BODY)
    draw.rectangle((x + 8, y + height - 12, x + width - 8, y + height - 5), fill=SHADOW)
    draw.rectangle((x + 12, y + 9, x + 20, y + 14), fill=SHINE)

    if action == "happy":
        draw.line((x + 3, y + 26, x - 9, y + 15), fill=INK, width=5)
        draw.line((x + width - 3, y + 26, x + width + 9, y + 15), fill=INK, width=5)
        draw.rectangle((x + 15, y + 21, x + 20, y + 26), fill=INK)
        draw.rectangle((x + width - 20, y + 21, x + width - 15, y + 26), fill=INK)
        draw.arc((x + 21, y + 22, x + width - 21, y + 38), 0, 180, fill=INK, width=4)
        draw.rectangle((x + 7, y + 30, x + 13, y + 34), fill=BLUSH)
        draw.rectangle((x + width - 13, y + 30, x + width - 7, y + 34), fill=BLUSH)
    elif action == "sleep":
        draw.line((x + 14, y + 22, x + 23, y + 22), fill=INK, width=3)
        draw.line((x + width - 23, y + 22, x + width - 14, y + 22), fill=INK, width=3)
        draw.rectangle((x + width // 2 - 2, y + 29, x + width // 2 + 3, y + 32), fill=INK)
        z = round(5 * (1 + math.sin(phase)))
        draw.line((70 + z, 25 - z, 80 + z, 25 - z, 70 + z, 36 - z, 80 + z, 36 - z), fill=(126, 104, 214, 255), width=3)
    else:
        blink = frame in (5, 6)
        if blink:
            draw.line((x + 15, y + 24, x + 22, y + 24), fill=INK, width=3)
            draw.line((x + width - 22, y + 24, x + width - 15, y + 24), fill=INK, width=3)
        else:
            draw.rectangle((x + 16, y + 21, x + 21, y + 27), fill=INK)
            draw.rectangle((x + width - 21, y + 21, x + width - 16, y + 27), fill=INK)
        draw.rectangle((x + width // 2 - 3, y + 31, x + width // 2 + 3, y + 34), fill=INK)

    # Feet are separate so the happy action visibly leaves the ground.
    foot_y = y + height - 2
    draw.rounded_rectangle((x + 9, foot_y, x + 23, foot_y + 7), radius=3, fill=INK)
    draw.rounded_rectangle((x + width - 23, foot_y, x + width - 9, foot_y + 7), radius=3, fill=INK)
    if action == "happy" and jump:
        draw.ellipse((32, 86, 64, 91), fill=(35, 33, 55, 55))
    return image


def _preview(frames: dict[str, list[Image.Image]], output: Path) -> None:
    tile_w, tile_h = 112, 118
    preview = Image.new("RGBA", (tile_w * 4, tile_h * 3), (247, 244, 236, 255))
    draw = ImageDraw.Draw(preview)
    for row, action in enumerate(ACTIONS):
        draw.text((8, row * tile_h + 6), action, fill=INK)
        for column, index in enumerate((0, 3, 6, 9)):
            x = column * tile_w + 8
            y = row * tile_h + 18
            preview.alpha_composite(frames[action][index], (x, y))
    preview.save(output)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1] / "frames")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)

    made: dict[str, list[Image.Image]] = {}
    for action in ACTIONS:
        for old in args.out.glob(f"{action}_[0-9][0-9].png"):
            old.unlink()
        made[action] = [_jelly(action, frame) for frame in range(FRAME_COUNT)]
        for frame, image in enumerate(made[action]):
            image.save(args.out / f"{action}_{frame:02d}.png")
        print(f"{action}: {FRAME_COUNT} frames")
    _preview(made, args.out / "preview.png")


if __name__ == "__main__":
    main()
