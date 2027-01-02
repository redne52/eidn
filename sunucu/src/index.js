// Edin — Kan Kardeşi sunucusu. Oyunu bilmez: 4 harfli kodla iki telefonu bir odaya alır, ikili iletileri öbürüne aynen geçirir.
//   GET /kur          → WebSocket; boş bir kod seçer, {"t":"oda","kod":"KAPI"} yollar
//   GET /katil/KAPI   → WebSocket; ikinci kişi gelince ikisine de {"t":"hazir"}
//   POST /hafta/2975/skor, GET /hafta/2975/tek|cift → Haftanın İnişi sıralaması (src/sira.js)
// Sunucunun sözleri yazı, oyuncularınki ikilidir; bir oyuncu sunucunun yerine konuşamaz. Odalar hiçbir şey saklamaz.
import { DurableObject } from "cloudflare:workers";
import { hafta } from "./sira.js";
export { Sira } from "./sira.js";

const HARF = "ABCDEFGHJKLMNPRSTUVYZ"; // rules.json → birlik.ag.harfler ile aynı (test/oda.test.mjs denetler)
const EN_BUYUK = 16 * 1024;           // tek ileti
const HIZ = 60;                       // saniyede ileti; oyun yaklaşık 12 yollar
const BOS_MS = 10 * 60 * 1000;        // arkadaş gelmezse oda kapanır

const soz = (o) => JSON.stringify(o);
const kodUret = () => Array.from(crypto.getRandomValues(new Uint32Array(4)), (n) => HARF[n % HARF.length]).join("");

/** Tarayıcı ve oyun kapanma kodunu ancak bağlantı kurulunca görür: önce kabul et, sonra nedeniyle kapat. */
function reddet(kod, neden) {
  const [o, b] = Object.values(new WebSocketPair());
  b.accept(); b.send(soz({ t: "hata", neden })); b.close(kod, neden);
  return new Response(null, { status: 101, webSocket: o });
}

export default {
  async fetch(istek, env) {
    const yol = new URL(istek.url).pathname;
    if (yol === "/") return new Response("Edin oda sunucusu çalışıyor.", { headers: { "content-type": "text/plain; charset=utf-8" } });
    if (yol.startsWith("/hafta/")) return hafta(istek, env, yol);
    if (istek.headers.get("Upgrade")?.toLowerCase() !== "websocket") return new Response("WebSocket gerekli", { status: 426 });
    if (yol === "/kur") {
      for (let i = 0; i < 6; i++) {
        const kod = kodUret();
        const y = await env.ODA.get(env.ODA.idFromName(kod)).fetch(new Request(`https://oda/kur/${kod}`, istek));
        if (y.status !== 409) return y;
      }
      return new Response("Oda bulunamadı", { status: 503 });
    }
    const kod = yol.match(/^\/katil\/([A-Z]{4})$/)?.[1];
    if (!kod || [...kod].some((h) => !HARF.includes(h))) return reddet(4001, "yok");
    return env.ODA.get(env.ODA.idFromName(kod)).fetch(new Request(`https://oda/katil/${kod}`, istek));
  },
};

export class Oda extends DurableObject {
  hizlar = new Map();

  async fetch(istek) {
    const [, is, kod] = new URL(istek.url).pathname.split("/");
    const iceride = this.ctx.getWebSockets().filter((w) => w.readyState === 1); // 1: açık
    if (is === "kur" && iceride.length > 0) return new Response(null, { status: 409 });
    if (is === "katil" && iceride.length === 0) return reddet(4001, "yok");
    if (is === "katil" && iceride.length > 1) return reddet(4002, "dolu");
    const [o, b] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(b); // uykuya izin verir: boş bekleyen oda süre harcamaz
    if (is === "kur") { await this.ctx.storage.setAlarm(Date.now() + BOS_MS); b.send(soz({ t: "oda", kod })); }
    else for (const w of [...iceride, b]) w.send(soz({ t: "hazir" }));
    return new Response(null, { status: 101, webSocket: o });
  }

  webSocketMessage(ws, ileti) {
    if (typeof ileti === "string") return;
    if (ileti.byteLength > EN_BUYUK) return this.at(ws, 1009, "büyük ileti");
    const sn = Math.floor(Date.now() / 1000), h = this.hizlar.get(ws);
    if (h?.sn === sn) { if (++h.n > HIZ) return this.at(ws, 1008, "çok hızlı"); } else this.hizlar.set(ws, { sn, n: 1 });
    for (const w of this.ctx.getWebSockets()) if (w !== ws && w.readyState === 1) w.send(ileti);
  }

  webSocketClose(ws) { this.at(ws, 1000, "bitti"); }
  webSocketError(ws) { this.at(ws, 1011, "hata"); }

  /** Biri giderse oda biter: öbürü haber alır, kod yeniden boşalır. */
  at(ws, kod, neden) {
    this.hizlar.delete(ws);
    for (const w of this.ctx.getWebSockets()) {
      if (w === ws) { try { w.close(kod, neden); } catch { /* zaten kapalı */ } continue; }
      if (w.readyState === 1) { w.send(soz({ t: "gitti" })); w.close(1000, "gitti"); }
    }
    return this.ctx.storage.deleteAlarm();
  }

  alarm() {
    const l = this.ctx.getWebSockets().filter((w) => w.readyState === 1);
    if (l.length === 1) { l[0].send(soz({ t: "hata", neden: "bos" })); l[0].close(4003, "bos"); }
  }
}
