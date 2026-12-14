// Minimal MCP client over streamable HTTP, for the CI smoke tests.
const headers = {
  "content-type": "application/json",
  accept: "application/json, text/event-stream",
};

async function post(url, body, sessionId) {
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

// Initializes a session. Returns the server info and a request function.
export async function connect(url) {
  const init = await post(url, {
    jsonrpc: "2.0",
    id: 0,
    method: "initialize",
    params: {
      protocolVersion: "2025-06-18",
      capabilities: {},
      clientInfo: { name: "ci-smoke", version: "1" },
    },
  });
  const { sessionId } = init;
  await post(url, { jsonrpc: "2.0", method: "notifications/initialized" }, sessionId);
  let id = 0;
  const request = async (method, params) => {
    const { message } = await post(url, { jsonrpc: "2.0", id: ++id, method, params }, sessionId);
    if (message.error) throw new Error(`${method}: ${JSON.stringify(message.error)}`);
    return message.result;
  };
  return { serverInfo: init.message.result.serverInfo, request };
}
