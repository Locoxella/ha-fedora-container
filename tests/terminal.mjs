import assert from "node:assert/strict";

const [mode, host] = process.argv.slice(2);
const url = `http://${host}:8099`;
const page = await fetch(url);
assert.equal(page.status, 200);
assert.match(await page.text(), /ttyd/i);
const response = await fetch(`${url}/token`);
assert.equal(response.status, 200);
const { token } = await response.json();

const commands = [
  'test "$(id -un):$(id -u):$(id -g):$HOME:$PWD" = "terminaluser:1500:1500:/data/home:/data/home"',
  'test -z "${SUPERVISOR_TOKEN+x}"',
  'grep -q "^NoNewPrivs:[[:space:]]*1$" /proc/$$/status',
];
if (mode === "seed") {
  commands.push("mkdir -p .config .local/bin repos/example");
  commands.push("printf 'kept\\n' > .config/example");
  commands.push("printf '#!/bin/sh\\necho kept\\n' > .local/bin/example");
  commands.push("chmod +x .local/bin/example");
  commands.push("git init -q repos/example");
}
commands.push('test "$(cat .config/example)" = kept');
commands.push('test "$(.local/bin/example)" = kept');
commands.push("git -C repos/example rev-parse --is-inside-work-tree >/dev/null");
commands.push("printf '\\nSMOKE_%s\\n' OK");

const socket = new WebSocket(`ws://${host}:8099/ws`, "tty");
socket.binaryType = "arraybuffer";
const encoder = new TextEncoder();
const decoder = new TextDecoder();
const timeout = setTimeout(() => {
  socket.close();
  throw new Error("Terminal did not confirm the command and home checks");
}, 10_000);
let output = "";
socket.addEventListener("open", () => {
  socket.send(encoder.encode(JSON.stringify({
    AuthToken: token, columns: 200, rows: 24,
  })));
  socket.send(encoder.encode(`0${commands.join(" && ")}\r`));
});
socket.addEventListener("message", ({ data }) => {
  const bytes = new Uint8Array(data);
  if (bytes[0] !== 48) return;
  output += decoder.decode(bytes.subarray(1), { stream: true });
  if (/\r?\nSMOKE_OK\r?\n/.test(output)) {
    clearTimeout(timeout);
    console.log(`Terminal ${mode}: effective identity, privilege drop and home verified`);
    socket.close();
  }
});
socket.addEventListener("error", () => {
  throw new Error("Could not open the ingress WebSocket");
});
