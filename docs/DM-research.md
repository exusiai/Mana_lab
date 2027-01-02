# Manalab DM 技术研究与开发方向

## 目标与范围

依据仓库外的 DMdev.txt，优先建设网页 AI 主持人和确定性游戏后端。现有 Godot 与 Node 房间服务属于独立试玩成果。保留它们，后续按需复用房间、移动和重连经验。现阶段不迁移整个 Godot 客户端，也不扩展实时移动联机。

## 候选系统

| 候选 | 可用价值 | 初步决定 |
| --- | --- | --- |
| [Foundry Simple Worldbuilding](https://github.com/foundryvtt/worldbuilding) | 可配置角色和物品模板，MIT 代码许可 | 优先参考数据组织。依赖 Foundry，暂不作为独立后端引入。 |
| [Foundry dnd5e](https://github.com/foundryvtt/dnd5e) | 角色、物品、骰子和规则自动化 | 参考职责划分。规则与 Manalab 不同，移植成本可能高。代码与内容授权需分别核实。 |
| [Foundry PF2e](https://github.com/foundryvtt/pf2e) | 丰富的规则自动化，Apache-2.0 代码许可 | 参考规则执行与数据组织，暂不采用其规则。内容授权另行核查。 |
| [OpenAxiom](https://github.com/JDRedding/open-axiom) | 通用桌面 RPG 规则设计 | 规则设计参考，尚无证据证明可直接作为服务端库接入。 |

[Foundry 系统开发说明](https://foundryvtt.com/article/system-development/)说明系统建立在其 Document 和数据模型 API 上。采用 Foundry 整个平台与独立网页产品的部署及授权条件不同。当前尚未完成所有候选的源码级适配估算，不能据此承诺直接复用。

## 通用组件

- [Ollama 结构化输出](https://github.com/ollama/ollama/blob/main/docs/capabilities/structured-outputs.mdx)支持 JSON Schema。优先通过独立 Provider 接入，模型及参数配置化，输出仍由应用验证。
- [RPG Dice Roller](https://dice-roller.github.io/documentation/guide/usage.html)提供骰式和结果记录，可用于标准骰式。Manalab 的区间抽样、熟练度和外部难度需要自己的规则层。
- [RANDSUM](https://github.com/RANDSUM/randsum)提供 TypeScript 骰式库及可注入随机函数，项目说明采用 MIT。与 RPG Dice Roller 比较后再选，简单均匀区间抽样不必引入骰式解析器。
- Web 聊天组件、数据库和迁移工具在确定前端及后端栈时再比较。优先考虑现有 Node 经验，避免为复用移动服务而强制沿用其协议。

## 推荐实施顺序

1. 对照 `contracts/contract.md` 和世界观文档，整理已确定规则、待定公式及最小场景所需字段。现有 `Godot/game/rules.gd` 可作规则实现参考，逐项确认与最新规则一致。
2. 对角色、物品、一次判定做小范围适配评估。优先复用合适的成熟组件，保留 Manalab 自己的规则和权威状态接口。记录许可、改造范围和取舍。
3. 确定模块接口后实现最小网页、游戏状态存储和确定性行动执行，再接 Ollama DM 适配层。上下文总量包含输出预留且不超过 64K，按模型能力核算。
4. 用购买物品或调查场景验证自然语言、结构化请求、后端执行、事件记录和结果叙事的闭环。开发前只做必要的接口可行性试验，完整闭环在最小实现后验证。
5. 单人闭环稳定后再扩展频道、分组、可见性和时间协调；多人房间服务与移动同步按需评估复用。

## 待确认

部分属性映射、判定区间和伤害公式仍待确定。原型中如需临时数值，应明确标注并与正式规则分离。技术栈、数据库和具体接口尚未最终确定。
