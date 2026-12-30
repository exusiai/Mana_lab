# Mana / Frontier — 低语魔力遗迹（Whispering Mana Ruins）

基于 Unity `6000.7.1f1` 的 3D 战术遭遇试玩原型（主场景 `Assets/Scenes/Ruins.unity`）。在日式奇幻林间遗迹中探索雪松隘口、操控石门魔晶调节环境魔力浓度、与遗迹守卫进行回合制战斗，并唤醒圣殿祭坛。

## 运行方式（全新检出 vs 本地 Windows 构建）

- **全新 Git 检出**：仓库通过 `.gitignore` 忽略 `Builds/`、`Library/`、`Logs/`，不包含预编译可执行文件。
  1. 用 Unity `6000.7.1f1` 打开项目，加载 `Assets/Scenes/Ruins.unity` 后点击 **Play** 试玩；
  2. 或运行下方 `Tools\build.ps1`（或在编辑器菜单点击 `Build/Windows x64`）生成本地构建。
- **已有本地 Windows 构建**：直接运行 `Builds\ManaFrontier.exe`。
  - 从 `Builds` 目录执行 `.\ManaFrontier.exe -frontierPreview` 可自动截取含界面的 `Logs/TravelUI.png` 和 `Logs/SpellUI.png` 后退出。
- **原版 Ruins 扩图版**：独立构建目标为 `Builds\ManaFrontierExpanded\ManaFrontierExpanded.exe`，原 `Builds\ManaFrontier.exe` 保留。扩图版仍是原版单人玩法，不是联网版；仅扩大探索范围，沿用下方原版操作与流程。复制试玩时请保留整个 `Builds\ManaFrontierExpanded` 构建目录，不要只复制 exe。
- **字体提示**：界面动态加载系统中文字体（优先 `Microsoft YaHei UI` / `Microsoft YaHei` / `SimHei`），Windows 建议保留微软雅黑以避免缺字。

## 其他本地3D原型（非本次入口）

在项目目录下运行 `Builds\Manalab3D\Manalab3D.exe`；复制试玩时请保留整个 `Builds\Manalab3D` 目录，不要只复制 exe。此版本是本地单机，不需要联网，也不提供联机功能；与原有 `Assets/Scenes/Ruins.unity` 试玩独立。

- **移动与角色**：使用 **WASD / 方向键**或**鼠标左键点击地面**移动。非战斗时按 **1 / 2 / 3** 切换三名队员；战斗中只控制当前行动队员。
- **视角与交互**：**Q / E** 旋转视角，**鼠标滚轮**缩放；非战斗时按 **F** 请求最近交互，也可点击右侧交互按钮。目标较远时，角色会先走近再执行；购买物品、机关路径等具体选项请用右侧按钮选择。
- **基础流程**：在小镇接取居民委托，可向铁匠购买急救包；前往采集地观察、采样、整理证据并开始遭遇。战斗中通过右侧按钮观察魔物、操作倒木开退路、近战攻击、主动用急救包或结束行动。三名队员各有 1 点行动，每名队员每轮最多移动 2.5 米，三人行动后轮到魔物；近战距离须不超过 2.2 米。
- **遗迹与片尾**：遭遇结束后进入地下遗迹，观察机关并在修理或破坏中二选一，回收记录与碎片，再点击记录异常读数进入自动片尾。委托仍处于待返镇汇报、未结算状态，不代表已完成结算。

