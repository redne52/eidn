# Edin oda sunucusu

Kan Kardeşi'nde (iki kişilik Yedi Kat) farklı ağlardaki iki telefonu birbirine bağlar. Oyunu bilmez, hiçbir şey saklamaz; yalnız iletileri geçirir.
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
