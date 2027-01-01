// Local-only protocol double. Room RPCs run against the real migration in in-memory PostgreSQL.
const { PGlite } = require("@electric-sql/pglite");
const { WebSocketServer } = require("ws");
const { spawn } = require("node:child_process");
const { randomUUID } = require("node:crypto");
const { readFileSync } = require("node:fs");
const { createServer } = require("node:http");
const { setTimeout: delay } = require("node:timers/promises");
const path = require("node:path");

const key = "sb_publishable_local_fixture";
const project = path.resolve(__dirname, "..", "..");
const rpcArgs = {
    ml_enter: { p_code: "text", p_room: "uuid" },
    ml_leave: { p_room: "uuid" },
    ml_pulse: { p_room: "uuid", p_waiting: "uuid[]" },
    ml_enqueue: { p_room: "uuid", p_id: "uuid", p_version: "bigint", p_action: "jsonb", p_ballot: "uuid" },
    ml_commit: { p_room: "uuid", p_id: "uuid", p_version: "bigint", p_roster: "bigint",
        p_state: "jsonb", p_results: "jsonb", p_ballot_mode: "text" },
};

async function run(godot) {
    if (!godot) throw new Error("Pass the Godot console executable path.");
    const db = new PGlite();
    for (const file of ["tests/postgres_fixture.sql", "migrations/001_manalab_rooms.sql", "tests/postgres_rooms.sql"]) {
        await db.exec(readFileSync(path.join(__dirname, "..", file), "utf8"));
        console.log(`PASS ${file}`);
    }
    const users = new Set();
    let droppedCommit = null;
    let recoveredCommit = false;
    let timeInNetwork = 0;
    async function asUser(id, statement, args) {
        return db.transaction(async (tx) => {
            await tx.exec("set local role authenticated;");
            await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [id]);
            const result = await tx.query(statement, args);
            return result.rows[0].data;
        });
    }
    const ws = new WebSocketServer({ noServer: true });
    const server = createServer(async (req, res) => {
        const reply = (status, body) => {
            res.writeHead(status, { "Content-Type": "application/json" });
            res.end(JSON.stringify(body));
        };
        try {
            if (req.method !== "POST" || req.headers.apikey !== key) return reply(403, {});
            const chunks = [];
            for await (const chunk of req) chunks.push(chunk);
            const data = JSON.parse(Buffer.concat(chunks));
            if (req.url === "/auth/v1/signup" || req.url === "/auth/v1/token?grant_type=refresh_token") {
                const id = data.refresh_token || randomUUID();
                users.add(id);
                return reply(200, { user: { id }, access_token: id, refresh_token: id, expires_in: 3600 });
            }
            const id = (req.headers.authorization || "").replace(/^Bearer /, "");
            if (!users.has(id)) return reply(401, {});
            const name = req.url.match(/^\/rest\/v1\/rpc\/(ml_[a-z]+)$/)?.[1];
            if (!Object.hasOwn(rpcArgs, name)) return reply(404, {});
            const params = Object.entries(rpcArgs[name]);
            const placeholders = params.map(([, type], i) => `$${i + 1}::${type}`).join(",");
            const args = params.map(([k, type]) => type === "jsonb" ? JSON.stringify(data[k]) : data[k]);
            const gap = 25 + (timeInNetwork++ % 3) * 7;
            await delay(gap);
            const result = await asUser(id, `select public.${name}(${placeholders}) as data`, args);
            const { rows } = await db.query("delete from realtime.messages returning topic, event, private, payload");
            for (const message of rows) {
                if (!message.private) throw new Error("Unexpected public broadcast from the database");
                for (const peer of ws.clients) {
                    if (peer.topic === `realtime:${message.topic}` && peer.tracked) {
                        peer.send(JSON.stringify({ topic: peer.topic, event: "broadcast", payload: message }));
                    }
                }
                await delay(gap);
                if (name === "ml_commit" && result.version !== undefined) {
                    if (droppedCommit === null && data.p_state.quest?.status === "unaccepted"
                        && Object.values(data.p_state.players).some(player => player.s < player.s_max)) {
                        droppedCommit = { data: JSON.stringify(data), id: data.p_id, version: result.version };
                        return reply(503, {}); // The database committed, but the gateway lost its response.
                    }
                    if (droppedCommit?.id === data.p_id) {
                        if (JSON.stringify(data) !== droppedCommit.data || result.version !== droppedCommit.version) {
                            throw new Error("Ambiguous commit was not retransmitted byte-for-byte with the same receipt");
                        }
                        recoveredCommit = true;
                    }
                }
            }
            reply(200, result);
        } catch (error) {
            if (error.code !== "PT409") console.error(error);
            reply(error.code === "PT409" ? 409 : 500, {});
        }
    });
    server.on("upgrade", (req, socket, head) => {
        const url = new URL(req.url, "http://127.0.0.1");
        if (url.pathname !== "/realtime/v1/websocket" || url.searchParams.get("apikey") !== key
            || url.searchParams.get("vsn") !== "1.0.0") return socket.destroy();
        ws.handleUpgrade(req, socket, head, peer => ws.emit("connection", peer));
    });
    ws.on("connection", peer => peer.on("message", async raw => {
        const { topic, event, payload, ref, join_ref } = JSON.parse(raw);
        let ok = false;
        if (event === "phx_join" && payload.config.private && payload.config.presence.enabled
            && users.has(payload.access_token) && topic.startsWith("realtime:ml-room:")) {
            ok = await asUser(payload.access_token, "select public.ml_is_member(null, $1) as data", [
                topic.slice("realtime:".length),
            ]);
            if (ok) peer.topic = topic;
        } else if (event === "presence" && topic === peer.topic && payload.type === "presence"
            && payload.event === "track" && Object.keys(payload.payload).length === 0) {
            peer.tracked = ok = true;
        } else if (event === "heartbeat" && topic === "phoenix") {
            ok = true;
        }
        if (peer.readyState === 1) {
            peer.send(JSON.stringify({ topic, event: "phx_reply", ref, join_ref,
                payload: { status: ok ? "ok" : "error" } }));
        }
    }));
    await new Promise(resolve => server.listen(0, "127.0.0.1", resolve));
    try {
        const client = spawn(godot, ["--headless", "--path", project, "--script", "res://net/tests/online_test.gd"], {
            stdio: "inherit", env: { ...process.env, MANALAB_SUPABASE_URL: `http://127.0.0.1:${server.address().port}`,
                MANALAB_SUPABASE_PUBLISHABLE_KEY: key, MANALAB_NET_INTERVAL: "0.25", MANALAB_NET_TIMEOUT: "2" },
        });
        const timeout = setTimeout(() => {
            console.error("Godot loopback watchdog expired.");
            client.kill();
        }, 125000);
        process.exitCode = await new Promise((resolve, reject) => {
            client.on("error", reject);
            client.on("exit", code => resolve(code ?? 1));
        }).finally(() => clearTimeout(timeout));
        if (process.exitCode === 0) {
            if (!recoveredCommit) throw new Error(droppedCommit
                ? "The committed move's lost response was not recovered" : "Lost-response fault was not exercised");
            console.log("PASS ambiguous real game commit: replay received original database receipt");
        }
    } finally {
        for (const peer of ws.clients) peer.terminate();
        ws.close();
        await new Promise(resolve => server.close(resolve));
        await db.close();
    }
}

run(process.argv[2]).catch(error => { console.error(error); process.exitCode = 1; });
