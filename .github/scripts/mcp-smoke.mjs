// Smoke test for an MCP server over streamable HTTP.
// Usage: node mcp-smoke.mjs <url> [--allow-writable]
// Initializes a session, lists the tools, and fails if a tool is not
// marked read-only, unless --allow-writable is given.
// Calls no tool, so it needs no API key or credits.
const [url, ...options] = process.argv.slice(2);
if (!url) throw new Error("Usage: node mcp-smoke.mjs <url> [--allow-writable]");
const allowWritable = options.includes("--allow-writable");

const headers = {
  "content-type": "application/json",
  accept: "application/json, text/event-stream",
};

async function rpc(body, sessionId) {
  const res = await fetch(url, {
    method: "POST",
    headers: sessionId ? { ...headers, "mcp-session-id": sessionId } : headers,
    body: JSON.stringify(body),
  });
  if (!res.ok && res.status !== 202) {
    throw new Error(`${body.method}: HTTP ${res.status}: ${await res.text()}`);
  }
  const text = await res.text();
  // The server answers with JSON or with one server-sent event.
  const data = text.match(/^data: (.*)$/m)?.[1] ?? text;
  return { sessionId: res.headers.get("mcp-session-id"), message: data && JSON.parse(data) };
}

const init = await rpc({
  jsonrpc: "2.0",
  id: 1,
  method: "initialize",
  params: {
    protocolVersion: "2025-06-18",
    capabilities: {},
    clientInfo: { name: "ci-smoke", version: "1" },
  },
});
const { serverInfo } = init.message.result;
console.log(`Server: ${serverInfo.name} ${serverInfo.version}`);

await rpc({ jsonrpc: "2.0", method: "notifications/initialized" }, init.sessionId);
const { tools } = (await rpc({ jsonrpc: "2.0", id: 2, method: "tools/list" }, init.sessionId))
  .message.result;
console.log(`Tools (${tools.length}): ${tools.map((t) => t.name).join(", ")}`);

if (tools.length === 0) throw new Error("The server lists no tools.");
const writable = tools.filter((t) => t.annotations?.readOnlyHint !== true);
if (writable.length > 0 && !allowWritable) {
  throw new Error(`Tools not marked read-only: ${writable.map((t) => t.name).join(", ")}`);
}
