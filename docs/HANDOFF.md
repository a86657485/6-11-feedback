# G6L11 handoff notes

- Branch: `feat/g6l11-godot-web-initial` → PR https://github.com/a86657485/6-11-feedback/pull/1
- **HEAD:** see `git rev-parse HEAD` after push (base for this note cycle: `73544f1290957be99a862afc978500fdb67ed00a` + font/HANDOFF follow-up).
- **`classroomReady=false`**. L5 browser GUI and L6 Win7 lab **NOT** run. Do **not** claim classroom-ready / 课堂可用.
- **Evidence capture:** `scripts/run_verification.sh` / `run_tests.sh` merge unittest stderr with `2>&1` into dated evidence. Do not rewrite historical empty-body files (e.g. `run_verification_20261205_134235.txt`).
- **Exam diagrams:** client reads bank `diagramRef` / `diagramKind` / `diagramNote` via `_attach_exam_diagram`. **B11／B14 → locked/S3-01**（无反馈底／反例，说明不得写成「含反馈图」）；**B12／B13／B15／B16／C03／C04 → placeholders/S3-02**（含反馈参照占位）。不再是「带图题一律 S3-02」。禁止直饮水图；S3-01 不得冒充含反馈，也不得作 K／L 底。
- Missing art still placeholders: S2-01、S3-02、CHAR-drink. Do not open Flow; do not invent a second 陈老师.
- Reward: pending alignment; redeem closed; MIT verified; Keep the Heat preferred (teacher notified, not confirmed). See `docs/REWARD_CANDIDATES.md` and `/reward-pending`.
- S3 station base: locked S3-01 only; K＝FLOW-S3-EDGE（有效初稿后点播）、L＝FLOW-S3-SIM（看完≠过关）；K／L 分列，不共用底。
- Teacher: `/teacher` passwordless; student has no teacher entry / incomplete counts. CSV at `/api/teacher.csv`.
- Win7: GL Compatibility; `variant/thread_support=false`; COOP/COEP off; **student export shell** `godot/export/web/index.html` uses YaHei／SimHei fallbacks (also teacher/reward/static student shell).
- Bank／option_order `reviewStatus` stays draft／pending review — not 可上课. Pass line remains 推荐／待审 (`PENDING_REVIEW`), not approved.
- Preview (if up): isolated non-classroom port only (e.g. `127.0.0.1:8911`).
