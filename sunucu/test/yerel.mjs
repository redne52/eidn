// Sunucuyu bu bilgisayarda, yayındaki ayarlarla (wrangler.jsonc) çalıştırır:  npm run yerel  (ya da node test/yerel.mjs 8799)
process.env.WRANGLER_SEND_METRICS ??= "false";
import { fileURLToPath } from "node:url";

export async function baslat(port = 0) {
  const { unstable_startWorker } = await import("wrangler");
  const w = await unstable_startWorker({ config: fileURLToPath(new URL("../wrangler.jsonc", import.meta.url)), dev: { server: { hostname: "127.0.0.1", port }, logLevel: "error", persist: false, watch: false } });
  return { adres: String(await w.url), kapat: () => w.dispose() };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) console.log("hazır", (await baslat(Number(process.argv[2] ?? 8799))).adres);
