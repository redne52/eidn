# Tripo üretim listesi — Kıyı dikey dilimi

Bu dosya Claude Code içindir: Tripo bağlıyken modelleri buradaki sırayla üretir, optimize eder ve oyuna yerleştirir.
Kaynak plan: "Edin Premium: Oyun Tasarım Planı" (His ve kalite → Tripo varlık listesi).

## 1. Tripo'yu Claude Code'a bağlama (bir kez)

Bilgisayarında, `eidn` klasöründe Claude Code'u aç ve şunu yapıştır:

> Install Tripo Studio MCP for me. Install the Skill from https://github.com/Tripo-Developer/Tripo-Studio-MCP and connect to https://msapi.tripo3d.ai/mcp using OAuth with client ID `studio-claude-code`. Open the browser for sign-in, then verify the tools are available.

Tarayıcıda Tripo hesabınla giriş yap. Claude Code araçların göründüğünü doğrulayınca şunu yaz:

> godot/assets/TRIPO-URETIM.md dosyasını oku ve 1. partiyi üret.

## İş bölümü (13 Aralık 2026 kararı)

- **Claude Code (kullanıcının bilgisayarı):** Yalnız modelleri üretir, optimize eder, `godot/assets/models/<id>/` altına koyar, model raporunu yazar ve pull request açar. Oyun kodunu değiştirmez.
- **Claude (sohbetteki ana oturum):** Kodlama, testler, APK ve Windows derlemeleri. Gelen modelleri oyuna bağlar: yön, boy, kemik haritası, animasyon.
- **Kullanıcı:** Kredi onayı, önizleme onayı, telefonda ve bilgisayarda test.

## 2. Kurallar (Claude Code bunlara uyar)

- **Kredi:** Her partiden önce kaç model üretileceğini ve tahmini krediyi kullanıcıya söyle, onay al. Toplam üst sınır 2.000 kredi (godot/MIGRATION.md). Onaysız üretim yok.
- **Önce önizleme:** Her modelin önizlemesini kullanıcıya göster. Beğenmezse aynı talimatla en fazla 2 kez yeniden dene, sonra talimatı birlikte değiştirin.
- **Dil:** Tripo talimatları İngilizce (Tripo İngilizcede daha iyi sonuç verir). Oyundaki adlar Türkçe kalır.
- **Ortak stil:** Her talimatın sonuna aşağıdaki stil cümlesini ekle. Ateş Ejderhası (`godot/assets/models/ejder_ates/`) görsel çıta; ondan daha "oyuncak" ya da daha "gerçekçi" sonuç kabul edilmez.
- **İskelet (rig):** "Rig: evet" yazanlar Tripo'nun otomatik iskeletiyle üretilir. Tripo bir gövde tipini iskeletleyemezse (ör. yılan gövdesi) iskeletsiz indir ve bunu kullanıcıya söyle; o model Godot'da kod ile canlandırılır.
- **Animasyon:** Tripo animasyon sunuyorsa idle, walk, attack, hit, death üret; adları aynen böyle olsun.
- **Optimizasyon:** İndirilen GLB depoya girmez. Şununla küçült:
  `cd game && node tools/optimize_glb.mjs <indirilen.glb> ../godot/assets/models/<id>/<id>.glb <üçgen> <doku>`
  Üçgen ve doku hedefleri tablodadır.
- **Yerleşim:** `godot/assets/models/<id>/<id>.glb`. Sonra `cd godot && godot --headless --import`, ardından `godot/tools/test.sh`.
- **Oyun koduna dokunma:** `godot/scripts`, `godot/data`, `game/` değişmez. Yalnız `godot/assets/models/<id>/` altına dosya eklenir.
- **Model raporu:** Her modelin klasörüne `MODEL.md` yaz:
  - kullanılan Tripo talimatı ve harcanan kredi;
  - üçgen sayısı ve dosya boyutu (optimize öncesi ve sonrası);
  - iskelet var mı, kemik sayısı ve kemik adlarından 10 örnek;
  - gömülü animasyonların adları;
  - **modelin baktığı yön**: GLB'de burnu hangi eksene bakıyor (+X, −X, +Z, −Z). Ateş Ejderhası −X'e bakıyordu, bu yüzden oyunda yan yürüdü.
  - önizleme görüntüsünün yolu (aynı klasörde `onizleme.png`).
- **Teslim:** Her parti ayrı dal + pull request. Açıklamada model adları, üçgen sayıları, dosya boyutları, harcanan kredi ve önizleme görüntüleri olsun. Testler (`godot/tools/test.sh`) geçmeli. Birleştirmeyi kullanıcı yapar; ardından ana oturum modeli oyuna bağlar.

**Ortak stil cümlesi:**
`stylized semi-realistic fantasy game asset, ancient Mesopotamian (Sumerian and Babylonian) design language, hand-painted PBR textures, warm sunset palette with lapis lazuli blue and gold accents, clean silhouette readable from a high mobile game camera, single object, centered, no ground plane, no base`

Canlılar için ayrıca: `neutral standing pose, limbs clearly separated, mouth closed or slightly open`.

