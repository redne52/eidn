# Edin oda sunucusu

Kan Kardeşi'nde (iki kişilik Yedi Kat) farklı ağlardaki iki telefonu birbirine bağlar. Oda bölümü oyunu bilmez, hiçbir şey saklamaz; yalnız iletileri geçirir. Haftanın İnişi sıralaması da buradadır.
Aynı Wi-Fi'daki telefonlar bu sunucu olmadan da bağlanır.

```
npm install && npm test    # testler (yerelde çalışır, hesap gerekmez)
npm run yerel              # bu bilgisayarda çalıştır: ws://127.0.0.1:8799
```

## Yayına alma (bir kez)
1. https://dash.cloudflare.com adresinde ücretsiz hesap aç.
2. Bu klasörde `npm install`, sonra `npx wrangler login` (tarayıcıda onayla), sonra `npm run yayinla`.
3. Ekrana yazılan adresi (örneğin `edin-oda.<hesap>.workers.dev`) başındaki `https://` olmadan `godot/data/online.json` → `adres` alanına yaz. Sonraki derlemede "İnternet" seçeneği görünür.

Giriş anahtarı bilgisayarında kalır; depoya hiçbir anahtar yazma.

## Haftanın İnişi sıralaması
Aynı sunucudadır (`src/sira.js`), ayrıca kurulum istemez. Saklananlar: takma ad, ejderha türü, seviye, kat, süre ve telefondaki gizli anahtarın özeti. Her haftanın verisi 5 hafta sonra silinir.
