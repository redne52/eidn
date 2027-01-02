// Edin — Haftanın İnişi sıralaması. Her hafta ayrı bir Durable Object'tir; 5 hafta sonra kendini siler.
// Oyuncu, telefonundaki gizli anahtarla bilinir; sunucu yalnız anahtarın özetini tutar. E-posta, telefon, adres saklanmaz.
// İki kişilik skor, iki telefon da aynı eşleşmeyi yollayınca görünür; ikisinden düşük olan kat sayılır.
// Skor telefonda hesaplandığı için bu denetimler yalnız imkânsız sonuçları eler, hileyi bütünüyle önlemez.
import { DurableObject } from "cloudflare:workers";

export const EN_AZ_SN = 8;      // rules.json → hafta.enAzSn
export const EN_COK_KAT = 150;  // rules.json → hafta.enCokKat
const GUN = 86400, GEC_KALAN = 2 * 3600, ILK = 50, SAKLA = 35 * GUN;
const KISI = { tek: 1, cift: 2 };
const KABA = new Set(["amk", "aq", "orospu", "piç", "sik", "siktir", "yarrak", "göt", "ibne", "fuck", "shit", "bitch", "nazi", "hitler"]);

export const haftaNo = (sn) => Math.floor((Math.floor(sn / GUN) + 3) / 7);
const haftaBasi = (w) => (w * 7 - 3) * GUN;
const yanit = (o, status = 200) => Response.json(o, { status, headers: { "cache-control": "no-store" } });

export function adTemizle(ad) {
  const t = String(ad ?? "").normalize("NFC").replace(/[^\p{L}\p{N} ]/gu, "").replace(/ +/g, " ").trim().slice(0, 12);
  return !t || t.toLocaleLowerCase("tr").split(" ").some((k) => KABA.has(k)) ? "Ejderha" : t;
}

/** Skor olabilir mi? Dönen: null ya da neden. */
export function denetle(s, w, simdi) {
  if (!s || typeof s !== "object" || !KISI[s.tur]) return "tur";
  const bu = haftaNo(simdi);
  if (w !== bu && !(w === bu - 1 && simdi - haftaBasi(bu) < GEC_KALAN)) return "hafta";
  if (!Number.isInteger(s.kat) || s.kat < 1 || s.kat > EN_COK_KAT) return "kat";
  if (!Number.isFinite(s.sn) || s.sn < s.kat * EN_AZ_SN || s.sn > simdi - haftaBasi(w)) return "sure";
  if (!Number.isInteger(s.sv) || s.sv < 1 || s.sv > 99 || !/^[a-z_]{2,32}$/.test(s.ejder ?? "")) return "ejder";
  if (s.tur === "cift" && !/^[0-9a-f]{32}$/.test(s.es ?? "")) return "es";
  return null;
}

async function kimlik(istek) {
  const a = istek.headers.get("authorization")?.match(/^Bearer ([0-9a-f]{64})$/)?.[1];
  if (!a) return null;
  const o = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(a)));
  return [...o.subarray(0, 16)].map((x) => x.toString(16).padStart(2, "0")).join("");
}

export async function hafta(istek, env, yol) {
  const m = yol.match(/^\/hafta\/(\d{1,6})\/(skor|tek|cift)$/); if (!m) return yanit({ neden: "yol" }, 404);
  const w = Number(m[1]), simdi = Date.now() / 1000, ben = await kimlik(istek); if (!ben) return yanit({ neden: "anahtar" }, 401);
  const depo = (n) => env.SIRA.get(env.SIRA.idFromName("h" + n));
  if (m[2] === "skor") {
    if (istek.method !== "POST") return yanit({ neden: "yol" }, 405);
    const yazi = await istek.text(); let s = null;
    if (yazi.length <= 1024) try { s = JSON.parse(yazi); } catch { /* bozuk */ }
    const neden = denetle(s, w, simdi) ?? (s.es === ben ? "es" : null); if (neden) return yanit({ neden }, 400);
    return (await depo(w).yaz({ ...s, ad: adTemizle(s.ad) }, ben, haftaBasi(w) + SAKLA)) ? yanit({ tamam: true }) : yanit({ neden: "hizli" }, 429);
  }
  if (Math.abs(w - haftaNo(simdi)) > 1) return yanit({ neden: "hafta" }, 400);   // uydurma haftalar boş depo açmasın
  const [bu, gecen] = await Promise.all([depo(w).oku(m[2], ben, ILK), depo(w - 1).oku(m[2], ben, 3)]);
  return yanit({ hafta: w, ...bu, gecen: gecen.ilk, gecen_ben: gecen.ben?.sira ?? 0 });
}

