#!/usr/bin/env python3
"""G6L11：重打 Secure Context 过滤与加载提示（重新导出会覆盖 index.html，需再跑一次）。

校内局域网默认走 HTTPS；本补丁同时放行 HTTP 调试，单线程导出不依赖 SharedArrayBuffer。
"""
from pathlib import Path

p = Path(__file__).resolve().parent / "index.html"
html = p.read_text(encoding="utf-8")
changed = False

if "missing.filter" not in html:
    old = """\tconst missing = Engine.getMissingFeatures({
\t\tthreads: GODOT_THREADS_ENABLED,
\t});

\tif (missing.length !== 0) {"""
    new = """\tlet missing = Engine.getMissingFeatures({
\t\tthreads: GODOT_THREADS_ENABLED,
\t});
\t// 校内局域网 HTTP 不是 Secure Context；单线程导出不依赖 SharedArrayBuffer，放行以便兼容调试。
\tmissing = missing.filter((f) => !String(f).startsWith('Secure Context'));

\tif (missing.length !== 0) {"""
    old2 = """\tlet missing = Engine.getMissingFeatures({
\t\tthreads: GODOT_THREADS_ENABLED,
\t});

\tif (missing.length !== 0) {"""
    if old in html:
        html = html.replace(old, new, 1)
        changed = True
    elif old2 in html:
        html = html.replace(old2, new, 1)
        changed = True
    else:
        raise SystemExit("getMissingFeatures block not found; check Godot template")

if "status-hint" not in html:
    old_status = '<progress id="status-progress"></progress>'
    new_status = (
        '<progress id="status-progress"></progress>\n'
        '\t\t\t<div id="status-hint" style="position:absolute;bottom:4.5%;left:0;right:0;text-align:center;'
        'font:700 14px/1.4 \'PingFang SC\',\'Microsoft YaHei\',sans-serif;color:#fff7df;'
        'text-shadow:0 2px 8px rgba(0,0,0,.78);pointer-events:none;">'
        '正在加载课堂实验台，请稍候（首次加载请勿连续刷新）…</div>'
    )
    if old_status in html:
        html = html.replace(old_status, new_status, 1)
        changed = True

    old_prog = """\t\t\t'onProgress': function (current, total) {
\t\t\t\tif (current > 0 && total > 0) {
\t\t\t\t\tstatusProgress.value = current;
\t\t\t\t\tstatusProgress.max = total;
\t\t\t\t} else {
\t\t\t\t\tstatusProgress.removeAttribute('value');
\t\t\t\t\tstatusProgress.removeAttribute('max');
\t\t\t\t}
\t\t\t},"""
    new_prog = """\t\t\t'onProgress': function (current, total) {
\t\t\t\tvar hintEl = document.getElementById('status-hint');
\t\t\t\tif (current > 0 && total > 0) {
\t\t\t\t\tstatusProgress.value = current;
\t\t\t\t\tstatusProgress.max = total;
\t\t\t\t\tvar pct = Math.min(100, Math.round(current * 100 / total));
\t\t\t\t\tif (hintEl) hintEl.textContent = '正在加载课堂实验台（' + pct + '%），请勿连续刷新…';
\t\t\t\t} else {
\t\t\t\t\tstatusProgress.removeAttribute('value');
\t\t\t\t\tstatusProgress.removeAttribute('max');
\t\t\t\t\tif (hintEl) hintEl.textContent = '正在初始化课堂实验台，请稍候…';
\t\t\t\t}
\t\t\t},"""
    if old_prog in html:
        html = html.replace(old_prog, new_prog, 1)
        changed = True

if changed:
    p.write_text(html, encoding="utf-8")
    print("patched", p)
else:
    print("already patched")
