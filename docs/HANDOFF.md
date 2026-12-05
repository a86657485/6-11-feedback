# G6L11 handoff notes

- Branch: `feat/g6l11-godot-web-initial` → PR https://github.com/a86657485/6-11-feedback/pull/1
- **HEAD:** `82c23f38eeaaa5ac223ce5ecf25090a485726070` (CJK roster-name coverage + login-loop fix; branch tip may include later docs pins).
- **`classroomReady=false`**. Do **not** claim classroom-ready / 课堂可用.
- **L5：** 第二轮共享电脑走查因（1）登录页 `on_roster`→`_show_login`＋`testMode` 重拉形成 roster 请求死循环、（2）CJK 子集缺名单用字而卡住。本轮已修循环并扩大画布子集（含正式名单姓名全部用字）；**尚未重走 L5**。**未做 L6**。
- **登录循环打断：** `fetch_roster` 仅当 cache 空或 `roster_class_cached != selected_class`；`on_roster` 只更新 cache，若已非 login 屏则返回，仍在 login 则 `_fill_login_roster_list()` 刷新名单控件（不整页拆掉重建）。班级按钮换班才 fetch。
- **Web API：** `classroom_bridge.gd` 在 Web 用 `window.location.origin` 拼绝对 URL；请求串行队列。
- **画布字体：** `assets/ui/fonts/NotoSansCJKsc-UI.otf`（Noto Sans CJK SC Regular 子集，SIL OFL 1.1，约 2.4MB／~4058 码位；`scripts/build_cjk_subset.py` 可复现；构建时合并本地正式名单姓名用字）为项目默认 Theme；HTML 壳仍 YaHei／SimHei。常用字作兜底，生僻字仍可能缺。
- **登录布局：** 1280×720 可滚动；名单收紧；「进入课堂」与「名单外」同行可见。
- Exam diagrams / placeholders / locked S3-01 / reward pending：见既有口径与 `docs/ASSETS.md`。
- Evidence: `2>&1` merged unittest body. Preview: `127.0.0.1:8911` only.