## 3. Partiler (oyunun ihtiyaç sırasına göre)

### Parti 1 — Saha savaşı (Adım 3 için gerekli)

| id | Ad | Rig | Üçgen / doku | Talimat |
| --- | --- | --- | --- | --- |
| basmu | Başmu | evet | 6000 / 1024 | a venomous horned serpent monster from Mesopotamian myth, long thick snake body about 4 meters long with two short clawed forelegs near the head, two curved ram-like horns, dark olive-green scales with a sandy yellow belly, a ridge of bronze-colored spikes along the back, glowing yellow eyes, fangs, green venom glands on the neck |
| uridimmu | Uridimmu | evet (iki ayaklı) | 7000 / 1024 | Uridimmu, a Mesopotamian guardian creature: a human-headed lion standing upright on its hind legs, muscular lion body with tawny fur and a tufted tail, bearded human face with a braided and curled Assyrian-style beard, wearing a horned tiara, holding a tall staff topped with a crescent moon, bronze arm bands |
| kamp_atesi | Kamp ateşi | hayır | 2000 / 512 | an unlit campfire: ring of rough stones, crossed charred logs, a bronze tripod holding a clay cooking pot, three flat sitting stones around it (flames are added in the game engine) |
| sandik | Sandık | hayır | 1500 / 512 | an ancient Mesopotamian wooden treasure chest bound with bronze bands, small lapis lazuli inlays, cuneiform engravings on the curved lid, closed |

### Parti 2 — Ekipman (Adım 4 için gerekli; yalnız Ateş Ejderhası'na takılacak)

Her parça **ejderhasız**, tek başına bir zırh parçası olarak üretilir. Talimatın başına şunu ekle:
`a single standalone armor piece designed to be worn by a four-legged winged dragon, shown alone without any dragon,`

| id | Ad | Rig | Üçgen / doku | Talimat |
| --- | --- | --- | --- | --- |
| zirh_akrep_migfer | Akrep miğferi | hayır | 1500 / 512 | dragon helmet in the shape of a scorpion carapace, blackened bronze plates, a curled stinger crest on top, amber gem on the forehead |
| zirh_akrep_gogus | Akrep göğüs zırhı | hayır | 2000 / 512 | dragon chest armor made of overlapping blackened bronze plates like a scorpion's segmented back, amber gems, small pincer-shaped shoulder guards |
| zirh_akrep_kanat | Akrep kanat zırhı | hayır | 1500 / 512 | a pair of wing armor plates for a dragon's wing arms, segmented blackened bronze like a scorpion tail, ending in small stingers |
| zirh_kartal_migfer | Kartal miğferi | hayır | 1500 / 512 | dragon helmet shaped like an eagle's head, polished gold and white enamel feather plates, a sharp beak-shaped nose guard |
| zirh_kartal_gogus | Kartal göğüs zırhı | hayır | 2000 / 512 | dragon chest armor of layered gold and white enamel feather-shaped plates, an eagle emblem with spread wings in the center |
| zirh_kartal_kanat | Kartal kanat zırhı | hayır | 1500 / 512 | a pair of wing armor plates for a dragon's wing arms, long golden feather-shaped blades along the leading edge |
| zirh_boga_migfer | Boğa miğferi | hayır | 1500 / 512 | heavy dragon helmet with two large curved bull horns, thick hammered bronze, lapis lazuli inlay band across the brow |
| zirh_boga_gogus | Boğa göğüs zırhı | hayır | 2000 / 512 | massive dragon chest armor of thick hammered bronze, a bull head relief in the center, riveted edges, leather straps |
| zirh_boga_kanat | Boğa kanat zırhı | hayır | 1500 / 512 | a pair of heavy wing armor plates for a dragon's wing arms, thick bronze shields with a bull horn spike on each |

### Parti 3 — Mini-boss, bekçi, kapı (Adım 5 ve 7)

| id | Ad | Rig | Üçgen / doku | Talimat |
| --- | --- | --- | --- | --- |
| basmu_ana | Başmu Ana | evet | 9000 / 1024 | a giant matriarch horned serpent, twice the size of a normal one, ancient scarred scales of deep teal and black, three pairs of curved horns forming a crown, bronze rings pierced through the horns, glowing amber eyes, rows of fangs, broken mudbrick fragments stuck in the scales of its back |
| lahmu | Laḫmu (bekçi) | evet (iki ayaklı) | 9000 / 1024 | Lahmu, the "hairy hero" guardian of Mesopotamian art: a giant muscular bearded man about 3 meters tall, long hair arranged in six large spiral curls, thick curly beard, bare chest, wide bronze belt and a short kilt of reeds, holding a heavy bronze gatepost like a spear, faint glowing blue river-wave tattoos on his arms, stern face |
| ruh_kapisi | Ruh Kapısı | hayır | 5000 / 1024 | a monumental ancient Mesopotamian spirit gate: a mudbrick arch about 12 meters tall covered with glazed lapis-blue tiles and golden lion reliefs like the Ishtar Gate, an empty archway (the portal glow is added in the game engine), two bronze braziers at its feet |

