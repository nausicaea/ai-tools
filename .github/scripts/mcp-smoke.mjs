// Smoke test for an MCP server over streamable HTTP.
// Usage: node mcp-smoke.mjs <url> [--allow-writable]
// Initializes a session, lists the tools, and fails if a tool is not
// marked read-only, unless --allow-writable is given.
// Calls no tool, so it needs no API key or credits.
import { connect } from "./mcp-client.mjs";

const [url, ...options] = process.argv.slice(2);
if (!url) throw new Error("Usage: node mcp-smoke.mjs <url> [--allow-writable]");
const allowWritable = options.includes("--allow-writable");

const { serverInfo, request } = await connect(url);
console.log(`Server: ${serverInfo.name} ${serverInfo.version}`);

const { tools } = await request("tools/list");
console.log(`Tools (${tools.length}): ${tools.map((t) => t.name).join(", ")}`);

if (tools.length === 0) throw new Error("The server lists no tools.");
const writable = tools.filter((t) => t.annotations?.readOnlyHint !== true);
if (writable.length > 0 && !allowWritable) {
  throw new Error(`Tools not marked read-only: ${writable.map((t) => t.name).join(", ")}`);
}
