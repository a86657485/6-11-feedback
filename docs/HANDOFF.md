# G6L11 handoff notes

- Branch: `feat/g6l11-godot-web-initial` → PR https://github.com/a86657485/6-11-feedback/pull/1
- **HEAD:** see `git rev-parse HEAD` after push (fix cycle after `fb41a8b`).
- **`classroomReady=false`**. Do **not** claim classroom-ready / 课堂可用.
- **L5：** 首次共享电脑浏览器走查曾因（1）Web `HTTPRequest` 相对路径未出客户端、（2）画布缺 CJK 字体而卡住。本轮已修这两项并重导；**尚未重走 L5**。**未做 L6**。
- **Web API：** `classroom_bridge.gd` 在 Web 用 `window.location.origin` 拼绝对 URL；请求串行队列，避免 `HTTPRequest` 忙碌丢请求。
- **画布字体：** `assets/ui/fonts/NotoSansCJKsc-UI.otf`（Noto Sans CJK SC Regular 子集，SIL OFL 1.1，约 343KB）为项目默认 Theme；HTML 壳仍 YaHei／SimHei。
- **登录布局：** 1280×720 可滚动；名单收紧；「进入课堂」与「名单外」同行可见。
- Exam diagrams / placeholders / locked S3-01 / reward pending：见既有口径与 `docs/ASSETS.md`。
- Evidence: `2>&1` merged unittest body. Preview: `127.0.0.1:8911` only.
