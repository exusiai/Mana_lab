# MANALAB · 低语魔力遗迹

Manalab 是一款日式奇幻战术 RPG 原型，围绕 Mana 理论、遗迹探索、角色成长与回合制遭遇展开。仓库现同时包含两个彼此独立的试玩项目：

- **Godot 4.5 离线 Demo**：当前主要试玩入口，包含中文序章、旅人创建、闻风镇委托、遗迹探索、回合战斗与非战斗路线。
- **Unity 6000.7.1f1 原型**：保留原有的林间遗迹单场景试玩，不受 Godot 项目影响。

## 开始试玩：Godot

使用 Godot 4.5 打开项目管理器，导入 `Godot\project.godot`，等待素材导入后按 **F5**。也可以在仓库根目录通过命令行启动：

```powershell
$godot = "C:\Godot\Godot_v4.5.1-stable_win64_console.exe"
& $godot --path .\Godot
```

无需账号、网络、Supabase 配置或额外下载即可游玩离线流程。Windows 导出预设为 x86_64；导出时需使用与 Godot 版本匹配的官方模板。若中文显示为方块，请安装微软雅黑、苹方或 Noto Sans CJK SC。

### 玩法概览

1. 阅读序章并创建旅人：选择外观、输入姓名后从闻风镇出发；本次进程内姓名和外观会在转场、重整与重开旅程时保留。
2. 在镇中央与协会联络员维斯佩尔交谈，接取「失声的回廊」委托。
3. 前往遗迹，收集采集队记录并打开侧廊闸门，或解决守廊兽威胁，完成委托。
4. 调查遗迹深处的异常，触发龙登场与自动播放的片尾。

遗迹可选择绕行路线，或与守廊兽战斗。每轮每名角色可移动并执行一次主要行动；近战需要接近目标，也可在距离内使用牵风式。体力与精神并非生命值；伤势会降低其上限，遭遇不利时可以撤退、休息或由队友救援。全队濒死且委托尚未完成时，本次遗迹探索会回滚，可在医院治疗后再出发。

### 操作

| 操作 | 功能 |
|---|---|
| **WASD / 方向键** | 移动 |
| **Shift**（离线） | 奔跑 |
| **E** | 与附近目标交互 |
| **空格** | 结束自己的回合 |
| **Esc** | 打开菜单 |
| **鼠标 / 右侧按钮** | 操作角色、交互与界面 |

区域图会标记当前目标、玩家位置和守廊兽。更完整的操作、玩法参数及当前功能边界见 [Godot 试玩说明](Godot/README.md)。

## 联机（实验性）

Godot Demo 包含基于 Supabase 的三人联机框架；**离线试玩不依赖联机配置**。启用联机需要自行配置 Supabase Auth、Realtime 与数据库迁移，并准备公开 publishable key。配置步骤、房间行为、安全边界和本地验证方法见 [Godot 联机说明](Godot/net/README.md)。

本地三人联机回环已通过规则流程验证；真实 Supabase 环境中的三人同玩、延迟表现及断线场景仍需实际验收。联机房主是 Demo 客户端，不是可信反作弊服务器。

## 验证 Godot 项目

从仓库根目录运行以下命令；将 `$godot` 设置为本机 Godot 4.5 控制台程序路径：

```powershell
$godot = "C:\Godot\Godot_v4.5.1-stable_win64_console.exe"
& $godot --headless --path .\Godot --script res://tests/rules_test.gd
& $godot --headless --path .\Godot --script res://tests/hud_test.gd
& $godot --headless --path .\Godot --script res://tests/creation_test.gd
& $godot --headless --path .\Godot --quit-after 20
```

联机回环测试需要 Node.js 18+、Godot 4.5 及测试依赖。完整命令与数据库测试注意事项见 [联机说明](Godot/net/README.md)。

## Unity 原型

Unity 项目固定使用 `6000.7.1f1`，入口场景为 `Assets/Scenes/Ruins.unity`。在 Unity 中打开仓库并运行该场景即可体验林间遗迹、魔晶交互、守卫战与祭坛流程。可用以下命令校验项目、运行规则单元测试或构建 Windows x64 版本：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tools\validate.ps1
dotnet run --project .\Tools\Tests\EncounterTests.csproj
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tools\build.ps1 -Editor "<path-to-Unity.exe>"
```

Godot Demo 与 Unity 场景互不依赖。

## 项目资料

- [Godot Demo 运行与玩法](Godot/README.md)
- [Godot 联机后端与测试](Godot/net/README.md)
- [世界地理与生态设定](Worldbuilding/geography-ecosystem.md)
- [当前开发进度](PROGRESS.md)
- `Godot/world/ASSET_CREDITS.md`：Godot 场景素材来源与许可

当前 Godot 试玩重点是序章、委托、探索、遭遇与结局。背包、经济、完整协会与成长系统、复杂生态和 Mana 扩散不属于本次 Demo 范围。
