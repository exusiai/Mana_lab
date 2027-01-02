# Manalab DM 的 VTT 复用方向

## 定位

长期产品具有聊天、角色、物品、任务、地图、频道和多人协作，适合评估完整 VTT 宿主。此前选择轻量原型是为了尽快验证 AI DM 与权威规则闭环。后续应把宿主复用作为正式选项，避免持续重复开发通用界面。

## 候选

| 项目 | 适用价值 | 待验证事项 |
| --- | --- | --- |
| [Foundry VTT](https://foundryvtt.com/article/system-development/) | 成熟的场景、角色、聊天和系统扩展生态 | 已排除，需购买许可，且[官方核心不支持移动设备](https://foundryvtt.com/article/faq/)。 |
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

## 免费方案优先与 Ogres 源码核对

用户优先选择无软件购买费用的方案。Foundry 需要购买许可，暂排除。自托管仍可能产生服务器费用。

[Ogres](https://ogres.app/) 免费开源，[代码](https://github.com/samcf/ogres) 使用 AGPL-3.0-only。核对版本 `d51350c318d8b9c68fa83b411142116d7da93637`。其场景、标记、先攻和响应式桌面值得参考。客户端使用 ClojureScript、DataScript 和 React 相关组件，服务端使用 Clojure，实时消息使用 Transit。现有 Manalab JavaScript 规则难以直接作为其原生模块引入。

Ogres 的房间实现以主持端为房主，房主离开时删除房间。其本地数据模式与 Manalab 的权威持久化状态需要进一步协调。当前源码中未发现通用聊天组件；角色、AI 行动和频道仍需适配。

官方容器构建使用 Java 21 和 Clojure 工具链。本机仅找到 Java 8，未找到 Docker 或 Clojure，因此此次完成源码核对，尚未启动 Ogres。AGPL 对修改后通过网络使用的版本有提供相应源代码的要求，具体组合方式需按许可证条款评估。

优先试验 Tableloom 的系统模块。Ogres 可作为地图与先攻交互参考，若希望采用整套宿主，需先评估 ClojureScript 维护和许可成本。

## Tableloom 原生前端接入原型

优先保留 Tableloom 的 React 桌面、文档面板、聊天和会话服务，在其系统模块中挂载 Manalab 角色与城镇面板。原型位于 `dm/experiments/tableloom/`，安装脚本复用现有游戏规则，无需维护一份规则副本。

已在 Tableloom 固定版本完成类型检查和 Web、服务端构建。通过真实文档动作购买物品并重新打开 SQLite，确认余额持久化。脚本也已在干净的固定版本工作树上验证可安装。

当前面板提供地点移动、购买、委托和观察判定。每个文档暂存一份独立游戏状态。AI DM 桥接、聊天事件展示、共享城镇状态及手机聊天布局尚未接入，手机实际操作体验也尚未验证。

### 本地复现

需要 Node 24、Git 和 npm。以下 PowerShell 命令中的 `$mana` 指向 Mana_lab 仓库，`$tableloom` 应为尚不存在的临时目录。

```powershell
$mana = "C:\\Codex\\Mana-lab\\Mana_lab"
$tableloom = Join-Path $env:TEMP ("tableloom-" + [guid]::NewGuid())
git clone https://github.com/daeken/Tableloom.git $tableloom
git -C $tableloom checkout 6081380f1c38f3192e4a8cf2d524b5e85214579a
node "$mana\\dm\\experiments\\install-tableloom-overlay.js" $tableloom
Set-Location $tableloom
npm ci
npm run typecheck
node --import tsx --test apps/server/src/manalab-probe.test.ts
npm run build
npm start
```

打开终端显示的本机地址，完成主持人初始化后，将战役系统设为 Manalab DM，再在文档面板创建记录。此服务需要 Node，无法直接运行在 GitHub Pages 上。安装脚本只用于固定版本的临时工作树。

后续优先在这个宿主内验证手机聊天与角色面板的实际体验，再接入现有 DM 意图解析和事件回传。若移动端改造成本过高，可继续使用已有 Pages 试玩入口。共享状态和频道权限需要在多人试玩前完成。
