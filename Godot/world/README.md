# Godot 场景渲染

`world.gd` 是主程序加载的 `Node3D`。每帧调用 `render(state, local_id, delta)`；渲染只读取状态，移动判定和 HUD 仍由主程序负责。`layout.gd` 是双方共享的地图坐标：状态 `(x, y)` 对应 `(x, 0, z)`，正 X 向右、正 Z 向下。从遗迹出生点先往南到 `y=6`，再往西到机关，可不进入魔物 8 米警戒范围。

## 场景接口

- `set_running(value: bool)` 在 `render` 前传入本地跑步状态。只有实际移动时才产生很轻的镜头平移；停下后平滑归零，头顶文字不随晃动。
- `say_npc(text: String)` 在闻风镇刷新维斯佩尔头顶的中文气泡，支持带或不带 `维斯佩尔：` 前缀。正文随屏幕宽度换行，气泡避开姓名；重复对话重置停留时间，切图立即清除。
- `show_action(kind: String, actor: String)` 只在规则已接受 `cast` 或 `attack` 后传入动作与玩家 ID；场景播放一次「牵风式」飞行与风旋，或近战挥击弧光与闪光。不修改战斗状态。
- `players[id].avatar` 是 `roster.gd` 中的字符串 ID；改变时原地换模，保留位置和朝向。不传或 ID 不存在时沿用旧队伍外观。

场景沿用 Godot `Environment` 的色彩调节和已有滤镜，适度提亮暗部并压住高光；遗迹仍使用冷色和薄雾。新增战斗贴图的许可见 [EFFECT_SOURCES.md](EFFECT_SOURCES.md)。

## 验证与截图

在仓库根目录，用 Godot 4.5.1 先执行项目导入，再运行无需网络的场景预览：

```powershell
$godot = ".\Logs\Godot45\Godot_v4.5.1-stable_win64_console.exe"
& $godot --headless --path .\Godot --editor --import
& $godot --headless --path .\Godot --script res://world/preview.gd --quit-after 320
& $godot --path .\Godot --script res://world/preview.gd --resolution 1280x720 --windowed --fixed-fps 30 --quit-after 550 -- --screenshots
```

最终截图在 `Logs\Godot45\world-*.png`：`town`、`gate`、`ruins`、`mechanism`、`dragon`。场景使用低分辨率 3D 渲染、屏幕空间移轴式景深和全分辨率场景标识，因此兼容 OpenGL，不依赖 Forward+ 的真实深度缓冲模糊。龙素材是无动画轨的 GLB，演出采用飞入、侧倾、悬停与摄像机跟随，不包含骨骼振翅或黑屏文字。素材来源、分包许可和署名见 [ASSET_CREDITS.md](ASSET_CREDITS.md)。

实机验收另存 `Logs\Godot45\world-polish-*.png`：协会联络员对话（含缩窗）、遗迹亮度、牵风式飞行与命中、近战挥击。
