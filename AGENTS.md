# Manalab 项目开发规则与流程

## 📋 项目概述

**Manalab** (低语魔力遗迹) 是一款基于 Unity 6000.7.1f1 的 3D 战术 RPG 游戏，包含：
- 日式奇幻世界观设定
- Mana 魔法理论系统
- 角色成长与技能体系
- 回合制战斗机制
- 多人合作 Demo 版本

## 🎯 开发原则

### 核心优先级
1. **可玩性 > 完整性** - Demo 优先保证核心玩法流畅，而非功能堆砌
2. **技术债务最小化** - 避免过度设计，保持代码简洁可维护
3. **世界观一致性** - 所有新增内容必须符合现有设定文档
4. **渐进式开发** - 小步快跑，频繁提交，持续集成

### 技术选型约束
- **引擎**: Unity 6000.7.1f1 (固定版本)
- **语言**: C# (.NET 8+)
- **渲染管线**: Built-in Render Pipeline (URP 可选)
- **测试框架**: xUnit / NUnit
- **版本控制**: Git (见 `.gitignore` 规则)

## 🔄 开发流程

### 1. 任务规划阶段
```
┌─────────────────────────────────────────┐
│  阅读 AGENTS.md → 理解项目规则           │
│  查看 PROGRESS.md → 了解当前进度         │
│  查阅 ARCHITECTURE.md → 熟悉架构设计     │
│  识别待办任务 → 创建开发计划             │
└─────────────────────────────────────────┘
```

### 2. 编码阶段
```
┌─────────────────────────────────────────┐
│  创建新文件/修改现有代码                 │
│  编写单元测试 (如有)                     │
│  运行本地测试验证                        │
│  检查 git diff → 确认变更范围            │
└─────────────────────────────────────────┘
```

### 3. 提交阶段
```
┌─────────────────────────────────────────┐
│  更新 PROGRESS.md (记录当前进度)         │
│  运行完整测试套件                        │
│  创建 Git commit (见 Commit 规范)        │
│  检查 .gitignore → 确保无缓存/敏感信息   │
│  等待人工确认 → git push                │
└─────────────────────────────────────────┘
```

### 4. 验证阶段
```
┌─────────────────────────────────────────┐
│  Unity Play Mode 测试                    │
│  运行自动化测试脚本                      │
│  截图关键场景 (Logs/)                   │
│  更新文档 (README.md, CHANGELOG.md)     │
└─────────────────────────────────────────┘
```

## 📝 Commit 规范

### Commit Message 格式
```
<type>: <subject>

<body>

<footer>
```

### Type 枚举
- `feat`: 新功能
- `fix`: Bug 修复
- `docs`: 文档更新
- `style`: 代码格式调整
- `refactor`: 重构
- `perf`: 性能优化
- `test`: 测试相关
- `chore`: 构建/工具依赖

### Commit Message 示例
```
feat: expand original Ruins map with river, three NPCs and basket quest

- Add river environment with static water grid
- Implement three NPCs (Mia, Aqing, Amu) with dialogue system
- Create basket quest chain (accept → collect → deliver)
- Expand exploration range to x∈[-14,14], z∈[-20,22]

Related to: Issue #123
```

## 📂 文档管理

### 核心文档清单
| 文档 | 用途 | 更新时机 |
|------|------|----------|
| `AGENTS.md` | 开发规则与流程 | 项目规则变更时 |
| `ARCHITECTURE.md` | 系统架构设计 | 架构调整时 |
| `PROGRESS.md` | 进度追踪 | 每次提交后 |
| `README.md` | 项目说明 | 重大更新时 |
| `CHANGELOG.md` | 版本历史 | 发布新版本时 |

### 文档更新策略
- **AGENTS.md**: 仅在开发流程或规则变更时更新
- **ARCHITECTURE.md**: 架构调整、新增核心模块时更新
- **PROGRESS.md**: 每次完成开发任务后必须更新
- **README.md**: 重大功能发布或用户界面变更时更新

## 🔧 测试策略

### 自动化测试
1. **单元测试**: `Tools/Tests/EncounterTests.csproj`
2. **Play Mode 测试**: Unity Preview.Run
3. **构建验证**: `Tools/build.ps1`
4. **项目校验**: `Tools/validate.ps1`

### 测试执行命令
```powershell
# 单元测试
dotnet run --project .\Tools\Tests\EncounterTests.csproj

# Play Mode 检查 (不传 -quit)
& "<path-to-Unity.exe>" -batchmode -nographics \
  -projectPath . -executeMethod Preview.Run -logFile Logs\preview.log

# 项目结构校验
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tools\validate.ps1

# 构建 Windows x64
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tools\build.ps1 \
  -Editor "<path-to-Unity.exe>"
```

## 🚀 发布流程

### Demo 版本发布
1. **代码冻结**: 停止新功能开发，进入测试阶段
2. **运行完整测试**: 单元测试 + Play Mode + 手动测试
3. **构建可执行文件**: `Builds/Manalab3D/` 或 `Builds/ManalabLocal/`
4. **截图关键场景**: 旅行 UI、战斗 UI、角色模型等
5. **更新文档**: README.md, CHANGELOG.md
6. **创建 Release**: GitHub Release + 二进制文件

### CI/CD 建议 (可选)
- GitHub Actions: 自动构建 + 测试
- 触发条件: Push to main branch
- 输出：Windows x64 exe + 测试报告

## ⚠️ 注意事项

### .gitignore 规则
- **绝不提交**: Library/, Builds/, Logs/, Temp/
- **敏感信息**: 密钥、密码、本地配置
- **IDE 缓存**: .vscode/, .idea/, *.suo

### 性能优化
- 避免在 Play Mode 中频繁创建/销毁对象
- 合理使用 Object Pooling
- 监控内存使用 (Profiler)

### 团队协作
- 分支策略：feature/*, bugfix/*, release/*
- Code Review: 提交前 peer review
- 冲突解决：以最新 commit 为准，保留历史

## 📊 进度追踪

### PROGRESS.md 内容结构
```markdown
## 当前版本
- Version: X.X.X
- Date: YYYY-MM-DD
- Status: [ ] Alpha [ ] Beta [ ] Stable

## 已完成功能
- [列表]

## 进行中任务
- [列表]

## 待办事项
- [列表]

## 技术债务
- [列表]

## 下一步计划
- [列表]
```

## 🎓 学习资源

### 项目相关
- `Worldbuilding/` - 世界观文档
- `Assets/Scripts/` - 核心代码
- `README.md` - 快速入门

### 外部资源
- Unity Manual: https://docs.unity3d.com/Manual/
- C# Reference: https://learn.microsoft.com/dotnet/csharp/

---

**最后更新**: 2026-12-30
**维护者**: Manalab Development Team
