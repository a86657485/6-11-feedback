#!/usr/bin/env python3
from __future__ import annotations
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ok = True

def fail(msg):
    global ok
    ok = False
    print("FAIL:", msg)

student = (ROOT / "static" / "student.html").read_text(encoding="utf-8")
if 'href="/teacher"' in student or "location.href='/teacher'" in student:
    fail("student.html exposes teacher entry")
bridge = (ROOT / "static" / "classroom_bridge.js").read_text(encoding="utf-8")
if "/teacher" in bridge:
    fail("classroom_bridge.js references /teacher")
sys.path.insert(0, str(ROOT))
import bank
paper = bank.public_paper("audit-student", True)
blob = json.dumps(paper, ensure_ascii=False)
for token in ('"goal"', '"answer"', '"explain"', '"misconception"', '"goalTags"'):
    if token in blob:
        fail("public paper contains " + token)
dig = hashlib.sha256((ROOT / "godot/assets/locked/S3-01.png").read_bytes()).hexdigest()
if dig != "9c82ca370b0ac6d9a2d5682ba4f2f2923c28f65510a4a0f47240606347afae88":
    fail("hash mismatch S3-01")
# Student / is Godot export shell — Win7 font fallbacks required
_export = ROOT / "godot" / "export" / "web" / "index.html"
if _export.exists():
    et = _export.read_text(encoding="utf-8")
    if "Microsoft YaHei" not in et or "SimHei" not in et:
        fail("export index.html missing YaHei/SimHei font fallback")
_intro = ROOT / "intro" / "intro.html"
if _intro.exists():
    it = _intro.read_text(encoding="utf-8")
    if "/teacher" in it:
        fail("intro.html exposes /teacher")
    if "autoplay" in it.lower():
        fail("intro.html contains autoplay")
    if "showModal" in it or "inset:" in it:
        fail("intro.html contains non-Win7 CSS/API")
print("static_audit", "PASS" if ok else "FAIL")
sys.exit(0 if ok else 1)
