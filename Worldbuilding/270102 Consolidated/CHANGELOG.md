# 变更日志

## 2027-01-01　整合版初始创建

**操作者**：Claude（受 Tony Wang 指示）
**范围**：仅**新建**文件夹 `Worldbuilding\Manalab-Consolidated\` 及其中 20 个 `.md` 文件。**未修改、移动或删除**上级目录中任何原始文件（含 `images/`、`objs/`）。

### 新建文件
| 文件 | 原因 / 来源 |
|---|---|
| `00-README.md` | 索引、读取规则、约定、术语、原文对照 |
| `01-world-modern.md` | ← `现代世界观设定.txt` |
| `02-mana-magic.md` | ← `mana-settings` + `secret-history.md` 第二部分 + `现代世界观设定.txt` §6–7（合并去重） |
| `03-character-progression.md` | ← `Manalab角色属性成长与技能系统`（§12–13 移至 09） |
| `04-action-resolution-combat.md` | ← `battle-explore` |
| `05-weapons.md` | ← `Manalab — 武器系统设计总结` |
| `06-resources-equipment.md` | ← `equipment` |
| `07-inventory-backpack.md` | ← `inventory-backpack-equipment` |
| `08-monsters.md` | ← `monsters-settings` |
| `09-exploration-dungeon.md` | ← `dungeon-settings` + 角色系统文档 §12–13 |
| `10-adventurers-guild.md` | ← `guild-system` |
| `11-economy-trade.md` | ← `economy-trading.md` |
| `12-living-crafting.md` | ← `living-system` |
| `13-society-npc-time.md` | ← `living-social-system` + `npc-settings` |
| `14-quest-narrative.md` | ← `quest-system.md` |
| `15-demo-spec.md` | ← `demo-prompt`（仅设计决定） |
| `80-open-issues.md` | 整合中发现的冲突、歧义、来源缺陷、待定索引 |
| `90-secret-history-SPOILER.md` | ← `secret-history.md`（远古历史部分） |
| `91-main-story-SPOILER.md` | ← `Main-story` |
| `CHANGELOG.md` | 本文件 |

### 整合者做出的判断（需作者知悉）
1. **公式符号还原**（03 §4、04 §2/§4、06 §3）：原文变量符号丢失，按说明文字顺序还原并标注 `[⚠]`。
2. **冲突不消解**：C1–C12、C15 的两方说法均保留（见 80）。
3. **术语统一**：魔力运用上限统一写作 Mana Throughput Capacity（来源之一误写为 Mana Capacity）。
4. **`demo-prompt` 取舍**：它是任务提示词，只提取设计决定；引擎评估、工作量估算、交付格式等留在原文件。
5. **`continental-history.md`**：仅含标题，无内容，未整合。
6. **`images/`、`objs/`**：未读取、未处理。
7. **保密分级**：90、91 加入访问约束头部（依据原文作者的保密要求）。

### 未做的事
未补完任何待定项；未新增任何设定；未裁决任何冲突。

### 建议的后续步骤
- 作者审阅 `80-open-issues.md`，优先裁定高优先级项：C1（货币）、C2（装备负重）、C3（自身 Mana 储量）、C7（艾尔文）。
- 核对公式符号（C13）。
- 确认后，是否将原始文件移入归档子文件夹，由作者决定（本次未动）。

## 2027-01-02 新增设定整合

- 合并地理生态至 01、02，保留四大陆与 Mana 地理机制。
- 合并 Mana 研究与应用登记至 02，补充 03 的系统分工。
- 新建 16 受伤恢复，更新 06、08、09 的关联。
- 根据 80 作者答复更新 C1–C3，记录 C16、C17 待定边界。
- 原始文件保留。

## 2027-01-01 作者裁定更新

依据作者 13 条答复更新 01、02、03、10、13、15、90、91 和 80，统一中文术语。明确独立登记、易形储能条件、灾变与大陆漂移关系、人物名称及协会接单规则。灾变正式名称与公式还原仍待确认。

## 作者确认更新

灾变正式命名为“崩坏”，同步相关文档及 80-C5。补充行动判定各层的关系，保留难度映射待定。

## 行动判定补充

根据作者说明更新 04、09、80-C10。明确基础参考区间、难度参考值、熟练度修正与 DM 的语义裁定。具体函数与分档边界保留待定。
