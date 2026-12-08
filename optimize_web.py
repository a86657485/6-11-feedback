#!/usr/bin/env python3
"""为 Godot Web 导出包生成 gzip 预压缩副本（.gz），配合 serve_lan.py 的 Content-Encoding。

用法：python optimize_web.py [--force]
重复运行会跳过未变化的文件（比较 mtime）。
"""
from __future__ import annotations

import gzip
import sys
import time
from pathlib import Path

WEB = Path(__file__).resolve().parent / "godot" / "export" / "web"
TARGETS = ["index.wasm", "index.pck", "index.js"]


def main() -> None:
    force = "--force" in sys.argv
    total_raw = total_gz = 0
    for name in TARGETS:
        src = WEB / name
        if not src.is_file():
            print("skip missing", name)
            continue
        dst = WEB / (name + ".gz")
        if dst.is_file() and not force and dst.stat().st_mtime >= src.stat().st_mtime:
            raw, gz = src.stat().st_size, dst.stat().st_size
            print("%-12s up-to-date  %8.2f MB -> %6.2f MB (%.0f%%)" %
                  (name, raw / 1048576, gz / 1048576, gz * 100 / raw))
        else:
            t0 = time.time()
            raw = src.stat().st_size
            with open(src, "rb") as fin, gzip.open(dst, "wb", compresslevel=9) as fout:
                while True:
                    chunk = fin.read(1 << 20)
                    if not chunk:
                        break
                    fout.write(chunk)
            gz = dst.stat().st_size
            print("%-12s packed       %8.2f MB -> %6.2f MB (%.0f%%)  %.1fs" %
                  (name, raw / 1048576, gz / 1048576, gz * 100 / raw, time.time() - t0))
        total_raw += raw
        total_gz += gz
    if total_raw:
        print("-" * 62)
        print("合计 %.2f MB -> %.2f MB，节省 %.2f MB (%.0f%%)" %
              (total_raw / 1048576, total_gz / 1048576,
               (total_raw - total_gz) / 1048576, (1 - total_gz / total_raw) * 100))


if __name__ == "__main__":
    main()
