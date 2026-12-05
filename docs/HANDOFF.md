# G6L11 handoff notes

- Branch: `feat/g6l11-godot-web-initial` → PR https://github.com/a86657485/6-11-feedback/pull/1
- **HEAD:** `b9355b0f11ff6fcffc8a2d2a24bceaa796a1b99d` (layout fix after `c1f87b3`).
- **`classroomReady=false`**. Do **not** claim classroom-ready / 课堂可用.
- **L5：** 第三轮已能登录并进 S1，但先学卡／地图因 `PRESET_CENTER`（size=0）出画，顶栏「× 关闭」与底栏「开始探究」、地图 S2／奖励被裁，三站未走完。本轮已改居中辅助＋先学叠加层＋地图全幅滚动并重导；**尚未重走 L5**。**未做 L6**。
- **布局：** `_center_fixed(w,h)` 锚点 0.5／offsets ±半宽高；先学卡半透明遮罩＋顶／底栏固定＋中部 Scroll；地图 ScrollContainer 全幅，底图高 120。首次先学仍须「开始探究」，Esc／× 不可跳过未看过的先学。
- **登录循环／Web API／CJK：** 见既有口径（绝对 URL 队列；名单 cache 按班；子集含正式名单姓名用字）。
- Exam diagrams / placeholders / locked S3-01 / reward pending：见 `docs/ASSETS.md`。
- Evidence: `2>&1` merged unittest body. Preview: `127.0.0.1:8911` only.
