# 场景素材许可与来源

除下述用户提供的角色模型与立绘外，截至 2027-01-01，本模块使用的现成 GLB 及其依赖贴图来自下列源包。下表按**具体源包**核验，同一行的每个文件适用该行许可。下列来源均为 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)（可商用、修改、再分发，无强制署名），作者署名为自愿保留。

除用户提供的角色模型和下述 KayKit 封包转换外，GLB/PNG 保持上游原文件内容；场景中的尺寸、位置、材质色调/采样、灯光、骨骼姿态和演出由 Godot 设置。

## KayKit — Medieval Hexagon Pack

林间小径的 `assets/kaykit/` 使用 Kay Lousberg 的 [Medieval Hexagon Pack 1.0](https://kaylousberg.itch.io/kaykit-medieval-hexagon)：木桶 `barrel`、水桶 `bucket_water`、木料 `resource_lumber`、手推车 `wheelbarrow`。这四件来自 [《林间集》固定版本的 KayKit 目录](https://github.com/duzi55/forest-journal-threejs/tree/6f7ff478607d377c9b8f54b955f53fd98f9823fa/library/kaykit)，按其[分包 CC0 声明](https://github.com/duzi55/forest-journal-threejs/blob/6f7ff478607d377c9b8f54b955f53fd98f9823fa/library/kaykit/LICENSE.txt)核验。把原 GLTF、BIN 和 `hexagons_medieval.png` 无损封装为 GLB，未复制站点代码、原画或未核实许可的场景资产。

## 用户提供的角色模型与立绘

`assets/women/Witch_rigged.glb` 由用户提供的 `Worldbuilding/images/Views/27a60fc0-626a-47fb-b059-f8f00fee0107.glb` 绑定骨骼后导出，非下表 Quaternius 资产。三个内嵌 JPEG 贴图的字节与源文件一致。`Worldbuilding/images/Views/Witch_rigged.blend` 是本地可编辑版本，`Tools/build_witch_rig.py` 可重建。

`assets/characters/` 中的 `redmale`、`bluemale`、`purple`、`cyan` 是用户提供的模型绑定骨骼后的导出；本地可编辑资产和验证说明位于 `Worldbuilding/images/Views/rigged_characters/`。`assets/portraits/` 的五张立绘复制自用户提供的 `Worldbuilding/images/Views/gesture/`。用户确认这些角色模型和立绘可在本项目中非商业再分发；它们不属于下表 CC0 资产，其具体许可条款尚未独立核验。上述本地源文件与工具未包含在试玩提交中。

回廊深层复用 `cave/template-wall-detail-a`、`castle/rocks-large`、`retro/wall-low` 与 `column-damaged`、`relics/Crystal1` 与 `Crystal3`、`dressing/Pedestal2`、`ruins/Chest`；闻风镇店面沿用 `village/Blacksmith`、`MarketStand_1` 和 `forest/plant`。地砖、Mana 水面、阶梯及店招增补为项目内生成的几何或着色器，不依赖新下载的图像或模型。

## Quaternius — Quaternius Showcase

具体包及目录映射由该固定版本的 [LICENSES.md](https://github.com/trebeljahr/quaternius-showcase/blob/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/LICENSES.md) 核对；Showcase 的 MIT 许可仅适用于网站代码。

| 本地 `assets/` 子目录 | CC0 原作者 / 源包与固定 GitHub 目录 | 文件（均为 `.glb`） |
| --- | --- | --- |
| `village` | Quaternius · [Medieval Village](https://quaternius.com/packs/medievalvillage.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/medieval_village_pack) | `Bags`, `Barrel`, `Bell_Tower`, `Bench_1`, `Blacksmith`, `Cart`, `Crate`, `Fence`, `Hay`, `House_1`, `House_2`, `House_3`, `Inn`, `MarketStand_1`, `MarketStand_2`, `Stable`, `Well` |
| `nature` | Quaternius · [Ultimate Nature](https://quaternius.com/packs/ultimatenature.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/nature_pack) | `BirchTree_Autumn_2`, `Bush_1`, `BushBerries_1`, `CommonTree_2`, `CommonTree_Autumn_3`, `Flowers`, `Grass`, `Grass_2`, `Grass_Short`, `PineTree_2`, `Rock_Moss_2` |
| `ruins` | Quaternius · [Medieval Dungeon](https://quaternius.com/packs/medievaldungeon.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/modular_dungeon_pack) | `Book_Open`, `Chest`, `Rock1`, `Rock3`, `Torch_wall` |
| `dressing` | Quaternius · [Modular Dungeons](https://quaternius.com/packs/modulardungeon.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/modular_dungeon_1) | `Arch`, `Pedestal2`, `Woodfire` |
| `relics` | Quaternius · [Ultimate RPG](https://quaternius.com/packs/ultimaterpg.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/rpg_items_pack) | `Crystal1`, `Crystal3` |
| `men` | Quaternius · [Ultimate Modular Men](https://quaternius.com/packs/ultimatemodularcharacters.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/modular_men) | `Adventurer`, `Farmer` |
| `women` | Quaternius · [Ultimate Modular Women](https://quaternius.com/packs/ultimatemodularwomen.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/modular_women) | `Adventurer`, `Medieval`（协会联络员） |
| `knight` | Quaternius · [Animated Knight](https://quaternius.com/packs/knightcharacter.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/single_knight_pack) | `KnightCharacter` |
| `animals` | Quaternius · [Ultimate Animated Animal](https://quaternius.com/packs/ultimateanimatedanimals.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/animals_pack) | `Wolf` |
| `mechanism` | Quaternius · [Platformer Game Kit](https://quaternius.com/packs/ultimateplatformer.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/platformer_game_pack) | `Lever` |

## Kenney — Medieval Assets Collection 与 Kenney Library

Medieval Assets Collection 的 [固定版本 CC0 分包许可](https://github.com/GeorgeQLe/assets-3d-medieval/tree/ce28cabc1229b4c0a9ac24a6d2e7704c70fc486a/LICENSES) 分别适用于 Castle Kit、Mini Dungeon、Mini Forest、Modular Cave Kit。Kenney Library 的 Fantasy Town Kit 与 Retro Fantasy Kit 同时核对作者官网各自的 CC0 声明及 [仓库许可](https://github.com/shorepine/kenney/blob/3694c6879e487c108f55677be7dd2ca75b07cc3b/LICENSE.txt)。

| 本地 `assets/` 子目录 | CC0 原作者 / 源包与固定 GitHub 目录 | 文件 |
| --- | --- | --- |
| `castle` | Kenney · [Castle Kit](https://kenney.nl/assets/castle-kit) · [GitHub](https://github.com/GeorgeQLe/assets-3d-medieval/tree/ce28cabc1229b4c0a9ac24a6d2e7704c70fc486a/assets/kenney/castle-kit/Models/GLB%20format) | `ground.glb`, `rocks-large.glb`, `tower-square.glb`, `wall.glb`, `Textures/colormap.png` |
| `dungeon` | Kenney · [Mini Dungeon](https://kenney.nl/assets/mini-dungeon) · [GitHub](https://github.com/GeorgeQLe/assets-3d-medieval/tree/ce28cabc1229b4c0a9ac24a6d2e7704c70fc486a/assets/kenney/mini-dungeon/Models/GLB%20format) | `column.glb`, `floor.glb`, `pot.glb`, `Textures/colormap.png` |
| `forest` | Kenney · [Mini Forest](https://kenney.nl/assets/mini-forest) · [GitHub](https://github.com/GeorgeQLe/assets-3d-medieval/tree/ce28cabc1229b4c0a9ac24a6d2e7704c70fc486a/assets/kenney/mini-forest/Models/GLB%20format) | `plant.glb`, `Textures/colormap.png` |
| `cave` | Kenney · [Modular Cave Kit](https://kenney.nl/assets/modular-cave-kit) · [GitHub](https://github.com/GeorgeQLe/assets-3d-medieval/tree/ce28cabc1229b4c0a9ac24a6d2e7704c70fc486a/assets/kenney/modular-cave-kit/Models/GLB%20format) | `template-floor-detail.glb`, `template-wall-detail-a.glb`, `Textures/colormap.png` |
| `streets` | Kenney · [Fantasy Town Kit](https://kenney.nl/assets/fantasy-town-kit) · [GitHub](https://github.com/shorepine/kenney/tree/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/fantasy-town) | `banner-green.glb`, `banner-red.glb`, `fountain-center.glb`, `fountain-round.glb`, `lantern.glb`, `road-curb.glb`, `windmill.glb`, `Textures/colormap.png` |
| `retro` | Kenney · [Retro Fantasy Kit](https://kenney.nl/assets/retro-fantasy-kit) · [GitHub](https://github.com/shorepine/kenney/tree/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/retro-fantasy) | `column-damaged.glb`, `floor-flat.glb`, `wall-gate.glb`, `wall-half.glb`, `wall-low.glb`, `Textures/cobblestone.png`, `Textures/cobblestoneAlternative.png` |

## Poly Haven

闻风镇石路使用 Rob Tuytel 的 [Cobblestone Floor 13](https://polyhaven.com/a/cobblestone_floor_13)（CC0 1.0）1K 漫反射图 `streets/cobblestone_floor_13_diff_1k.jpg`。文件与[作者分发清单](https://api.polyhaven.com/files/cobblestone_floor_13)的 MD5 一致：`aea37dd306c2738bbe7eae4a5080c57b`。

## Quaternius — Free Low Poly Models

`assets/creatures/low-poly-fantasy-dragon.glb`：Quaternius 的 [Animated Monster Pack](https://quaternius.com/packs/animatedmonster.html)，CC0 1.0；见固定版本 [逐模型清单](https://github.com/mintdotgg/free-low-poly-models/blob/b16f83236eb16bb46475df258e17aa12dff96bef/models.json)、[许可](https://github.com/mintdotgg/free-low-poly-models/blob/b16f83236eb16bb46475df258e17aa12dff96bef/LICENSE)与 [GLB](https://github.com/mintdotgg/free-low-poly-models/blob/b16f83236eb16bb46475df258e17aa12dff96bef/glb/low-poly-fantasy-dragon.glb)。此分发版本无动画曲线，仅做整模飞行运镜。

## 旧角色与动作资源 — Quaternius

以下均为 Quaternius 的 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) 素材，可商用、修改和再分发，无强制署名；已核对各作者包页的许可、固定版本 [分包清单](https://github.com/trebeljahr/quaternius-showcase/blob/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/LICENSES.md)及每个 GLB 的 Git blob 哈希。GLB 原样保留，贴图内嵌。

| 本地 `assets/` 子目录 | 源包与固定 GitHub 目录 | 文件与用途 |
| --- | --- | --- |
| `men` | [Ultimate Modular Men](https://quaternius.com/packs/ultimatemodularcharacters.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/modular_men) | `Adventurer.glb`、`Farmer.glb`、`King.glb`（旧名册资源；部分仍用于场景人物） |
| `women` | [Ultimate Modular Women](https://quaternius.com/packs/ultimatemodularwomen.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/modular_women) | `Adventurer.glb`、`Medieval.glb`、`Witch.glb`（旧名册资源；部分仍用于场景人物） |
| `locomotion` | [Cyberpunk Game Kit](https://quaternius.com/packs/cyberpunkgamekit.html) · [GitHub](https://github.com/trebeljahr/quaternius-showcase/blob/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb/cyberpunk_pack/Character.glb) | `Character.glb`（旧名册动作源，当前名册不使用） |

当前五名旅人均使用自己的骨骼与动作，不再使用上表动作源；角色按原脚底高度适配身高，不额外调整原材质或头部比例。
