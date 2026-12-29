// 書き出した障害レポートを、ブラウザなしで再生して確かめる。
// 使い方: node scripts/check-report.mjs <レポート.html> <最初の画面に出るはずの文字> ...
import fs from "node:fs";
import zlib from "node:zlib";

const [file, ...wanted] = process.argv.slice(2);
const page = fs.readFileSync(file, "utf8");
const part = (id) => zlib.gunzipSync(Buffer.from(new RegExp(`id="${id}">([^<]*)<`).exec(page)[1], "base64"));
const wasm = new WebAssembly.Module(part("player"));
if (WebAssembly.Module.imports(wasm).length) throw new Error("再生用の wasm が外の機能を求めています");
const w = new WebAssembly.Instance(wasm, {}).exports;
w.__wasm_call_ctors?.();
const record = part("record");
const at = w.blood_alloc(record.length, 16) >>> 0;
new Uint8Array(w.memory.buffer, at, record.length).set(record);
const deck = w.devdeck_open(at, record.length);
if (!deck) throw new Error("記録を読めません。scripts/build-player.sh を実行し忘れていませんか");
const n = w.devdeck_draw(deck, 100, 30) >>> 0;
const p = w.blood_alloc(n, 16) >>> 0;
w.devdeck_copy(deck, p, n);
const shown = JSON.parse(new TextDecoder().decode(new Uint8Array(w.memory.buffer, p, n)));
const text = shown.rows.map((r) => r.map((s) => s.t).join("")).join("\n");
for (const s of wanted) {
  if (!text.includes(s)) { console.error(text); throw new Error(`レポートに「${s}」が出ません`); }
}
