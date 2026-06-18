"""Convert SVG source files to PNG textures for Godot.

Scans ``assets/source/**/*.svg`` and writes PNG files to
``assets/textures/...`` at one or more resolutions (default 1x, 2x, 3x).

Usage:
    python tools/convert_svg.py
    python tools/convert_svg.py --only fruits
    python tools/convert_svg.py --only ui effects
    python tools/convert_svg.py --clean
    python tools/convert_svg.py --scale 2         # only render @2x

Dependencies (any one is enough):
    pip install resvg-py        # preferred — pure Rust, no native deps, ships Windows wheels
    pip install cairosvg        # needs libcairo installed system-wide
    pip install svglib reportlab  # last-resort fallback (limited CSS support)

The script auto-detects whichever backend is available.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import Iterable, Tuple

ROOT = Path(__file__).resolve().parent.parent
SOURCE_DIR = ROOT / "assets" / "source"
TEXTURE_DIR = ROOT / "assets" / "textures"

DEFAULT_SCALES = (1, 2, 3)

# Per-asset "design size" in px. Fruits are designed on a 100x100 viewBox and
# scaled to the in-game radius; UI assets use the full 540x960 game viewport.
DESIGN_SIZE: dict[str, Tuple[int, int]] = {
    "fruits": (100, 100),
    "ui": (540, 960),
    "effects": (128, 128),
}


def pick_backend() -> str:
    """Return the name of the rendering backend to use.

    Returns ``"resvg"`` if available, else ``"cairosvg"``, else ``"svglib"``.
    Exits with a helpful message if none is installed.
    """
    try:
        import resvg_py  # type: ignore[import-untyped]  # noqa: F401

        return "resvg"
    except ImportError:
        pass

    try:
        import cairosvg  # type: ignore[import-untyped]  # noqa: F401

        return "cairosvg"
    except ImportError:
        pass

    try:
        import svglib  # type: ignore[import-untyped]  # noqa: F401
        from reportlab.graphics import renderPM  # type: ignore[import-untyped]  # noqa: F401

        return "svglib"
    except ImportError:
        pass

    sys.stderr.write(
        "Error: no SVG rendering backend found.\n"
        "Install one of:\n"
        "  pip install resvg-py        (recommended — pure-Rust, ships Windows wheels)\n"
        "  pip install cairosvg        (needs libcairo installed system-wide)\n"
        "  pip install svglib reportlab\n"
    )
    sys.exit(1)


def parse_viewbox(svg_path: Path) -> Tuple[int, int] | None:
    """Extract width/height from an SVG file.

    Returns ``(width, height)`` in user units, or ``None`` if parsing fails.
    """
    import re

    text = svg_path.read_text(encoding="utf-8")
    # Prefer explicit width/height attributes
    m = re.search(r'\bwidth=["\']([\d.]+)(?:px)?["\']', text)
    n = re.search(r'\bheight=["\']([\d.]+)(?:px)?["\']', text)
    if m and n:
        try:
            return int(float(m.group(1))), int(float(n.group(1)))
        except ValueError:
            pass
    # Fall back to viewBox
    vb = re.search(r'\bviewBox=["\']([-\d.\s]+)["\']', text)
    if vb:
        parts = vb.group(1).split()
        if len(parts) == 4:
            try:
                _x, _y, w, h = parts
                return int(float(w)), int(float(h))
            except ValueError:
                return None
    return None


def resolve_design_size(svg_path: Path) -> Tuple[int, int]:
    """Return (width, height) we should render the SVG at *before* scale.

    First tries the explicit width/height attributes, then viewBox.
    Falls back to the per-category default if all parsing fails.
    """
    parsed = parse_viewbox(svg_path)
    if parsed:
        return parsed
    # category default (e.g. assets/source/fruits/cherry.svg → "fruits")
    category = svg_path.parent.name
    return DESIGN_SIZE.get(category, (256, 256))


def render_cairosvg(svg_path: Path, out_path: Path, width: int, height: int) -> None:
    import cairosvg  # type: ignore[import-untyped]

    out_path.parent.mkdir(parents=True, exist_ok=True)
    cairosvg.svg2png(
        url=str(svg_path),
        write_to=str(out_path),
        output_width=width,
        output_height=height,
    )


def render_resvg(svg_path: Path, out_path: Path, width: int, height: int) -> None:
    """Render via resvg-py. width/height are used to set the output bitmap size.

    resvg handles CSS gradients, patterns, and clip paths natively — the
    richest renderer of the three backends.
    """
    import resvg_py  # type: ignore[import-untyped]

    out_path.parent.mkdir(parents=True, exist_ok=True)
    svg_bytes = svg_path.read_bytes()
    # resvg returns a PNG bytes buffer; we write it directly.
    png_bytes = resvg_py.svg_to_bytes(
        svg_string=svg_bytes.decode("utf-8"),
        width=width,
        height=height,
    )
    out_path.write_bytes(bytes(png_bytes))


def render_svglib(svg_path: Path, out_path: Path, width: int, height: int) -> None:
    from reportlab.graphics import renderPM  # type: ignore[import-untyped]
    from svglib.svglib import svg2rlg  # type: ignore[import-untyped]

    out_path.parent.mkdir(parents=True, exist_ok=True)
    drawing = svg2rlg(str(svg_path))
    if drawing is None:
        raise RuntimeError(f"svglib could not parse {svg_path}")

    sx = width / max(drawing.width, 1)
    sy = height / max(drawing.height, 1)
    drawing.scale(sx, sy)
    drawing.width = width
    drawing.height = height
    renderPM.drawToFile(drawing, str(out_path), fmt="PNG")


def is_up_to_date(src: Path, dst: Path) -> bool:
    return dst.exists() and dst.stat().st_mtime >= src.stat().st_mtime


def convert_one(
    svg_path: Path,
    scales: Iterable[int],
    backend: str,
    overwrite: bool = False,
) -> list[Path]:
    """Convert a single SVG to PNGs at the requested scales.

    Returns the list of PNG paths actually written.
    """
    base_w, base_h = resolve_design_size(svg_path)
    rel = svg_path.relative_to(SOURCE_DIR).with_suffix("")
    out_dir = TEXTURE_DIR / rel.parent
    written: list[Path] = []
    for scale in scales:
        out_path = out_dir / f"{rel.stem}@{scale}x.png"
        if not overwrite and is_up_to_date(svg_path, out_path):
            continue
        width = max(1, int(base_w * scale))
        height = max(1, int(base_h * scale))
        if backend == "resvg":
            render_resvg(svg_path, out_path, width, height)
        elif backend == "cairosvg":
            render_cairosvg(svg_path, out_path, width, height)
        else:
            render_svglib(svg_path, out_path, width, height)
        written.append(out_path)
    return written


def discover_svgs(only: list[str] | None) -> list[Path]:
    """Find all SVG files under SOURCE_DIR, optionally filtered by subdir."""
    if not SOURCE_DIR.exists():
        sys.stderr.write(f"Source dir not found: {SOURCE_DIR}\n")
        return []
    if only:
        files: list[Path] = []
        for sub in only:
            sub_dir = SOURCE_DIR / sub
            if not sub_dir.exists():
                sys.stderr.write(f"Warning: source category '{sub}' not found\n")
                continue
            files.extend(sorted(sub_dir.rglob("*.svg")))
        return files
    return sorted(SOURCE_DIR.rglob("*.svg"))


def clean_textures() -> int:
    if not TEXTURE_DIR.exists():
        return 0
    count = 0
    for p in TEXTURE_DIR.rglob("*.png"):
        p.unlink()
        count += 1
    return count


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument(
        "--only",
        nargs="+",
        metavar="CATEGORY",
        help="Limit conversion to specific subdirs under assets/source (e.g. fruits ui effects).",
    )
    parser.add_argument(
        "--scale",
        nargs="+",
        type=int,
        default=list(DEFAULT_SCALES),
        help="Render scales (default: 1 2 3). E.g. --scale 2 to render only @2x.",
    )
    parser.add_argument(
        "--clean",
        action="store_true",
        help="Remove every PNG under assets/textures before converting.",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Re-render PNGs even if mtime shows they are up to date.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    backend = pick_backend()

    if args.clean:
        removed = clean_textures()
        print(f"[clean] removed {removed} PNG files")

    svg_files = discover_svgs(args.only)
    if not svg_files:
        print("No SVG files found.")
        return 0

    total_written = 0
    total_skipped = 0
    failed: list[tuple[Path, str]] = []

    for svg in svg_files:
        try:
            written = convert_one(svg, args.scale, backend, overwrite=args.force)
            rel = svg.relative_to(SOURCE_DIR)
            if written:
                print(f"[ok]   {rel} -> {len(written)} PNG(s)")
                total_written += len(written)
            else:
                total_skipped += 1
        except Exception as exc:  # noqa: BLE001 - report all errors
            failed.append((svg, str(exc)))
            print(f"[FAIL] {svg.relative_to(SOURCE_DIR)}: {exc}", file=sys.stderr)

    print(
        f"\nDone. backend={backend} written={total_written} "
        f"skipped={total_skipped} failed={len(failed)}"
    )
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
