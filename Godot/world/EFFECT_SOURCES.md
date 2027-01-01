# 战斗特效素材

素材来源为契约 §9 中 Kenney Castle Kit 所链接的 [Kenney GitHub 仓库](https://github.com/shorepine/kenney)。实际取用的是该仓库内单独的 [Particle Pack 透明 PNG 目录（固定版本）](https://github.com/shorepine/kenney/tree/3694c6879e487c108f55677be7dd2ca75b07cc3b/2d/Particle%20Pack/PNG%20%28Transparent%29)，许可依据为 [Kenney Particle Pack 官方页面](https://kenney.nl/assets/particle-pack)明确标注的 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)（可商用、修改及再分发，无强制署名；自愿署名 Kenney）。

| `assets/effects/` 文件 | 用途 |
| --- | --- |
| `magic_05.png` | 「牵风式」的飞行亮点与残影、近战落点闪光 |
| `slash_02.png` | 近战挥击弧光 |
| `twirl_02.png` | 「牵风式」命中位置的风旋 |

PNG 保持上游原文件。§9 的 Quaternius Showcase 未发现适用的现成法术、投射物或挥击特效；其他仓库中的法杖、法术书等道具模型并非特效。因此使用上述已有贴图，运动、颜色、缩放和淡出均由 Godot 的 `Sprite3D` 和场景逻辑设置，没有新绘贴图或模型。