export class Sira extends DurableObject {
  son = new Map(); onbellek = new Map();
  constructor(ctx, env) {
    super(ctx, env);
    ctx.storage.sql.exec(`CREATE TABLE IF NOT EXISTS skor (tur TEXT, anahtar TEXT, oyuncu TEXT, ad TEXT, ejder TEXT, sv INTEGER, kat INTEGER, sn REAL, zaman INTEGER,
      PRIMARY KEY (tur, anahtar, oyuncu))`);
  }

  async yaz(s, ben, bitis) {
    const k = s.tur + ben, t = Date.now(); if (t - (this.son.get(k) ?? 0) < 1000) return false;
    this.son.set(k, t);
    const anahtar = s.tur === "cift" ? [ben, s.es].sort().join("") : ben;
    this.ctx.storage.sql.exec(`INSERT INTO skor VALUES (?,?,?,?,?,?,?,?,?) ON CONFLICT DO UPDATE SET ad=excluded.ad, ejder=excluded.ejder, sv=excluded.sv, kat=excluded.kat, sn=excluded.sn, zaman=excluded.zaman
      WHERE excluded.kat > kat OR (excluded.kat = kat AND excluded.sn < sn)`, s.tur, anahtar, ben, s.ad, s.ejder, s.sv, s.kat, s.sn, t);
    this.onbellek.delete(s.tur);
    if ((await this.ctx.storage.getAlarm()) === null) await this.ctx.storage.setAlarm(bitis * 1000);
    return true;
  }

  /** Sıralı bütün liste; okuyan çok, yazan az: kısa süre bellekte durur. */
  liste(tur) {
    const o = this.onbellek.get(tur); if (o && Date.now() - o.t < 10000) return o.l;
    const g = new Map();
    for (const r of this.ctx.storage.sql.exec("SELECT * FROM skor WHERE tur = ? ORDER BY anahtar, oyuncu", tur)) { if (!g.has(r.anahtar)) g.set(r.anahtar, []); g.get(r.anahtar).push(r); }
    const l = [...g.values()].filter((x) => x.length === KISI[tur]).map((x) => ({ kimler: x.map((r) => r.oyuncu), ad: x.map((r) => r.ad), ejder: x.map((r) => r.ejder),
      kat: Math.min(...x.map((r) => r.kat)), sn: Math.max(...x.map((r) => r.sn)), zaman: Math.max(...x.map((r) => r.zaman)) }));
    l.sort((a, b) => b.kat - a.kat || a.sn - b.sn || a.zaman - b.zaman); this.onbellek.set(tur, { t: Date.now(), l }); return l;
  }

  oku(tur, ben, n) {
    const l = this.liste(tur), ac = (r, i) => ({ sira: i + 1, ad: r.ad, ejder: r.ejder, kat: r.kat, sn: r.sn }), i = l.findIndex((r) => r.kimler.includes(ben));
    return { ilk: l.slice(0, n).map(ac), ben: i < 0 ? null : ac(l[i], i), sayi: l.length };
  }

  async alarm() { this.onbellek.clear(); await this.ctx.storage.deleteAll(); }
}
