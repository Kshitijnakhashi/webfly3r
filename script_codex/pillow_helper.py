import json
import os
import sys
from PIL import Image, ImageEnhance, ImageOps


def cmd_meta(path: str) -> None:
    with Image.open(path) as im:
        print(
            json.dumps(
                {
                    "width": im.width,
                    "height": im.height,
                    "format": im.format,
                    "mode": im.mode,
                }
            )
        )


def cmd_prepare(
    in_path: str,
    out_dir: str,
    scale: float,
    enhance: bool,
    tile_h: int,
    overlap: int,
) -> None:
    os.makedirs(out_dir, exist_ok=True)
    base = os.path.splitext(os.path.basename(in_path))[0]
    with Image.open(in_path) as im:
        im = ImageOps.exif_transpose(im)
        if im.mode not in ("RGB", "L"):
            im = im.convert("RGB")
        if scale > 0 and abs(scale - 1.0) > 1e-3:
            nw = max(1, int(round(im.width * scale)))
            nh = max(1, int(round(im.height * scale)))
            im = im.resize((nw, nh), Image.Resampling.LANCZOS)
        if enhance:
            im = ImageOps.autocontrast(im)
            im = ImageEnhance.Sharpness(im).enhance(1.6)

        outputs = []
        if tile_h > 0 and im.height > tile_h:
            y = 0
            idx = 1
            while y < im.height:
                y2 = min(im.height, y + tile_h)
                crop = im.crop((0, y, im.width, y2))
                out_path = os.path.join(out_dir, f"{base}_tile{idx:02d}.png")
                crop.save(out_path, format="PNG")
                outputs.append(
                    {
                        "path": out_path,
                        "width": crop.width,
                        "height": crop.height,
                        "top": y,
                        "bottom": y2,
                    }
                )
                if y2 >= im.height:
                    break
                y = max(y + 1, y2 - overlap)
                idx += 1
        else:
            out_path = os.path.join(out_dir, f"{base}_prepared.png")
            im.save(out_path, format="PNG")
            outputs.append(
                {
                    "path": out_path,
                    "width": im.width,
                    "height": im.height,
                    "top": 0,
                    "bottom": im.height,
                }
            )

    print(json.dumps(outputs))


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit("Usage: pillow_helper.py <meta|prepare> ...")
    cmd = sys.argv[1]
    if cmd == "meta":
        cmd_meta(sys.argv[2])
    elif cmd == "prepare":
        cmd_prepare(
            in_path=sys.argv[2],
            out_dir=sys.argv[3],
            scale=float(sys.argv[4]),
            enhance=sys.argv[5].lower() == "true",
            tile_h=int(sys.argv[6]),
            overlap=int(sys.argv[7]),
        )
    else:
        raise SystemExit(f"Unknown command: {cmd}")


if __name__ == "__main__":
    main()
