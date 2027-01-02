import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { baslat } from "./yerel.mjs";

let s, W; const simdi = () => Date.now() / 1000, no = (t) => Math.floor((Math.floor(t / 86400) + 3) / 7), basi = (w) => (w * 7 - 3) * 86400;
before(async () => { s = await baslat(); W = no(simdi()); });
after(() => s.kapat());
const anahtar = (c) => c.repeat(64);
const ozet = async (a) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(a)))].slice(0, 16).map((x) => x.toString(16).padStart(2, "0")).join("");
const iste = async (yol, a, govde) => { const r = await fetch(s.adres + yol, { method: govde ? "POST" : "GET", headers: a ? { authorization: "Bearer " + a } : {}, body: govde && JSON.stringify(govde) }); return [r.status, await r.json()]; };
const skor = (ek) => ({ tur: "tek", ad: "Ali", ejder: "ejder_ates", sv: 9, kat: 3, sn: 60, ...ek });
const yolla = (c, ek, w = W) => iste(`hafta/${w}/skor`, anahtar(c), skor(ek));
const bekle = (ms) => new Promise((r) => setTimeout(r, ms));
const erken = () => simdi() - basi(W) < 600; // haftanın ilk dakikalarında uzun süreli skor olamaz

test("sayılar oyunla aynı", () => {
  const h = JSON.parse(readFileSync(new URL("../../game/src/data/rules.json", import.meta.url), "utf8")).hafta, k = readFileSync(new URL("../src/sira.js", import.meta.url), "utf8");
  assert.ok(k.includes(`EN_AZ_SN = ${h.enAzSn};`) && k.includes(`EN_COK_KAT = ${h.enCokKat};`));
});

test("sıra: derin olan, eşitlikte hızlı olan önde; düşük skor iyiyi ezmez", async (t) => {
  if (erken()) return t.skip("hafta yeni başladı");
  assert.deepEqual((await yolla("a", { kat: 3, sn: 90 }))[0], 200); await yolla("b", { ad: "Can", kat: 5, sn: 200 }); await yolla("c", { ad: "Ece", kat: 3, sn: 60 });
  assert.equal((await yolla("a", { kat: 9, sn: 300 }))[0], 429, "art arda yollama");
  await bekle(1100); await yolla("b", { ad: "Can", kat: 2, sn: 30 });
  const [d, l] = await iste(`hafta/${W}/tek`, anahtar("a")); assert.equal(d, 200);
  assert.deepEqual(l.ilk.map((r) => [r.sira, r.ad[0], r.kat]), [[1, "Can", 5], [2, "Ece", 3], [3, "Ali", 3]]); assert.equal(l.ben.sira, 3); assert.equal(l.sayi, 3); assert.equal(l.gecen_ben, 0);
  assert.ok(!JSON.stringify(l).includes(await ozet(anahtar("a"))), "kimlikler yayılmaz");
});

test("iki kişilik skor ancak ikisi de yollayınca görünür", async (t) => {
  if (erken()) return t.skip("hafta yeni başladı");
  const [d, e] = [await ozet(anahtar("d")), await ozet(anahtar("e"))];
  assert.equal((await yolla("d", { tur: "cift", kat: 7, sn: 400, es: e }))[0], 200); assert.equal((await iste(`hafta/${W}/cift`, anahtar("d")))[1].ilk.length, 0);
  await yolla("e", { tur: "cift", ad: "Efe", kat: 6, sn: 390, es: d }); const l = (await iste(`hafta/${W}/cift`, anahtar("e")))[1];
  assert.equal(l.ilk.length, 1); assert.equal(l.ilk[0].kat, 6, "düşük olan kat sayılır"); assert.equal(l.ben.sira, 1); assert.equal(l.ilk[0].ad.length, 2);
  assert.equal((await yolla("d", { tur: "cift", es: d }))[1].neden, "es", "kendisiyle eşleşemez");
});

test("imkânsız skorlar ve bozuk istekler alınmaz", async () => {
  const n = async (ek, w) => (await yolla("f", ek, w))[1].neden;
  assert.equal(await n({ kat: 20, sn: 100 }), "sure"); assert.equal(await n({ sn: 9e5 }), "sure"); assert.equal(await n({ kat: 999, sn: 99999 }), "kat"); assert.equal(await n({ kat: 2.5 }), "kat");
  assert.equal(await n({}, W + 1), "hafta"); assert.equal(await n({}, W - 2), "hafta"); assert.equal(await n({ tur: "x" }), "tur"); assert.equal(await n({ ejder: "<b>" }), "ejder"); assert.equal(await n({ tur: "cift" }), "es");
  assert.equal((await iste(`hafta/${W}/tek`, null))[0], 401); assert.equal((await iste(`hafta/${W}/tek`, "kisa"))[0], 401); assert.equal((await iste(`hafta/${W + 50}/tek`, anahtar("f")))[0], 400);
});

test("adlar temizlenir", async (t) => {
  if (erken()) return t.skip("hafta yeni başladı");
  const ad = async (c, x) => { await yolla(c, { ad: x, kat: 30, sn: 300 }); return (await iste(`hafta/${W}/tek`, anahtar(c)))[1].ben.ad[0]; };
  assert.equal(await ad("1", "<b>Ayşe\u202e</b>"), "bAyşeb"); assert.equal(await ad("2", "  sik  "), "Ejderha"); assert.equal(await ad("3", "Klasik Oyuncu Uzun"), "Klasik Oyunc"); assert.equal(await ad("4", ""), "Ejderha");
});
