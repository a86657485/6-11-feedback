# G6L11 handoff notes

- Branch: `feat/g6l11-godot-web-initial` → PR https://github.com/a86657485/6-11-feedback/pull/1
- Latest HEAD: see `git rev-parse HEAD` (after a1ee3ba: evidence-capture fix + any same-round polish).
- **Evidence capture (总管点出后已修):** `scripts/run_verification.sh` / `run_tests.sh` 对 unittest 使用 `2>&1`，把 stderr 正文归并进 dated 证据文件。历史文件如 `run_verification_20261205_134235.txt` 不改写，保留当时真实空栏记录。
- `classroomReady=false`. L5 browser GUI and L6 Win7 lab NOT run. Do not claim classroom-ready.
- Missing art still placeholders: S2-01, S3-02, CHAR-drink. Do not open Flow; do not invent a second 陈老师.
- Reward: pending alignment; redeem closed; MIT licenses verified; Keep the Heat preferred (teacher notified, not confirmed). See `docs/REWARD_CANDIDATES.md` and `/reward-pending`.
- S3 base: locked S3-01 microwave only; K／L separate; never share S3-01 as K/L plate.
- Exam AL diagram prompts show S3-02 placeholder（含反馈图占位）, never drink-water art; S3-01 is not used as “含反馈”.
- Teacher: `/teacher` passwordless; student has no teacher entry / incomplete counts. CSV at `/api/teacher.csv`.
- Win7: GL Compatibility; `variant/thread_support=false`; COOP/COEP off; teacher/reward pages use YaHei/SimHei font fallbacks.
- Preview (if up): isolated `127.0.0.1:8911` only — not a classroom port.
