#!/usr/bin/env python3
"""Rebuild Noto Sans CJK SC UI subset for G6L11 canvas (SIL OFL 1.1).

Usage (from app root):
  python3 scripts/build_cjk_subset.py

Source: /usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc face index 2
        (Noto Sans CJK SC Regular). Output: godot/assets/ui/fonts/NotoSansCJKsc-UI.otf
May merge name-field glyphs from local private/roster.json at build time; never commits that file.
"""
from __future__ import annotations

import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TTC = Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc")
FACE_INDEX = 2  # Noto Sans CJK SC Regular
OUT = ROOT / "godot/assets/ui/fonts/NotoSansCJKsc-UI.otf"
LIC = ROOT / "godot/assets/ui/fonts/OFL-NotoSansCJK.txt"
ESSAY_CACHE = ROOT / "scripts/charset/rime_essay_top.txt"
LEVEL_TARGET = 3500


def collect_roster_name_chars() -> set[str]:
    """If private/roster.json exists locally, merge name-field CJK codepoints.

    Does not copy, log, or write names/codepoints into the repo or stdout.
    """
    roster = ROOT / "private" / "roster.json"
    out: set[str] = set()
    if not roster.exists():
        return out
    import json
    data = json.loads(roster.read_text(encoding="utf-8"))
    students = data if isinstance(data, list) else (data.get("students") or data.get("roster") or [])
    for s in students:
        if not isinstance(s, dict):
            continue
        for ch in str(s.get("name") or ""):
            if ord(ch) >= 0x80:
                out.add(ch)
    return out


def collect_app_chars() -> set[str]:
    chars: set[str] = set()
    for ch in range(0x20, 0x7F):
        chars.add(chr(ch))
    chars.update("，。、；：？！「」『』（）【】《》—…·￥％℃→←↑↓✓×／｜＋－＝＜＞★☆○●◆■□▲△※°")
    chars.update("体验员甲乙丙丁戊己庚辛壬癸测试生陈老师小安")
    paths = list((ROOT / "godot/scripts").rglob("*.gd"))
    paths += [
        ROOT / "stations.py",
        ROOT / "bank.py",
        ROOT / "scoring.py",
        ROOT / "option_order.py",
        ROOT / "roster_loader.py",
    ]
    for p in paths:
        if not p.exists():
            continue
        text = p.read_text(encoding="utf-8", errors="ignore")
        for ch in text:
            if ord(ch) >= 0x80:
                chars.add(ch)
    # common surnames margin (classroom display names)
    chars.update(
        "王李张刘陈杨黄赵周吴徐孙马朱胡郭何高林罗郑梁谢宋唐许韩冯邓曹彭曾肖田董袁潘于蒋蔡余杜叶程魏苏吕丁任沈姚卢姜崔钟谭陆汪范金石廖贾夏韦付方白邹孟熊秦邱江尹薛闫段雷侯龙史陶黎贺顾毛郝龚邵万钱严覃武戴莫孔向汤"
    )
    return chars


def top_chars_from_essay(n: int) -> list[str]:
    """Build / reuse a top-N hanzi list from rime essay frequencies (cached)."""
    if ESSAY_CACHE.exists():
        return [ln.strip() for ln in ESSAY_CACHE.read_text(encoding="utf-8").splitlines() if ln.strip()]
    # Prefer already-downloaded essay if present on box temp
    essay = Path("/tmp/g6l11-font/essay.txt")
    if not essay.exists():
        # leave empty — caller may still proceed with app chars only
        return []
    freq: Counter[str] = Counter()
    for line in essay.read_text(encoding="utf-8", errors="ignore").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        # formats: "词\tfreq" or "词 freq"
        parts = re.split(r"[\s\t]+", line)
        if len(parts) < 2:
            continue
        word, f = parts[0], parts[-1]
        try:
            w = int(f)
        except ValueError:
            continue
        for ch in word:
            o = ord(ch)
            if 0x4E00 <= o <= 0x9FFF:
                freq[ch] += w
    top = [ch for ch, _ in freq.most_common(n)]
    ESSAY_CACHE.parent.mkdir(parents=True, exist_ok=True)
    ESSAY_CACHE.write_text("\n".join(top) + "\n", encoding="utf-8")
    return top


def main() -> int:
    if not TTC.exists():
        print("missing", TTC, file=sys.stderr)
        return 1
    chars = collect_app_chars()
    top = top_chars_from_essay(LEVEL_TARGET)
    chars.update(top)
    # Ensure heavenly stems / test names
    chars.update("甲乙丙丁戊己庚辛壬癸员体验测试生")
    # Local formal roster name glyphs (if present); never print names/codepoints
    roster_chars = collect_roster_name_chars()
    chars.update(roster_chars)
    unicodes = sorted({ord(c) for c in chars if ord(c) > 0})
    print(
        "codepoints",
        len(unicodes),
        "app+top+roster_names",
        "roster_name_codepoints",
        len(roster_chars),
    )

    from fontTools.ttLib import TTCollection

    ttc = TTCollection(str(TTC))
    face = ttc.fonts[FACE_INDEX]
    tmp = Path("/tmp/g6l11-font/NotoSansCJKsc-Regular-full.otf")
    tmp.parent.mkdir(parents=True, exist_ok=True)
    face.save(tmp)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    uni_arg = ",".join(f"U+{u:04X}" for u in unicodes)
    cmd = [
        "pyftsubset",
        str(tmp),
        f"--unicodes={uni_arg}",
        "--layout-features=*",
        "--glyph-names",
        "--symbol-cmap",
        "--legacy-cmap",
        "--notdef-glyph",
        "--notdef-outline",
        "--recommended-glyphs",
        "--name-IDs=*",
        "--name-legacy",
        "--name-languages=*",
        f"--output-file={OUT}",
    ]
    subprocess.check_call(cmd)
    print("wrote", OUT, OUT.stat().st_size)

    LIC.write_text(
        "This font is a subset of Noto Sans CJK SC Regular (SIL Open Font License 1.1).\n"
        f"Source: {TTC} face index {FACE_INDEX}.\n"
        "Rebuild: python3 scripts/build_cjk_subset.py\n"
        "Coverage: app student-facing strings + ~3500 frequent hanzi (rime essay) + local formal roster name glyphs when private/roster.json is present at build time.\n"
        "Rare glyphs may still be missing. Do not ship the full 19MB TTC.\n"
        "Noto fonts © Google Inc. SIL OFL 1.1 — https://scripts.sil.org/OFL\n",
        encoding="utf-8",
    )
    # quick checks
    for need in "体验员甲乙":
        assert ord(need) in unicodes, need
    print("ok required glyphs in unicode set")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
