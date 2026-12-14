// Smoke test for native decompilation with Ghidra in the REA MCP server.
// Usage: node rea-decompile-smoke.mjs <url> <binary> <function>
// Opens the binary, decompiles the function, and fails if the pseudo-code
// does not define the function.
import { connect } from "./mcp-client.mjs";

const [url, binary, fn] = process.argv.slice(2);
if (!fn) throw new Error("Usage: node rea-decompile-smoke.mjs <url> <binary> <function>");

const { request } = await connect(url);
const call = async (name, args) => {
  const result = await request("tools/call", { name, arguments: args });
  const text = result.content.map((c) => c.text ?? "").join("\n");
  if (result.isError) throw new Error(`${name}: ${text}`);
  return text;
};

await call("open_binary", { path: binary });
const evidence = JSON.parse(
  await call("procedure_pseudo_code", { procedure: fn, detail: "complete" }),
);
console.log(`Provider: ${evidence.provider.name} ${evidence.provider.version}`);
const code = evidence.normalized_result;
console.log(code);
if (typeof code !== "string" || !code.includes(`${fn}(`) || !code.includes("return")) {
  throw new Error(`The pseudo-code does not define ${fn}.`);
}
