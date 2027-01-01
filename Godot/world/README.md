# Godot 场景渲染

`world.gd` 是主程序加载的 `Node3D`。每帧调用 `render(state, local_id, delta)`；渲染只读取状态，移动判定和 HUD 仍由主程序负责。`layout.gd` 是双方共享的地图坐标：状态 `(x, y)` 对应 `(x, 0, z)`，正 X 向右、正 Z 向下。从遗迹出生点先往南到 `y=6`，再往西到机关，可不进入魔物 8 米警戒范围。

## 场景接口

- `set_running(value: bool)` 在 `render` 前传入本地跑步状态。实际移动才产生步频驱动的镜头平移；跑步的幅度、频率都平滑增加，不旋转镜头。停下后平滑归零；HUD 独立渲染，场景标识补偿步幅偏移。
- `set_optional_content(enabled: bool)` 由主程序按离线/在线模式设置；默认关闭，避免联机显示不支持的商店、战利品与下层入口。开启时，`state.loot[area][point_id] == true` 隐藏相应物件与标识；无 `loot` 的离线预览视为未拾取，不影响原剧情状态。
- `say_npc(text: String)` 在闻风镇刷新维斯佩尔头顶的中文气泡，支持带或不带 `维斯佩尔：` 前缀。正文随屏幕宽度换行，气泡避开姓名；重复对话重置停留时间，切图立即清除。
- `show_action(kind: String, actor: String)` 只在规则已接受 `cast` 或 `attack` 后传入动作与玩家 ID；场景播放一次「牵风式」飞行与风旋，或近战挥击弧光与闪光。不修改战斗状态。
- `players[id].avatar` 是 `roster.gd` 中的字符串 ID；改变时原地换模，保留位置和朝向。不传或 ID 不存在时沿用旧队伍外观。
- 五名旅人使用用户提供模型的近似蒙皮版本和对应立绘；场景中保留原贴图与比例，切换各模型自带的待机、走路和跑步动作。原模型的衣服、身体和头发是一体网格；自动权重及程序动作仍可能在肩袖、长外套和腿部产生变形或穿插，步态和落脚需要美术进一步修整。

场景美术参考 [林间集](https://github.com/duzi55/forest-journal-threejs) 的色块、笔触与冷暖照明，不导入其代码或原画。只复用该站收录且已核验的四件 KayKit CC0 道具，见 [素材来源](ASSET_CREDITS.md)。闻风镇用共享草地色板连接草根、地表和石径边缘；材质顶点只让草尖与树冠微微随风偏移。遗迹两层沿用相同的石面笔触，一层以苔青石、暖色火光区分路线，二层用冷蓝湿石和缓慢流动的 Mana 水面。

3D 底片改用线性采样，不再按像素量化颜色。16:9 下原生最高 1152×648、Web 最高 1024×576，小窗与超宽屏受实际尺寸和像素预算约束。场景文字全分辨率绘制并继承项目字体。战斗贴图许可见 [EFFECT_SOURCES.md](EFFECT_SOURCES.md)。

## 可选探索

闻风镇从城门沿弯曲的鹅卵石小路进入喷泉广场，再分叉到铁匠铺、药店和外围坊巷。小路宽 1.9–3.2 米，草地连续铺底并批量布置三种草模型；建筑朝向交错，北侧风车作为地标。区域图和街景共用曲线路径。城镇碰撞同时更新至 WebSocket 服务端；目前联机仍只开放城镇步行。

| 地区 | 点位 `(x,y)` |
| --- | --- |
| 闻风镇 | 铁匠铺 `blacksmith` `(8,-6)`，药剂店 `apothecary` `(-4,3)` |
| 失声回廊一层 | 晶石 `gem` `(15.5,-14)`，宝箱 `chest` `(-15,4)`，下行阶梯 `stairs` `(4.8,-0.7)` |
| 回廊深层 | 出生 `(-3,11)`，上行 `exit` `(-6,13)`，深层晶石 `gem_deep` `(-17,-7)`，深层宝箱 `chest_deep` `(16,-14)` |

一层保留记录、机关、两条路线和龙演出。二层是围绕高浓度 Mana 池的分岔环廊，西侧晶石、东北宝库可以探查；上行阶梯返回一层。二层不创建或更新魔物，也不读取一层剧情的演出标志。

## 林间小径

离线从闻风镇南门进入，依次往返秋日森径、巨木森径、巨木溪谷与白石庄园，不要求接取遗迹委托。每张地图的可行走范围边界为 **192 × 128 米**，按边界面积计算是闻风镇的 **4 倍**。四图共用道路笔触、暖光与冷荫，各自安排旧驿站、松林石圈、木桥与浅滩、庄园庭院与果园。每图有一只可绕行的林地小兽和一个可拾取的小宝箱；回头探索不会刷新小怪或宝箱，也不会推进遗迹委托。

### 本地 Three.js 预览

预览读取 Godot 直接导出的地图、点位和植被实例，不是另做一套布局。在仓库根目录执行（设 `$godot` 为本机 Godot 4.5 控制台程序的路径）：

```powershell
$output = Join-Path (Get-Location) 'Tools\TrailPreview\maps'
& $godot --headless --path .\Godot --editor --import
& $godot --headless --path .\Godot --script res://world/export_trails.gd -- $output
npm install --prefix .\Tools\TrailPreview
python -m http.server 48188 --bind 127.0.0.1 --directory .\Tools\TrailPreview
```

打开 `http://127.0.0.1:48188/`。可以切换四图、旋转缩放，或跳到入口、宝箱和小怪。预览不模拟战斗与拾取，游玩仍由 Godot 原生渲染。

## 验证与截图

在仓库根目录，用 Godot 4.5.1 先执行项目导入，再运行无需网络的场景预览：

```powershell
$godot = ".\Logs\Godot45\Godot_v4.5.1-stable_win64_console.exe"
& $godot --headless --path .\Godot --editor --import
& $godot --headless --path .\Godot --script res://tests/witch_rig_test.gd
& $godot --headless --path .\Godot --script res://tests/trails_test.gd
& $godot --headless --path .\Godot --script res://world/preview.gd --quit-after 550
& $godot --path .\Godot --script res://world/preview.gd --resolution 1280x720 --windowed --fixed-fps 30 --quit-after 550 -- --screenshots
```

最终截图在 `Logs\Godot45\world-*.png`：`crisp-town`、`town-breeze`（同机位风动对照）、`town-bend`、`shops`、`crisp-ruins`、`deep-mana`、`deep-vault`。龙素材是无动画轨的 GLB，演出采用飞入、侧倾、悬停与摄像机跟随。素材来源、分包许可和署名见 [ASSET_CREDITS.md](ASSET_CREDITS.md)。

用图形模式运行 `res://tests/trails_test.gd` 并在 `--` 后传入 `--screenshots`，可在同一目录生成四张 `trail-*.png`。

Godot 4.5.1 Windows OpenGL Compatibility 实测（60 Hz 模拟步进、位移折算至 720p）：走路横／纵峰值 2.39／1.57 px，跑步 3.76／2.49 px，停步 0.5 秒剩余 0.059 px，场景文字对照未晃镜头的锚点偏差为 0 px。同机位相隔 1 秒的画面中，草丛和树冠像素变化，作为静止对照的屋顶区域保持逐像素一致；这不是手机硬件帧率测试。
