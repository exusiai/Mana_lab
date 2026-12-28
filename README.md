# Mana / Frontier — Whispering Mana Ruins

## 中文试玩

本地女 NPC：如果项目的 `Library` 中保留了用户提供的指定 PMX 压缩包，编辑器和项目下的 Windows 版会在运行时读取它。压缩包不随 Git 或构建分发，移走压缩包后恢复原创法师。清理 Unity 缓存前请另行备份自己的原文件。

旅人移动时按实际距离迈步，停下后回到站姿。林间光照使用 Unity 内置渲染管线、树冠投影、景深方向上的光束和高光泛光。

运行 `Builds\ManaFrontier.exe`。左键点击地面移动，Q / E 旋转，滚轮缩放，V 切换战术视角，Tab 打开术式工坊，空格结束回合，R 重新开始。界面使用系统中文字体，Windows 建议安装微软雅黑。

靠近石门，选择「解封魔晶」以提高魔力浓度。战斗中选择「炽焰火球」「疾风推击」或「生命愈合」，设置阶数后点击「施法」。火球伤害守卫，风推拉开距离，治疗作用于自己。击败守卫后前往祭坛。

`Preview.Run` 在图形模式下会把角色正面、面部和三种法术的渲染图写入 `Logs`。从本项目的 `Builds` 目录运行 `ManaFrontier.exe -frontierPreview` 可截取包含界面的 `Logs/TravelUI.png` 和 `Logs/SpellUI.png`，随后自动退出。

## Overview
**Mana / Frontier** is a Unity `6000.7.1f1` 3D tactical encounter prototype set in the Whispering Mana Ruins—a **Japanese anime-inspired medieval European fantasy travel setting** framed from a closer eye-level perspective camera with visible sky (with a toggleable tactical orthographic view). You explore a forest pass, manage ambient mana density via a gate crystal, engage the Warden in turn-based tactical combat, and awaken the shrine altar.

- **Unity Version**: `6000.7.1f1` (`ProjectSettings/ProjectVersion.txt`)
- **Main Scene**: `Assets/Scenes/Ruins.unity`
- **Windows x64 Build**: `Builds/ManaFrontier.exe`

### Running in Unity Editor
1. Open the project in Unity `6000.7.1f1`.
2. Open `Assets/Scenes/Ruins.unity` in the Project window.
3. Press **Play** in the Unity Editor toolbar.

---

## Controls & Playthrough

### Controls
| Input | Action |
|---|---|
| **Left Click (ground)** | Move hero to clicked ground point (clamped to `x ∈ [-7, 7]`, `z ∈ [-11, 14]`; sky clicks do nothing) |
| **Q / E** | Rotate camera yaw |
| **Mouse Wheel** | Zoom camera (`4`–`9`m in perspective, `5`–`12` orthographic size in tactical) |
| **V** | Toggle camera between eye-level perspective (default: FOV `52`, yaw `0°`, pitch `7°`, `6m` behind hero) and tactical orthographic (yaw `25°`, pitch `43°`, size `8`) |
| **Tab** | Toggle Spell Lab (`Transformation / Fireball`, `Motion / Wind push`, `Life / Heal`; Power `I`–`III`) |
| **Space** | End turn (during combat) |
| **R** | Restart scene |

### Playthrough (`Assets/Scripts/Ruins.cs`)
1. **Cedar Pass**: Start at `(0, 0, -9)` and follow the stone path north toward the Gate `(0, 0, 0)`. (Stepping west into `x < -4` enters the depleted *Hollow* with density `2`; `z >= 4` is the *Inner shrine* with density `8`; default *Cedar pass* is `5`.)
2. **Nagi & Gate Crystal**: Near `Mage` `(-2, 0, -7)`, click **Talk to Nagi** for field notes. Near `Crystal` `(1.7, 0, -1)`, click **Open crystal** to unseal it and raise local `Density` for higher-power spells, or **Shatter** to release all stored mana into the ambient cloud at once.
3. **Warden Encounter**: Moving within `7m` of `Guardian` `(0, 0, 5)` starts turn-based combat (`1d20 + Agility` initiative).
   - Spend **AP** (3/turn), **Move** (`5.0 + Agility * 0.5` m/turn), and **Stamina** (20 max, regenerates `2 + Willpower / 2` per turn).
   - Use **Sword** (`MeleeRange` `2.5m`, 1 AP, 2 Stamina) or **Cast** (`CastRange` `12m`, 1 AP in combat, `1 + 2 * power` Stamina; requires `Density >= (3 * power - 1) / Efficiency`, `power + principle <= Control`, and `reqDensity <= Throughput`).
   - Click **End turn** (or press `Space`) to trigger the Warden's turn (`EnemyAttackRange` `4.0m`).
4. **Awaken Shrine**: Once the Warden's HP reaches `0`, approach `Altar` `(0, 0, 11)` within `3m` and click **Activate shrine** to complete the demo.

