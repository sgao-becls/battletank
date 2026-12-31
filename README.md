# battletank

Godot 4 单人坦克大战游戏。

## 环境要求
- Godot `4.8.stable`

## 运行
首次运行前必须先导入资源和注册全局类：
```bash
godot --headless --path . --import
godot --path .
```

## 按键说明
- 移动：`WASD`、方向键、手柄十字键或左摇杆
- 射击：`K` 或手柄 `✕` / `A` / Switch `B`
- 暂停 / 恢复：`P`、`Esc` 或手柄 `Options` / `Start` / `+`
- 静音开关：`M` 或手柄 `Share` / `Create` / `Back` / `Select` / `-`
- 界面确认：回车、小键盘回车、空格，或手柄 `✕` / `A`、`Options` / `Start`

键盘和手柄同时有效, 支持中途插拔。

## 验收启动参数
在 `--` 之后传入以下参数（有任一合法参数时跳过标题界面，仅对第一局生效）：
- `--stage=N`：起始关卡（1~10）
- `--stars=N`：初始星星数（0~7，死亡后仍归零）
- `--shield=N`：固定敌军保护罩层数（0~10）

示例：
```bash
godot --path . -- --stage=10 --stars=7 --shield=10
```

## 测试
```bash
bash scripts/check.sh
```

## 素材授权
全部 2D 素材均为 CC0 授权，来源与修改说明见 `assets/ATTRIBUTION.md`。

## 导出说明
以后导出时要把 `*.txt` 和 `*.json` 加入导出的包含规则，否则关卡读不到。
