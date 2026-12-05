# 素材接入与哈希

接入前再核 sha256（须与 locked 源一致；字节级复制，不改锁定源）。

## 静帧 `godot/assets/locked/`

| 文件 | sha256 |
| --- | --- |
| MB-01.png | 53dcf2e1e8ee4291638610f50e4a0370269ae054fdb796b602c5a5d9117c3b50 |
| CHAR-player.png | 0e229a48f74d6ca2566ec1a08fe9932f5207f75558969af25b3076b99c50c057 |
| S3-01.png | 9c82ca370b0ac6d9a2d5682ba4f2f2923c28f65510a4a0f47240606347afae88 |
| I-01.png | e17451f3fc051d0874a0e3872a1240ebb6138d428fde03ea201f22cfd631a916 |
| I-02.png | 55daa5e51f2dee69b99e7c182f8dd0282f094a9badaa04e881af4f3532deeac7 |

CHAR-player 为四向精灵表，运行时按帧裁切，禁止整表当场景帧。S3-01 不能当 K 的回边底，也不能与 L 共用。**不得覆盖 locked 源文件。**

## 成片 `godot/assets/videos/`

| 键 | 文件 | sha256 |
| --- | --- | --- |
| H | FLOW-I_VID-INTRO-COMPARE.mp4 | 6909b462ec93625d83053f7d9b73ac9fd2bd3b878153c4a9cda8735518f36394 |
| I | FLOW-A_VID-HOOK-CAMPUS.mp4 | 4b00b6e4c60262841d60629a53744db1ff52a1a85fda84e2b6dba0f7cd6d785e |
| J | FLOW-S2_VID-S2-HUMAN-FEEDBACK.mp4 | aafe13a2ef6cba5bf3292992a9b701637ceb027d3192da97a220084ad8b90b49 |
| K | FLOW-S3-EDGE_VID-S3-FEEDBACK-EDGE.mp4 | f0f07542ec0a295a2660f3636223d31d16cba01fce77eb19084034b2ba893849 |
| L | FLOW-S3-SIM_VID-S3-SIM-FEEDBACK.mp4 | f3ffdb442b49215b4215bd4738b7470aeb651b43527fbcaebdac06bed00812a9 |

点播才播、可暂停；播完≠过关。

## 占位 `godot/assets/placeholders/`（2026-12-05 非正式；总管已看过画面）

**非正式占位，不得写入 locked，不得覆盖 locked/S3-01，不得写成正式锁定图。**

| 文件 | 尺寸 | sha256 | 说明 |
| --- | --- | --- | --- |
| S2-01.png | 1672×941 | `8ee9acd299e1ac4a0d9250cdd13dbc7eb7caf83798a13ce2968d263a24650826` | 值日室：左洗衣机、右热餐微波炉 |
| S3-02.png | 1672×941 | `27b1b200ebee2ada8537674361f1f03a3921cdaae396a74b19bf767a8639a3fd` | 含反馈参照框图占位（非 S3-01） |
| CHAR-drink.png | 1254×1254 | `57ff66fbbf55661a83db597cf9348e4b8cb253f06fa4676038606090eade3c23` | 陈老师**五向角色表**；禁止整表当立绘 |
| CHAR-drink-front.png | 210×624 | `29f65d38896b60d75c4b1c5aa1b0bc887ee7f4c8f90c21dfe25d11b187d3d287` | 自五向表裁下排最左「自然正面垂臂」；界面只用此图 |
| BG-S1.png | （旧简单占位） | — | 仍可作导入背景 |

源目录：`/workspace/g6l11/visual-drafts/placeholders-2026-12-05/`（只读复制）。


## UI 字体（画布 CJK）

| 文件 | 大小 | sha256 | 说明 |
| --- | --- | --- | --- |
| `godot/assets/ui/fonts/NotoSansCJKsc-UI.otf` | 2335348 | `6a673f2e546badf720cd5b6af1292c464df290f56d8ff79e390f9013b7d272d5` | Noto Sans CJK SC Regular **子集**（SIL OFL 1.1）；约 3916 码位／8768 glyphs；源 `/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc` face 2 |
| `godot/assets/ui/fonts/OFL-NotoSansCJK.txt` | — | — | 许可说明 |
| 重建脚本 | — | — | `scripts/build_cjk_subset.py`（扫 godot 脚本／stations／题库学生端字符串＋测试名「体验员甲／乙」等；常用字表 `scripts/charset/rime_essay_top.txt` 约 3500 字作课堂姓名兜底；**不**扫 `private/roster.json`；**不**打进全量 TTC） |

覆盖说明：含应用学生向文案与常用规范汉字一级近似表；生僻字仍可能缺。项目默认 Theme：`godot/ui/classroom_theme.tres`。HTML 壳仍保留 YaHei／SimHei（只影响壳，不进画布）。