---

## Tooling & Commands

### 1. Project Validation
Checks scene, scripts (`Frontier.cs`, `Encounter.cs`, `FrontierBuild.cs`), `Packages/manifest.json`, `ProjectSettings/ProjectVersion.txt`, generated FBX models, and `.gitignore` rules:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tools\validate.ps1
```

### 2. Automated Play Mode Check (`Preview.Run`)
Runs `Preview.Run` in Unity batchmode to verify movement, camera follow, crystal mechanics, spell casting, combat victory, and altar activation. **Do not pass `-quit`**—`Preview.Run` enters Play Mode asynchronously and calls `EditorApplication.Exit(0)` / `Exit(1)` when `CheckJourney()` finishes:
```powershell
& "<path-to-Unity.exe>" -batchmode -nographics -projectPath . -executeMethod Preview.Run -logFile Logs\preview.log
```

### 3. Windows x64 Build
Builds `Assets/Scenes/Ruins.unity` to `Builds/ManaFrontier.exe` via `FrontierBuild.BuildWindows64`:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tools\build.ps1 -Editor "<path-to-Unity.exe>"
```

### 4. .NET 10 Encounter Tests
Runs standalone deterministic unit tests against `Assets/Scripts/Encounter.cs`:
```powershell
dotnet run --project .\Tools\Tests\EncounterTests.csproj
```

### 5. Blender 5.3 Model Regeneration
Keep `detail.py` beside the generator. It builds the layered hair, embroidered cloaks, leaf sprays and segmented stone arch. To inspect the result, run `Preview.Run` without `-nographics`: the two camera views are saved to `Logs/Forest.png` and `Logs/Tactical.png` without HUD overlays.

Regenerates `Tools/Art/ManaLab_Models.blend` and exports all FBX assets to `Assets/Resources/Models/`:
```powershell
blender --background --python .\Tools\Art\generate_models.py
```

---

## Integration Contracts

### Asset Names & Pivots (`Assets/Resources/Models/*.fbx`)
- **Required FBX names** (12 resources loaded via `Resources.Load<GameObject>("Models/" + name)`):
  `Hero`, `Mage`, `Guardian`, `Crystal`, `Altar`, `Gate`, `Lantern`, `Pillar`, `Tree`, `Fir`, `Cottage`, `Flowers`
- **Pivot & Export Contract** (`Tools/Art/generate_models.py`):
  - Metric units (`scale_length = 1.0`), triangulated meshes, `-Z` forward, `Y` up (`bake_space_transform=True`).
  - Each model is exported individually at origin `(0, 0, 0)` with its lowest vertex grounded at `z = 0` (`min_z` shifted to `0`).
  - If an FBX is missing at runtime, `Frontier.Model` falls back to a primitive cube placeholder.

### `Encounter` (`Assets/Scripts/Encounter.cs`)
- Pure C# rules engine with no `UnityEngine` dependency (shared directly by Unity and `Tools/Tests/EncounterTests.csproj`).
- Deterministic RNG via `Seed` / `SetSeed(int)`.
- Core API: `Tick(seconds, baseDensity, crystalDistance, crystalAmbient)`, `Toggle()`, `Break()`, `Begin()`, `EndTurn(distance)`, `SpendMove(meters)`, `Attack(distance)`, `Cast(principle, power, distance)`, `Preview(principle, power)`.

### `Frontier` (`Assets/Scripts/Frontier.cs` + `Assets/Scripts/Landscape.cs` + `Assets/Scripts/Ruins.cs`)
- `partial class Frontier : MonoBehaviour`:
  - `Frontier.cs`: camera (`Survey`), `Resources.Load` model spawning, click-to-move `Navigate(Vector3)` and `Advance(float dt)`.
  - `Landscape.cs` (`Frontier.Landscape`): dawn lighting, forest approach, and road layout.
  - `Ruins.cs`: `Encounter rules`, `SetupEncounter()`, `Sense(float dt)`, `HandleEncounter(ref bool blocked)`, `LimitMove(ref float step)`, `AfterMove(float meters)`, `EnemyTurn()`, `Cast()`, `Release()`, `Activate()`, and `OnGUI()`.

---

## Limitations
- Single-scene vertical slice (`Assets/Scenes/Ruins.unity`) with one encounter (Warden), no audio, and no save/load persistence.
- HUD uses immediate-mode `OnGUI` scaled against a `1100x680` reference resolution.
- `Tools/Tests/EncounterTests.csproj` validates `Encounter.cs` in isolation; runtime Unity behavior is covered by `Preview.Run` (`Assets/Editor/Preview.cs` + `Assets/Scripts/JourneyCheck.cs`).
- Automated Play Mode (`Preview.Run`) requires omitting `-quit` so Unity does not exit before entering Play Mode.
