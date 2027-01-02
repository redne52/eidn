import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { baslat } from "./yerel.mjs";

let s, taban;
before(async () => { s = await baslat(); taban = s.adres.replace("http", "ws"); });
after(() => s.kapat());

/** Gelen her şeyi sıraya koyan küçük istemci. */
function ac(yol) {
  const ws = new WebSocket(taban + yol); ws.binaryType = "arraybuffer"; const q = [], b = [];
  const ver = (x) => (b.length ? b.shift()(x) : q.push(x));
  ws.onmessage = (e) => ver(typeof e.data === "string" ? JSON.parse(e.data) : new Uint8Array(e.data)); ws.onclose = (e) => ver({ kapandi: e.code });
  return { ws, al: () => (q.length ? Promise.resolve(q.shift()) : new Promise((r) => b.push(r))) };
}
const oda = async () => { const k = ac("kur"); const m = await k.al(); assert.equal(m.t, "oda"); return [k, m.kod]; };

test("harfler oyunla aynı", () => {
  const kural = JSON.parse(readFileSync(new URL("../../game/src/data/rules.json", import.meta.url), "utf8"));
  assert.ok(readFileSync(new URL("../src/index.js", import.meta.url), "utf8").includes(`"${kural.birlik.ag.harfler}"`));
});

test("kur, katıl, iletiler aynen geçer", async () => {
  const [k, kod] = await oda(); assert.match(kod, /^[A-Z]{4}$/);
  const g = ac("katil/" + kod); assert.deepEqual(await k.al(), { t: "hazir" }); assert.deepEqual(await g.al(), { t: "hazir" });
  k.ws.send(new Uint8Array([1, 2, 3])); assert.deepEqual([...(await g.al())], [1, 2, 3]);
  g.ws.send(new Uint8Array([9])); assert.deepEqual([...(await k.al())], [9]);
  g.ws.send('{"t":"gitti"}'); g.ws.send(new Uint8Array([7])); assert.deepEqual([...(await k.al())], [7], "oyuncunun yazısı sunucu sözü gibi geçmez");
});

test("dolu, olmayan ve bozuk kod", async () => {
  const [k, kod] = await oda(); const g = ac("katil/" + kod); await g.al(); await k.al();
  const u = ac("katil/" + kod); assert.deepEqual(await u.al(), { t: "hata", neden: "dolu" }); assert.deepEqual(await u.al(), { kapandi: 4002 });
  const y = ac("katil/ZZZZ"); assert.deepEqual(await y.al(), { t: "hata", neden: "yok" }); assert.deepEqual(await y.al(), { kapandi: 4001 });
  const b = ac("katil/12"); assert.equal((await b.al()).neden, "yok");
});

test("biri gidince öbürü haber alır, oda kapanır", async () => {
  const [k, kod] = await oda(); const g = ac("katil/" + kod); await g.al(); await k.al();
  k.ws.close(); assert.deepEqual(await g.al(), { t: "gitti" }); assert.equal((await g.al()).kapandi, 1000);
  assert.equal((await ac("katil/" + kod).al()).neden, "yok");
});

test("çok büyük ve çok sık ileti atılır", async () => {
  let [k, kod] = await oda(); let g = ac("katil/" + kod); await g.al(); await k.al();
  g.ws.send(new Uint8Array(20000)); assert.deepEqual(await k.al(), { t: "gitti" });
  [k, kod] = await oda(); g = ac("katil/" + kod); await g.al(); await k.al();
  for (let i = 0; i < 200; i++) g.ws.send(new Uint8Array([i])); let m; do m = await k.al(); while (m instanceof Uint8Array); assert.deepEqual(m, { t: "gitti" });
});

test("ana sayfa ve düz istek", async () => {
  const h = taban.replace("ws", "http"); assert.equal((await fetch(h)).status, 200); assert.equal((await fetch(h + "kur")).status, 426);
});
