# Manalab DM 适配器原型

## GitHub Pages 试玩

发布后访问 https://exusiai.github.io/Mana_lab/dm/ 。手机与电脑均可使用快捷行动或输入文字。静态试玩采用浏览器本地存档和有限词汇的演示解析器，不连接 Qwen。清除浏览器数据会丢失存档，可通过「重新开始」重置。

本地 Node 服务仍可连接 Ollama。Pages 构建命令为 `node dm/scripts/build-pages.js <输出目录>`。现有 Godot 首页与 DM 页面一同发布。若从旧的联机分支再次部署 Pages，需同步更新该分支的工作流以保留 DM 页面。

此目录提供 Ollama Chat 适配器及单人城镇闭环。模型提出行动意图，游戏后端验证并更新 SQLite 状态，记录事件。模型叙事失败时使用事件生成文字。当前尚未实现完整 DM 编排或多人系统。

## 角色与上下文

输入「进行观察判定」会消耗 2 精神力，按照契约第 7 节暂定公式执行一次判定并记录事件。普通观察不掷骰。角色规则位于 `src/character-rules.js`，支持注入随机函数测试。

DM 服务默认使用 16000 的上下文预算，其中预留 2048 输出。可用 `DM_CONTEXT_LIMIT` 调整，上限为 64000。当前输入计数采用 UTF-8 字节和模板余量估算，尚未接入模型专用分词器，因此不能保证精确 Token 计数。适配层同时设置 Ollama 的上下文和输出限制，并检查模型报告的用量。

## 启动商店

需要 Node.js 22.13 或更高版本。进入 `dm` 目录后运行 `node server.js`，打开 http://127.0.0.1:3000 。默认使用有限词汇的离线演示适配器。设置 `OLLAMA_MODEL` 后重启即可使用 Ollama。也可设置 `OLLAMA_URL`、`PORT` 和 `DM_DB`。

数据默认保存在 `dm/data/demo.sqlite`。初始金币、商品和库存为演示配置。停止服务后删除该文件可重置演示。模型叙事可能有偏差，交易事件和状态面板是实际结果。此原型仅供本机单人测试。

## 城镇委托

玩家从商店出发，可输入「前往冒险者协会」「与维斯佩尔交谈」「接受委托」「前往遗迹入口」「调查石碑」「返回冒险者协会」「交付委托」。后端验证地点和委托状态，完成后发放一次奖励。地点和委托配置见 `src/town.js`。

## 本地测试

需要 Node.js 22.13 或更高版本，无需安装第三方包。也可直接运行 `node --test`。

~~~powershell
Set-Location dm
npm test
~~~

测试使用模拟响应，无需模型。真实模型验证请在安装并运行 Ollama 的电脑上执行。

## Qwen 实机验证

1. 获取包含本目录的 `Manalab-DM` 分支。进入仓库根目录。
2. 安装 Node.js 22+ 和 Ollama，启动 Ollama。用 `ollama list` 查看已安装模型，若没有则先用 `ollama pull <模型名>` 下载合适的 Qwen 模型。
3. 将下面的模型名替换为 `ollama list` 显示的完整名称。

~~~powershell
Set-Location dm
$env:OLLAMA_MODEL = "实际模型名"
# 默认使用本机 Ollama；如端口不同，可设置 OLLAMA_URL
npm test
npm run smoke -- "我想买两把铁剑。"
npm run smoke -- "我观察大厅。"
npm run smoke -- "帮我买那个。"
~~~

预期分别得到 buy_item（数量 2）、observe、clarify。结果是模型提案，尚未验证商店库存或金币。请记录模型名、Ollama 版本、输出及错误，并反馈给开发者。若失败，保留原始报错和复现输入。无需共享电脑访问权限。

实机验证可以异步完成，开发工作继续推进。模型输出质量与实际延迟仍待实测。