### Parti 4 — Kıyı yapıları ve nesneler (Adım 5)

| id | Ad | Rig | Üçgen / doku | Talimat |
| --- | --- | --- | --- | --- |
| zigurat | Zigurat | hayır | 15000 / 2048 | a huge ancient Mesopotamian ziggurat with three stepped tiers of mudbrick, a central monumental staircase on the front face, a small blue-tiled shrine on the top, weathered and partly crumbling edges, sand drifts against the base |
| lamassu_kirik | Kırık lamassu | hayır | 5000 / 1024 | a broken colossal lamassu statue: winged bull with a bearded human head carved from pale limestone, one wing broken off and lying beside it, cracked base, half buried in sand |
| harabe_a | Kerpiç ev harabesi A | hayır | 3000 / 1024 | a ruined one-room Sumerian mudbrick house, collapsed roof of reeds and palm beams, broken walls, doorway with a wooden lintel |
| harabe_b | Kerpiç ev harabesi B | hayır | 3000 / 1024 | a ruined two-room Sumerian mudbrick house, only waist-high walls remain, a fallen palm-trunk beam, broken clay jars inside |
| harabe_c | Kerpiç ev harabesi C | hayır | 3000 / 1024 | a ruined Sumerian mudbrick house corner with an intact flat roof section, a reed mat hanging, a clay oven outside |
| sutun_kirik | Kırık sütun | hayır | 1500 / 512 | a broken ancient Mesopotamian column of mudbrick and bitumen with a band of glazed blue tiles, top half fallen |
| sutun_ayakta | Ayakta sütun | hayır | 1500 / 512 | a standing ancient Mesopotamian column with a palm-tree-shaped capital, glazed blue and gold tile bands |
| sunak | Sunak | hayır | 1500 / 512 | a small mudbrick altar with an offering bowl, two small clay oil lamps and clay figurines of worshippers |
| kil_tablet | Kil tablet | hayır | 800 / 512 | a cuneiform clay tablet, rounded rectangle, rows of wedge-shaped inscriptions, cracked corner, terracotta color |
| ors_tezgah | Örs ve tezgah | hayır | 3000 / 1024 | a Mesopotamian blacksmith station: bronze anvil on a wooden stump, leather bellows, hammers and tongs on a mudbrick workbench, a small forge with coals |
| sandik_muhurlu | Mühürlü sandık | hayır | 1500 / 512 | an ancient Mesopotamian wooden chest wrapped in bronze chains with a large round clay seal stamped with a cylinder-seal pattern |

### Parti 5 — NPC'ler (Adım 6)

| id | Ad | Rig | Üçgen / doku | Talimat |
| --- | --- | --- | --- | --- |
| npc_kahin | Kâhin | evet (iki ayaklı) | 6000 / 1024 | an elderly Sumerian priestess oracle in a long fringed wool kaunakes robe, tall headdress, holding a clay tablet, kind and wise face |
| npc_demirci | Demirci | evet (iki ayaklı) | 6000 / 1024 | a burly Sumerian bronze smith with a leather apron, bald head and thick braided beard, holding a hammer |
| npc_tuccar | Tüccar | evet (iki ayaklı) | 6000 / 1024 | a cheerful Babylonian merchant in a layered striped robe and a wrapped headcloth, satchels, a small bronze balance scale hanging from his belt |

### Parti 6 — Yeni ejderhalar (Kıyı diliminden sonra, Ruh Çekirdeği için)

Üçü de Ateş Ejderhası ile **aynı gövde oranı ve duruşta** olmalı (aynı iskelet tipi, kanat ve bacaklar aynı yerde). Mümkünse Ateş Ejderhası'nın görüntüsünü referans vererek görselden 3B (image-to-3D) kullan.

| id | Ad | Rig | Üçgen / doku | Talimat |
| --- | --- | --- | --- | --- |
| ejder_su | Su Ejderhası | evet | 8000 / 1024 | a sleek four-legged water dragon with fin-like wings, deep sapphire and turquoise scales, pearl-white belly, flowing fins on the head and tail, lapis lazuli and gold ornaments |
| ejder_zehir | Zehir Ejderhası | evet | 8000 / 1024 | a lean four-legged poison dragon with membranous wings, toxic green and black scales, purple spines, glowing venom glands on the neck |
| ejder_tas | Taş Ejderhası | evet | 8000 / 1024 | a heavy armored four-legged stone dragon, body of cracked sandstone and basalt plates, moss and glowing amber cracks, short thick wings made of stone slabs, ram horns |

## 4. Dürüst notlar

- Zırhların ejderhada görünmesi için parçalar Godot'da ejderhanın kemiklerine takılır (miğfer kafaya, kanat zırhı kanat kemiklerine). Her parça için konum ve ölçek ince ayarı gerekir; ilk dilimde yalnız Ateş Ejderhası ile yapılır.
- Yılan gövdeli canavarlarda (Başmu, Başmu Ana) Tripo'nun otomatik iskeleti çalışmayabilir; o durumda Godot'da kod ile kıvrılma animasyonu yazılır.
- Ses ve müzik Tripo ile üretilmez; ayrı iş.
