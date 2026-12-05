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

CHAR-player 为四向精灵表，运行时按帧裁切，禁止整表当场景帧。S3-01 不能当 K 的回边底，也不能与 L 共用。

## 成片 `godot/assets/videos/`

| 键 | 文件 | sha256 |
| --- | --- | --- |
| H | FLOW-I_VID-INTRO-COMPARE.mp4 | 6909b462ec93625d83053f7d9b73ac9fd2bd3b878153c4a9cda8735518f36394 |
| I | FLOW-A_VID-HOOK-CAMPUS.mp4 | 4b00b6e4c60262841d60629a53744db1ff52a1a85fda84e2b6dba0f7cd6d785e |
| J | FLOW-S2_VID-S2-HUMAN-FEEDBACK.mp4 | aafe13a2ef6cba5bf3292992a9b701637ceb027d3192da97a220084ad8b90b49 |
| K | FLOW-S3-EDGE_VID-S3-FEEDBACK-EDGE.mp4 | f0f07542ec0a295a2660f3636223d31d16cba01fce77eb19084034b2ba893849 |
| L | FLOW-S3-SIM_VID-S3-SIM-FEEDBACK.mp4 | f3ffdb442b49215b4215bd4738b7470aeb651b43527fbcaebdac06bed00812a9 |

点播才播、可暂停；播完≠过关。

## 占位

`godot/assets/placeholders/`：S2-01、S3-02、CHAR-drink、BG-S1。未新造第二位可辨识「陈老师」。
