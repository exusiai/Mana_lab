# Manalab 三人联机（Godot 4.5）

`session.gd` 是主程序实例化的联机会话。无需插件或后端常驻游戏进程。没有配置时，创建/加入会给出明确提示并返回主菜单；离线游戏由 `game` 提供。

## 配置（仅供配置者操作）

1. 为 Demo 准备单独的 Supabase 项目，在 Auth 中开启 **Anonymous Sign-Ins**。匿名登录不是数据库的 `anon` 角色：登录后使用所属用户的 JWT 和 `authenticated` 角色。互联网公开测试前应自行评估 Auth 限流、机器人注册和验证码；当前客户端没有 CAPTCHA 输入。
2. 在该项目应用 `migrations/001_manalab_rooms.sql`，使用默认 Supabase 数据库管理员。此事务创建 `public.ml_*` 房间表/RPC 和 `realtime.messages` 策略，依赖已有的 `auth.uid()`、`realtime.topic()`、`realtime.send()`；无需把游戏表加入 Postgres Changes publication。
3. 在 Realtime Settings 禁用 **Allow public access**。客户端只加入 `ml-room:<UUID>` 私有频道；SQL 策略要求房间成员身份，允许成员发送 Presence，但不允许客户端发送该频道的 Broadcast。部署前核对本项目已有的非 Manalab 策略。
4. 启动各 Godot 实例前，在各自环境中设置以下变量。只用公开 publishable key（也兼容旧 `anon` JWT）；**不要**使用或提交 `service_role`、secret key、数据库密码。客户端拒绝这些密钥格式，不写会话令牌到磁盘。除本机回环测试外，URL 必须使用 HTTPS。

```powershell
$env:MANALAB_SUPABASE_URL = "https://<project-ref>.supabase.co"
$env:MANALAB_SUPABASE_PUBLISHABLE_KEY = "<public-publishable-key>"
# 可选：轮询间隔（秒，默认 0.25，允许 0.1–1；房主 tick 至少间隔 0.5 秒）
$env:MANALAB_NET_INTERVAL = "0.25"
# 可选：单次 HTTP/Realtime 建连超时与退避上限（秒，默认 6，允许 2–10）
$env:MANALAB_NET_TIMEOUT = "6"
& "<Godot-4.5-console.exe>" --path .\Godot
```

## 房间和一致性

- 房主创建八位邀请码，直到房主发布初始城镇快照才开放新成员加入。房间最多三人，新成员在城镇、没有切区确认时加入；已经加入的成员可以在任何区域恢复。邀请码用于邀请，不替代 Auth/RLS；不应公开传播。
- `submit()` 发送 UUID、快照版本及行动，数据库只接受由 JWT 确定的本人身份。Host 取得按顺序排列的队列，用 `game/rules.gd` 纯函数处理；请求结果、快照版本、乱数/任务状态在同一事务提交。关键行动仍使用提交时看到的版本，发生冲突须由玩家重试。连续移动在发送前读取最新快照，只有已确认未生效的版本冲突才有限重试；区域、切区投票、战斗回合或会话中断变化会丢弃旧移动。提交结果不明确时保持同一提交 UUID，不重复生效。位置和界面只显示已提交快照。此修复无需重新执行 SQL 迁移；建议房主和成员使用同一新版客户端。
- Host 在出口通过 `travel` 发起投票，其他在线成员看到提示后同样提交 `travel`，无需站在出口。投票期间暂停规则推进；数据库再次校验该轮票及所有在线成员，区域统一提交。30 秒未通过即取消。全队濒死触发的规则性医院转送不属于自愿切区。
- 在线以 Postgres 最近的心跳为准，租约约 10 秒；Presence 用于实时提示，不信任对方上报的身份或在线声明。Host 或后端异常时保留最后一次提交，暂停并自动退避重试；也可按重连。临时断线保留原身份/角色，原房主回来才继续，没有房主迁移或离线收益。断线玩家的回合等待其恢复；关闭进程会丢失内存中的匿名身份，不能在新进程接管原角色。主动离开需后端确认：成员释放席位，房主离开关闭房间。
- 房主为 Demo 受信任的客户端，不是反作弊的可信服务器。无自动清理房间、请求历史或匿名用户；测试项目需由配置者规划保留期和配额。

## 本地验证（不使用 Supabase 凭据）

从仓库根目录运行。Node 18+、Godot 4.5 及仅供测试使用的两个依赖：

```powershell
npm install --prefix .\Logs\NetTestRunner --no-save @electric-sql/pglite@0.3.15 ws@8.18.3
$env:NODE_PATH = (Resolve-Path .\Logs\NetTestRunner\node_modules).Path
node .\Godot\net\tests\loopback.cjs "<Godot-4.5-console.exe>"
```

该命令以合成身份运行实际 SQL，用三个 Godot 会话连接回环 Auth/REST/Realtime 协议替身。先用最小规则替身验证权限、容量、并发拾取去重、暂停和重连；再用实际 `game/rules.gd` 注入约 50–78ms RPC 往返延迟和一次提交回执丢失，验证房主/成员连续移动、关键行动的版本冲突、tick、委托、转场及非战斗结局。若仅验证数据库，也可在**空的、可丢弃的本地 PostgreSQL** 中用 `psql -v ON_ERROR_STOP=1` 按顺序执行 `tests/postgres_fixture.sql`、迁移和 `tests/postgres_rooms.sql`。**不要**在 Supabase 项目上运行测试 fixture。

真实 Supabase 验收另行进行：用三个新版客户端进同一新房间，先同时持续移动并确认其他视角看得到位置变化、不持续出现版本冲突，再走完一次委托。复测切区或战斗换回合时不能应用先前的移动；关键动作冲突仍须提示。另检查第四人被拒绝、争抢道具只结算一次、同一进程断网重连后状态一致，以及 Host 下线后暂停。无需共享凭据；实际广域网延迟、Auth/Realtime 兼容性和配额仍需由配置者实测。
