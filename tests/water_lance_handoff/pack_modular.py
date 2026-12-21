from pathlib import Path
import argparse
import json
import subprocess

import numpy as np
from PIL import Image, ImageDraw

root = Path(__file__).parent
assets = root / "frames"
width, height = 500, 240
columns = 6
impact_box = (290, 57, 484, 240)


def decode(video, fps):
    result = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(video), "-vf",
         f"fps={fps},scale={width}:282,crop={width}:{height}:0:0", "-filter_threads", "1",
         "-c:v", "rawvideo", "-threads:v", "1", "-pix_fmt", "rgb24", "-f", "rawvideo", "-"],
        check=True, capture_output=True,
    )
    return np.frombuffer(result.stdout, np.uint8).reshape(-1, height, width, 3)


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def keyed(frame):
    rgb = frame.astype(np.float32)
    tl = np.median(rgb[:12, :20], axis=(0, 1))
    tr = np.median(rgb[:12, -20:], axis=(0, 1))
    bl = np.median(rgb[-12:, :20], axis=(0, 1))
    br = np.median(rgb[-12:, -20:], axis=(0, 1))
    x = np.linspace(0, 1, width, dtype=np.float32)[None, :, None]
    y = np.linspace(0, 1, height, dtype=np.float32)[:, None, None]
    matte = (tl * (1 - x) + tr * x) * (1 - y) + (bl * (1 - x) + br * x) * y
    distance = np.linalg.norm(rgb - matte, axis=2)
    alpha = smooth(20, 52, distance)
    color = np.clip((rgb - matte * (1 - alpha[:, :, None])) /
                    np.maximum(alpha[:, :, None], 0.05), 0, 255)
    color[alpha < 0.01] = 0
    return Image.fromarray(np.dstack((color, 255 * alpha)).astype(np.uint8), "RGBA")


def apply_alpha(image, mask):
    alpha = np.asarray(image.getchannel("A"), dtype=np.float32)
    result = image.copy()
    result.putalpha(Image.fromarray((alpha * mask).astype(np.uint8)))
    return result


def sheet(images, name):
    w, h = images[0].size
    rows = (len(images) + columns - 1) // columns
    atlas = Image.new("RGBA", (w * columns, h * rows))
    for i, image in enumerate(images):
        atlas.paste(image, (i % columns * w, i // columns * h))
    atlas.save(assets / f"{name}.png", compress_level=2)


def play_layers(frames, start):
    y, x = np.ogrid[:height, :width]
    # Keep the painted caster and traveling lance in the same original frames.
    # Leave the right-hand fish to the game engine and taper the recovered water.
    travel_mask = (1 - smooth(350, 365, x)) * (1 - smooth(228, 239, y))
    shaft = 1 - smooth(10, 23, np.abs(y - 182))
    splash_guard = smooth(313, 344, x) * (1 - shaft)
    cast = [apply_alpha(frame, travel_mask * (1 - smooth(start - 1, start + 3, i) * splash_guard))
            for i, frame in enumerate(frames)]

    left, top, right, bottom = impact_box
    iy, ix = np.ogrid[top:bottom, left:right]
    edge = smooth(left, 325, ix) * (1 - smooth(458, right - 1, ix)) \
        * smooth(top, 83, iy) * (1 - smooth(220, bottom - 1, iy))
    impacts = []
    for i, frame in enumerate(frames[start:], start=start):
        cy = 182.0 + smooth(62, 69, i) * 9.0
        fish = np.sqrt(((ix - 409.0) / 73.0) ** 2 + ((iy - cy) / 39.0) ** 2)
        fish_mask = smooth(0.73, 1.14, fish) * edge
        # The shaft is already present in the cast layer before this region.
        blend = np.where(iy < 161, 1.0, smooth(344, 363, ix))
        impacts.append(apply_alpha(frame.crop(impact_box), fish_mask *
                                   (blend + (1 - blend) * smooth(start + 9, start + 19, i))))
    return cast, impacts


def run(config_path, contacts):
    settings = json.loads(config_path.read_text())
    video = root / "source" / settings["source"]
    frames = decode(video, settings["source_fps"])[:settings["frame_count"]]
    assert len(frames) == settings["frame_count"]
    if contacts:
        preview = Image.new("RGB", (750, 294))
        for j, index in enumerate((0, 26, 35, 47, 60, 83)):
            frame = Image.fromarray(frames[index])
            frame.thumbnail((250, 120))
            x, y = j % 3 * 250, j // 3 * 147
            preview.paste(frame, (x, y))
            ImageDraw.Draw(preview).text((x + 5, y + 123), str(index), fill="white")
        preview.save(root / "source-contact.jpg")
        return

    assets.mkdir(exist_ok=True)
    cast, impact = play_layers([keyed(frame) for frame in frames], settings["impact_frame"])
    sheet(cast, "cast")
    sheet(impact, "impact")
    rest_full = cast[0].crop((0, 0, 244, height))
    box = rest_full.getchannel("A").point(lambda p: 255 if p > 54 else 0).getbbox()
    assert box
    rest_full.crop(box).save(assets / "rest.png")
    metadata = dict(settings, cast_size=cast[0].size, rest_origin=box[:2],
                    impact_size=impact[0].size, impact_origin=impact_box[:2],
                    impact_count=len(impact))
    (assets / "meta.json").write_text(json.dumps(metadata) + "\n")
    print(metadata)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--contacts", action="store_true")
    parser.add_argument("--config", type=Path, default=root / "config.json")
    args = parser.parse_args()
    run(args.config, args.contacts)
