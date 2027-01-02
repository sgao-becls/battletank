# battletank

Godot 4 单人 / 双人坦克大战游戏。

## 环境要求
- Godot `4.8.stable`

## 运行
首次运行前必须先导入资源和注册全局类：
```bash
godot --headless --path . --import
godot --path .
```

## 按键说明
- 单人移动：`WASD`、方向键、手柄十字键或左摇杆
- 单人射击：`K` 或手柄 `✕` / `A` / Switch `B`
- 单人引爆炸弹：`L` 或手柄 `○` / `B` / Switch `A`
- 双人 1P：`WASD` 移动、`K` 射击、`L` 引爆炸弹
- 双人 2P：方向键移动、小键盘 `0` 或右 `Shift` 射击、小键盘 `Enter` 引爆炸弹
- 双人手柄分配：接 1 个手柄时控制 2P，接 2 个手柄时各控制 1P / 2P；键盘始终可用
- 暂停 / 恢复：`P`、`Esc` 或手柄 `Options` / `Start` / `+`
- 静音开关：`M` 或手柄 `Share` / `Create` / `Back` / `Select` / `-`
- 界面确认：回车、小键盘回车、空格，或手柄 `✕` / `A`、`Options` / `Start`

键盘和手柄同时有效, 支持中途插拔。标题页的“设置”可以调整敌军血量、道具持续时间（超级子弹、击穿、时钟、铲子、刺猬）、掉落概率、生命、基地血量、Boss 血量和坦克速度，下一局生效，保存在 `user://settings.cfg`。
“打击感”（关 / 弱 / 中 / 强，默认中）调整命中敌军和引爆炸弹时的顿帧、震屏、闪白、粒子、击退和音效强度，不影响伤害和得分；选“关”时没有这些效果。

## 验收启动参数
在 `--` 之后传入以下参数（有任一合法参数时跳过标题界面；优先于设置菜单，不改变保存的设置；`--players` 在重新开始后保留，其他参数仅对第一局生效）：
- `--stage=N`：起始关卡（1~40，每 5 关是 Boss 关：第 5/10/15 关 1 个 Boss，第 20/25 关 2 个，第 30/35 关 3 个，第 40 关 4 个）
- `--players=N`：玩家人数（1~2）
- `--stars=N`：初始星星数（0~13；0~4 对应每次射击 1~5 颗、1 排，5~13 对应 5 颗、同屏最多 2~10 排）
- `--items=super,pierce,boat,hedgehog`：开局带上列出的道具（超级子弹、击穿、船、刺猬，可只写一部分；双人时两人都有）
- `--bombs=N`：初始炸弹数（0~99，双人时两人都有）
- `--enemy-hp=N`：固定小兵的随机血量（0~20，另加本体血量：装甲 4，其他 1）
- `--base-hp=N`：基地初始血量（1~10）
- `--boss-hp=N`：指定每个 Boss 的初始护甲（1~4000，不再乘 Boss 血量倍率）

示例：
```bash
godot --path . -- --stage=5 --players=2 --boss-hp=20
godot --path . -- --stage=20 --items=super,pierce --stars=9 --bombs=3 --boss-hp=200
```

## 测试
```bash
bash scripts/check.sh
```

## 素材授权
全部 2D 素材均为 CC0 授权或本项目自绘，来源与修改说明见 `assets/ATTRIBUTION.md`。

## 构建（macOS）
需要先安装与 Godot 版本一致的导出模板（`4.8.stable`，位于 `~/Library/Application Support/Godot/export_templates/4.8.stable/`，可在编辑器 Editor → Manage Export Templates 下载）。`export_presets.cfg` 中已有名为 `macOS` 的预设，输出到 `build/BattleTank.app`：
```bash
# Release 版
godot --headless --path . --export-release "macOS" build/BattleTank.app

# Debug 版
godot --headless --path . --export-debug "macOS" build/BattleTank.app
```
也可在编辑器中 Project → Export → macOS → Export Project。

说明：
- 导出包含规则里已加入 `*.txt` 和 `*.json`，否则关卡读不到；`build/*` 已排除，避免把输出再打包进去。
- 未配置签名和公证，发给他人时需右键打开，或在导出选项里配置 codesign / notarization。
