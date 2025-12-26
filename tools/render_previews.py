#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Render PDF pages to PNG previews for Cursor/Browser environments that can't display PDFs.

Usage:
  python tools/render_previews.py --pdf build/main_print.pdf --out build/preview_print_p{page:03d}.png --dpi 120 --max-pages 24 --tail-pages 6
"""

from __future__ import annotations

import argparse
from pathlib import Path


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser()
    p.add_argument("--pdf", required=True, help="Input PDF path")
    p.add_argument(
        "--out",
        required=True,
        help="Output pattern, e.g. build/preview_print_p{page:03d}.png (page is 1-based)",
    )
    p.add_argument("--dpi", type=int, default=120)
    p.add_argument("--max-pages", type=int, default=24, help="Render first N pages (or all if fewer)")
    p.add_argument("--tail-pages", type=int, default=6, help="Also render last N pages")
    p.add_argument("--force", action="store_true", help="Overwrite existing PNGs")
    return p.parse_args()


def main() -> int:
    args = parse_args()
    pdf_path = Path(args.pdf)
    out_pat = args.out

    if not pdf_path.exists():
        raise FileNotFoundError(f"PDF not found: {pdf_path}")

    try:
        import fitz  # PyMuPDF
    except Exception as e:
        raise RuntimeError("PyMuPDF (fitz) is required. Install with: pip install pymupdf") from e

    doc = fitz.open(str(pdf_path))
    n = doc.page_count
    if n <= 0:
        raise RuntimeError(f"PDF has 0 pages: {pdf_path}")

    first = list(range(0, min(args.max_pages, n)))
    tail = []
    if args.tail_pages > 0:
        start = max(0, n - args.tail_pages)
        tail = list(range(start, n))

    pages = sorted(set(first + tail))

    wrote = 0
    for idx0 in pages:
        page_no = idx0 + 1  # 1-based
        out_path = Path(out_pat.format(page=page_no))
        # Safety: ensure we have an extension PyMuPDF can recognize.
        if out_path.suffix == "":
            out_path = out_path.with_suffix(".png")
        out_path.parent.mkdir(parents=True, exist_ok=True)

        if out_path.exists() and not args.force:
            continue

        pix = doc.load_page(idx0).get_pixmap(dpi=args.dpi, alpha=False)
        pix.save(str(out_path))
        wrote += 1

    print(f"render_previews: pdf={pdf_path} pages={n} wrote={wrote}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())