若尚无可执行文件，使用 Unity `6000.7.1f1` 的 **Manalab 3D/Build Windows x64** 菜单，或在项目根目录运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tools\Manalab3D\build.ps1 -Editor "<path-to-Unity.exe>"
```

构建使用独立场景 `Assets\Manalab3D\Scenes\Manalab3D.unity`，输出至 `Builds\Manalab3D\Manalab3D.exe`。

## 另存的 2D 本地单机试玩（非本次 3D 入口）

独立的本地试玩与上方 `Assets/Scenes/Ruins.unity` 的 3D 试玩并存。Windows 可执行文件为 `Builds\ManalabLocal\ManalabLocal.exe`；若本地尚无此文件，可运行 `Tools\ManalabLocal\build.ps1` 构建。

此版本是本地单机试玩：不需要联网，也不提供联机功能。

- **移动与切换**：非战斗时用 **WASD / 方向键**移动，按 **1 / 2 / 3** 切换队员；点击地图可让当前队员连续走向目标。右侧面板提供交谈、调查、采样、证据、机关与转场操作；需靠近对应地图标记。
- **遭遇**：在采集地同一张地图上显示三名队员和魔物的位置。只有当前行动队员可用 **WASD / 方向键**或点击目标连续移动，速度 **3 米/秒**，每名队员每轮最多移动 **2.5 米**；场地边界为 **X [-6.5, 6.5]、Y [-4.4, 4.4] 米**。每名队员每轮有 1 点行动，三人行动后轮到魔物。近战按双方中心点的欧氏距离判定，**≤ 2.2 米**可命中，超距不消耗行动点；面板也可调查魔物、操作倒木开退路、主动使用急救包或结束行动。
- **进度与片尾**：采集与遗迹证据收集后，委托状态显示“证据已收集·待返镇汇报（未结算）”。在遗迹观察机关后，可选择修理或破坏其中一种路径，再回收记录与碎片并前往片尾。片尾自动播放：龙图停留 4 秒、渐黑 2 秒，随后黑屏上的 `MANALAB` 渐显 3 秒并保持，无需按键。

## 最新试玩特性

- **悬浮式中文 HUD（`Hud.cs`）**：通过 `DrawHud()`（经 `Ruins.cs` 的 `OnGUI` 按 `1100×680` 基准缩放绘制）呈现无遮挡浮层：左上圆形小地图与区域目标卡、右上魔力浓度条与快捷按钮（`视角/俯视`、`工坊`、`重开`、`按键`）、左下日志卡、下方生命/精力条（战斗时显示行动点与剩余移动）及靠近交互点时的上下文卡片、右下圆形动作钮（`施法`、`工坊`，战斗时增加`挥剑`、`结束`），以及可展开的`术式工坊`面板。
- **旅人步态动画（`TravelGait.cs`）**：移动时按实际位移驱动网格步态（双腿屈伸、反向摆臂、斗篷/衣摆与背包微动），停下后平滑回到站姿。
- **林间光照（`ForestLight.cs` / `Landscape.cs`）**：基于 Unity 内置渲染管线（HDR 相机 + 深度纹理），结合晨光主灯、程序化树冠投影、景深方向光束与高光泛光；设备不支持着色器时自动回退基础光照。
- **本地专属女 NPC 与回退（`LocalMage.cs`）**：若项目 `Library/` 目录中保留了用户自备的指定 PMX 压缩包，编辑器和本项目下的 `Builds\ManaFrontier.exe` 会在运行时加载它。该压缩包不入 Git 也不随构建分发；全新检出或移走压缩包后自动回退为原创 `Mage` 模型（`Assets/Resources/Models/Mage.fbx`）。清理 `Library` 缓存前请自行备份原文件。

## 操作与流程

| 按键 / 操作 | 功能 |
|---|---|
| **左键点击地面** | 移动旅人至目标点（扩图版范围 `x ∈ [-14, 14]`，`z ∈ [-20, 22]`；保留的旧版范围为 `x ∈ [-7, 7]`，`z ∈ [-11, 14]`） |
| **Q / E** | 旋转镜头偏航角 |
| **鼠标滚轮** | 缩放镜头（扩图版透视 `4–14m`，战术俯视正交尺寸 `5–21`；保留的旧版分别为 `4–9m`、`5–12`） |
| **V** | 在近身透视视角（默认）与战术俯视视角间切换 |
| **Tab** | 打开 / 关闭`术式工坊` |
| **Space** | 战斗中结束当前回合 |
| **R** | 重新开始场景 |

1. **雪松隘口**：从 `(0, 0, -9)` 沿石板路北行（西侧 `x < -4` 为魔力浓度 `2` 的`枯竭洼地`，北侧 `z >= 4` 为浓度 `8` 的`内殿遗迹`，默认`雪松隘口`为 `5`）。
2. **凪与遗迹魔晶**：靠近凪 `(-2, 0, -7)` 可点击`与凪交谈`；靠近魔晶 `(1.7, 0, -1)` 可点击`解封魔晶`提升周围魔力浓度，或`击碎魔晶`瞬间释放全部储量。
3. **遗迹守卫战**：进入守卫 `(0, 0, 5)` `7m` 内触发回合制战斗（消耗行动点、移动力与精力）。可用`挥剑`近战，或在`术式工坊`选择`变换 · 炽焰火球`、`运动 · 疾风推击`或`生命 · 生命愈合`及`一阶 (I)`–`三阶 (III)`后点击`施法`（火球伤害守卫、风推拉开距离、治疗作用于自身）；点击`结束`或按 `Space` 进入守卫回合。
4. **激活祭坛**：击败守卫后靠近祭坛 `(0, 0, 11)` 点击`激活圣殿祭坛`完成试玩。

### 扩图版支线：河边采集篮

在非战斗、未落败且尚未激活祭坛结束试玩时，左键点击地面前往东南区域。靠近以下 NPC **2.4 米内**，点击上下文按钮`交谈`阅读对话（坐标顺序为 `x, y, z`）：

- **米娅 · 居民** `(4.5, 0, -11)`：交谈后点击`接取寻篮委托`。
- **阿青 · 采集者** `(7, 0, -14)`：提供篮子在桥南侧、西岸的线索。
- **阿木 · 木匠** `(3, 0, -18)`：介绍石桥与南侧河边小路。

接取后，跟随小地图的粉色圆点，到西岸 `(8, 0, -19)` 的采集篮旁点击`拾取采集篮`；再回米娅身边，点击`交谈`、`交还采集篮`完成支线。未接委托时只能查看篮子，不能拾取；阿青和阿木的对话不是接取或交付的前置条件。

河水与波纹目前是静态环境网格，石桥是场景几何体；河和桥没有专用交互按钮或游泳玩法。寻篮位置在西岸，无需过桥。

## 开发与验证命令

### 1. 项目结构校验
检查场景、核心脚本、`Packages/manifest.json`、`ProjectVersion.txt`、12 个 FBX 模型及 `.gitignore` 规则：
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tools\validate.ps1
```

