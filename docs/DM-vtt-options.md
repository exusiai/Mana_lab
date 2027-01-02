# Manalab DM 的 VTT 复用方向

## 定位

长期产品具有聊天、角色、物品、任务、地图、频道和多人协作，适合评估完整 VTT 宿主。此前选择轻量原型是为了尽快验证 AI DM 与权威规则闭环。后续应把宿主复用作为正式选项，避免持续重复开发通用界面。

## 候选

| 项目 | 适用价值 | 待验证事项 |
| --- | --- | --- |
| [Foundry VTT](https://foundryvtt.com/article/system-development/) | 成熟的场景、角色、聊天和系统扩展生态 | [官方核心不支持移动设备](https://foundryvtt.com/article/faq/)，需要购买并自行托管。评估自定义系统和 DM 服务接入成本。 |
| [VE Mobile](https://foundryvtt.com/packages/ve-mobile) | Foundry 的触控界面模块 | [项目说明](https://github.com/Silvestrae/ve-mobile)列出的系统主要为 D&D5e/PF2e，需验证 Manalab 自定义系统能否适配。 |
| [Ogres](https://github.com/samcf/ogres) | 开源网页 VTT，项目说明支持手机和平板响应式布局 | AGPL-3.0。评估代码许可要求、聊天与角色界面的可拆分性，以及规则替换成本。 |
| [Tableloom](https://github.com/daeken/Tableloom) | MIT 许可，面向可扩展系统的网页 VTT | 项目仍有待验证事项。先验证手机体验和扩展接口，再考虑引入。 |
| [Quest Portal](https://www.questportal.com/) | iOS/Android 和网页端，角色面板与 AI 助手可参考 | 托管产品。尚未确认可嵌入自有权威后端，优先作为交互参考。 |

## 下一步评估

用同一个购买与委托场景比较宿主接入所需工作，重点检查自定义角色规则、AI 行动提案与事件回传、手机聊天及频道体验。记录代码复用范围、部署成本、许可和维护成本。现阶段没有完成这些宿主的集成试验。

## Tableloom 小规模测试

测试源码版本 [6081380](https://github.com/daeken/Tableloom/tree/6081380f1c38f3192e4a8cf2d524b5e85214579a)，MIT。

- 使用 Node 24 安装依赖，分别构建 Web 和服务端。服务在本机启动，首页返回 HTTP 200。
- 通过实际 SDK 的 `defineSystem` 和 `defineDocumentAction` 注册购买动作，复用 Manalab 游戏规则，验证购买后的钱包与背包。
- 使用 Tableloom 聊天和文档格式验证事件及角色数据。其聊天格式目前区分 public/gm，个人和小队频道需要扩展。
- 尚未完成实时会话中的动作持久化、移动端界面或 Ollama 编排集成。此次没有引入第三方源码到项目。

结论是 SDK 有直接复用价值，完整宿主值得继续做一次可玩的集成试验。其现成模块仍是脚手架，已有 UI 以 React/Pixi 战术桌面为中心。接入需实现 Manalab 系统模块、DM 行动桥接及移动聊天布局。自托管服务需要运行 Node，无法直接部署到 GitHub Pages。当前网页试玩应继续保留。

复现测试时，在上述版本的 Tableloom 仓库内运行 `npm ci`，然后执行 `node --import tsx <Mana_lab绝对路径>/dm/experiments/tableloom-probe.js <Tableloom绝对路径>`。需要 Node 24。
