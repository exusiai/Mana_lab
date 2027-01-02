# Manalab DM 适配器原型

此目录提供独立的 Ollama Chat 适配器和购买、观察、澄清意图的最小示例。它只输出行动提案，不执行交易或修改游戏状态。当前支持非流式 JSON 输出，尚未实现完整 DM 编排、上下文预算或游戏后端。

## 本地测试

需要 Node.js 22 或更高版本，无需安装第三方包。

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