### 2. 自动化 Play Mode 检查（`Preview.Run`）
验证视角、步态、魔晶、施法、战斗胜利与祭坛激活。**不要传 `-quit`**（`Preview.Run` 异步进入 Play Mode 并在完成后自行退出）：
```powershell
& "<path-to-Unity.exe>" -batchmode -nographics -projectPath . -executeMethod Preview.Run -logFile Logs\preview.log
```
去掉 `-nographics` 运行时，会将 `Forest.png`、`Tactical.png`、`Hero`/`Mage` 正面与面部、`Walk.png` 及三种法术预览图写入 `Logs/`（不含 HUD）。

### 3. 构建 Windows x64 版本
将 `Assets/Scenes/Ruins.unity` 构建为 `Builds\ManaFrontier.exe`：
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tools\build.ps1 -Editor "<path-to-Unity.exe>"
```

### 4. .NET 10 规则单元测试
独立测试纯 C# 规则引擎 `Assets/Scripts/Encounter.cs`：
```powershell
dotnet run --project .\Tools\Tests\EncounterTests.csproj
```

### 5. Blender 模型重新生成
需在同目录保留 `detail.py`，重新生成 `Tools/Art/ManaLab_Models.blend` 并导出全部 12 个 FBX 至 `Assets/Resources/Models/`：
```powershell
blender --background --python .\Tools\Art\generate_models.py
```

## 结构与已知限制

- **核心模块**：`Encounter.cs`（无 Unity 依赖的纯 C# 规则引擎）、`Frontier.cs`（镜头与移动）、`Landscape.cs` & `ForestLight.cs`（场景与林间光照）、`TravelGait.cs`（步态）、`LocalMage.cs`（本地 NPC 加载与回退）、`Ruins.cs`（遭遇流程）、`Hud.cs`（悬浮中文 HUD）、`SpellFx.cs`（法术特效）。
- **模型约定**：12 个资源通过 `Resources.Load<GameObject>("Models/" + name)` 加载（`Hero`、`Mage`、`Guardian`、`Crystal`、`Altar`、`Gate`、`Lantern`、`Pillar`、`Tree`、`Fir`、`Cottage`、`Flowers`），缺失时回退为基础方块占位。
- **已知限制**：单场景垂直切片（一场守卫遭遇），暂无音效与存档系统；`EncounterTests.csproj` 仅覆盖规则层，Unity 运行时行为由 `Preview.Run` 验证。
