# G6L11 handoff notes

- Branch: `feat/g6l11-godot-web-initial` → PR https://github.com/a86657485/6-11-feedback/pull/1
- **HEAD:** `520463972e6d9636455738aff7fb1c297624a868` (hotfix after `38c5f98`).
- **`classroomReady=false`**. Do **not** claim classroom-ready / 课堂可用.
- **L5：** 第四轮已走完三站与考核；先学出画已解除。仍有：已学后无回看入口、S3 勾选对比度偏低、提交核验未先要求点运行。本轮仅热修这三处并重导；**尚未补测 L5**。**未做 L6**。
- **本轮热修：** S1/S2/S3 学后保留「回看先学卡」（回看 × 可关；首次仍须「开始探究」）；S3 twoProcesses 勾选标签深色；「提交核验」若 `s3_sim_played==false` 则 toast 并 return，运行按钮只点播 L 不 `report_station`。
- 登录循环／Web API／CJK／布局居中：见既有口径。
- Evidence: `2>&1` merged unittest. Preview: `127.0.0.1:8911` only.
