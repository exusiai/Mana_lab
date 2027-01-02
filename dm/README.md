# Manalab DM 适配器原型

此目录提供 Ollama Chat 适配器及单人商店闭环。模型提出购买意图，游戏后端验证并更新 SQLite 中的钱包、库存和背包，记录交易事件。模型叙事失败时使用事件生成文字。当前尚未实现完整 DM 编排、64K 上下文预算或多人系统。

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
