# İndirimli Ürünler

Türkiye zincir marketlerinin **gıda dışı aktüel ürünlerini** tek grid'de toplayan
Flutter uygulaması.

---

## "Sunucusuz" ne demek? — Mimarinin kalbi

İki farklı şey karıştırılıyor:

| | Sunucu YÖNETMEMEK | Backend'i HİÇ OLMAMASI |
|---|---|---|
| Maliyet | ~0 | 0 |
| Market HTML'i değişince | scraper'ı düzeltirsin, **kullanıcı güncelleme yapmaz** | uygulama bozulur, **Play Store güncellemesi şart** |
| A101 / CarrefourSA | ✅ CI'da headless tarayıcıyla geçilir | ❌ Cloudflare telefonu geçirmez |
| Market sitelerine yük | 4 istek / 6 saat | her kullanıcı × her açılış |
| Puan / reklam / davet | ✅ doğrulanabilir | ❌ root'lu cihazda kırılır |

Bu proje **birinciyi** uyguluyor. Kendi sunucun yok, ama kırılgan istemci
scraping'i de yok:

```
GitHub Actions (cron, 6 saat)
        │
        ├── dart run tools/scrape/main.dart
        │        └── BİM · ŞOK · Migros · A101 · CarrefourSA
        │
        ▼
   data/products.json   ──(commit)──►  jsDelivr CDN  ──►  Flutter uygulaması
                                                            (sadece OKUR)
```

Uygulama hiçbir market sitesine dokunmaz. Tek bir statik JSON okur.

---

## Kaynak durumu (13 Aralık 2026 itibarıyla ölçüldü)

| Market | HTTP | Teknoloji | Durum |
|---|---|---|---|
| **BİM** | 200 | ASP.NET, server-rendered | ✅ **492 ürün** — 15 haftalık katalog |
| **ŞOK** | 200 | Next.js, RSC payload | ✅ **551 ürün** — 9 gıda dışı kategori |
| **Migros** | 200 | Angular + açık REST API | ✅ **738 ürün** — 9 gıda dışı kategori |
| **A101** | **403** → ✅ | Cloudflare + Next.js | ✅ headless tarayıcı ile — 5 katalog |
| **CarrefourSA** | **403** → ✅ | Cloudflare + SAP Hybris | ✅ headless tarayıcı ile — 12 kategori |

> A101 ve CarrefourSA düz HTTP isteğine 403 veriyor. Gerçek bir tarayıcı
> açınca geçiyorlar — ama bunu **telefon yapamaz**: JS challenge'ı çözmek
> tam bir tarayıcı motoru ister. Bu ikisinin varlığı, "uygulama veriyi
> doğrudan çeksin" planının neden yürümediğinin kanıtı.

**Not:** CarrefourSA'daki %89,28 hisse A101'in sahibi Yeni Mağazacılık'a
satıldı (onay bekliyor). Tamamlanırsa iki kaynak tek kaynağa inebilir.

---

## Proje yapısı

```
lib/
  core/
    theme.dart                  Material 3 teması
    format.dart                 ₺ ve tarih biçimlendirme (ek paket yok)
  models/
    market.dart                 5 zincir + marka renkleri
    product_category.dart       Gıda dışı odaklı taksonomi
    product.dart               Normalize ürün şeması
  data/
    category_classifier.dart    Türkçe anahtar kelime sınıflandırıcı (saf Dart)
    product_repository.dart     CDN-öncelikli, gömülü veriye düşen kaynak
  ui/
    home_page.dart              Filtreler + responsive grid
    widgets/product_card.dart   Ürün kartı

tools/scrape/
  bim.dart                      BİM scraper (çalışıyor)
  main.dart                     Toplayıcı CLI + regresyon raporu

assets/data/products.json       Gömülü tohum veri (ilk açılış / çevrimdışı)
data/products.json              CI çıktısı (CDN'den servis edilir)
.github/workflows/katalog.yml   6 saatlik cron
```

---

## Kategori sınıflandırıcı — Türkçe neden zor?

Marketler ortak taksonomi yayınlamıyor, o yüzden ürün adından sınıflandırıyoruz.
Düz `contains` Türkçe'de çöküyor:

| Problem | Örnek | Çözüm |
|---|---|---|
| Ekler | `krem` aranır, ürün **Kremi** | önek eşleşmesi |
| Yumuşama k→ğ | `bardak` aranır, ürün **bardağı** | gövdeyi 1 harf kısalt |
| Yumuşama p→b | `çorap` aranır, ürün **çorabı** | aynı |
| `İ` / `ı` | Dart'ın `toLowerCase()`i bozar | elle karakter eşlemesi |
| Özgüllük | **çerezlik** (mutfak) vs **çerez** (gıda) | skor = kelime uzunluğu |

Sonuç: 492 üründe sınıflandırılamayan **7 tane** (%1,4).

```
gida 187 · mutfak 71 · ev_yasam 48 · giyim 46 · teknoloji 27
bahce_hobi 26 · kisisel_bakim 26 · bebek_cocuk 21 · kirtasiye_ofis 20
temizlik 13 · diger 7                         → gıda dışı: 305
```

Marka bilerek sınıflandırmaya katılmaz: "Mutfağım" (donuk sebze markası) gibi
isimler ürünü yanlış kategoriye çekiyor.

---

## Kullanım

```bash
flutter pub get

# Katalogları yerel olarak topla → assets/data/products.json
dart run tools/scrape/main.dart

# Çalıştır
flutter run                     # Android / iOS
flutter run -d chrome           # web

flutter test                    # sınıflandırıcı testleri
flutter analyze                 # 0 uyarı hedefi
```

### CDN'i bağlamak

Repo GitHub'a bağlandıktan sonra `lib/main.dart` içinde:

```dart
static const String? catalogUrl =
    'https://cdn.jsdelivr.net/gh/xappstudyo-collab/tessera@main/data/products.json';
```

`null` kaldığı sürece uygulama gömülü veriyle çalışır.

---

## Sırada ne var

1. **ŞOK + Migros parser** — ikisi de erişilebilir, sadece veri çıkarma yazılacak
2. **A101 + CarrefourSA** — CI'da Playwright adımı (telefonda imkânsız)
3. **Ürün detay sayfası** — fiyat geçmişi, "haberdar et"
4. **Puan / ödüllü reklam / davet** — bu katman **doğrulanabilir backend ister**
   (Firebase veya Supabase ücretsiz katmanı). İstemci taraflı puan root'lu
   cihazda anında kırılır; reklam ödülü server-side verification (SSV) olmadan
   verilemez.

---

## Yasal notlar

- Katalog içerikleri ve görselleri marketlerin telif hakkındadır. Görseller
  **hotlink** ediliyor; üretimde kendi CDN'ine kopyalamak veya izin almak gerekir.
- Veri toplama sıklığı düşük tutulmalı (6 saat), robots.txt'e uyulmalı.
- Puan/çekiliş katmanı için Milli Piyango mevzuatı (çekiliş izni), KVKK,
  ETBİS ve Google Play "Contests" politikası ayrıca değerlendirilmeli.

---

## Gerçek Android telefonda çalıştırma

> **Phone Link / "Telefonum" uygulaması İŞE YARAMAZ.**
> Ekranı yansıtır, bildirim ve mesaj aktarır — ama bir **ADB transport'u
> açmaz**. `flutter run` adb üzerinden konuşur, Phone Link üzerinden değil.
> Telefon Phone Link'te bağlı görünürken bile `adb devices` boş döner.

Doğru yol — ikisinden biri:

### A) USB kablosuyla (en basit)

1. Telefon: **Ayarlar → Telefon hakkında → Yapı numarası**na 7 kez dokun
2. **Ayarlar → Geliştirici seçenekleri → USB hata ayıklama** → aç
3. Kabloyla bağla, telefonda çıkan **"USB hata ayıklamaya izin ver"** uyarısını onayla
4. `flutter devices` → telefon listede görünmeli
5. `flutter run`

### B) Kablosuz (Android 11+)

```powershell
# Telefon: Geliştirici seçenekleri → Kablosuz hata ayıklama → Cihazı eşleştir
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" pair 192.168.1.x:PORT
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" connect 192.168.1.x:PORT
```

Sonra `flutter run`.

### Neden gerçek cihaz gerekiyor?

Web önizlemesinde **ürün görselleri gelmiyor** — `cdn1.bim.com.tr`
`Access-Control-Allow-Origin` başlığı göndermiyor, tarayıcı CORS ile engelliyor:

```
Access to fetch at 'https://cdn1.bim.com.tr/uploads/aktuel-urunler/...jpg'
from origin 'http://localhost:8080' has been blocked by CORS policy
```

**CORS yalnızca tarayıcı kuralıdır.** Android ve iOS'ta böyle bir kısıt yok;
görseller gerçek cihazda sorunsuz yüklenir. Yani web önizlemesi düzen ve
filtreleri doğrulamak için iyi, görselleri doğrulamak için işe yaramaz.

---

## Scraper'da yakalanan tuzaklar

Gerçek cihazda test edilmeden fark edilmeyen üç hata — hepsinin regresyon
testi `test/scraper_test.dart` içinde:

### 1. `xsrc` ile lazy-load edilen görseller

BİM, katalog sayfasındaki ürünleri gruplara bölüp görünmeyenleri
`style="display:none"` ile gizliyor. Bu gizli gruplardaki görseller:

```html
<img xsrc="https://cdn1.bim.com.tr/...jpg" class="img-fluid" />
```

`src` değil **`xsrc`**. JavaScript, grup görünür olunca `xsrc`'yi `src`'ye
çeviriyor. Sunucudan gelen ham HTML'de yalnızca ilk grup `src` kullanıyor.
Yalnızca `src` aranırsa ürünlerin büyük kısmı görselsiz kalıyor —
uygulamada boş kartlar olarak görünür, hiçbir hata da vermez.

### 2. "Bisiklet yaka" bisiklet değildir

`BİSİKLET YAKA TSHİRT` → anahtar kelime `bisiklet` (spor) eşleşince ürün
`bahce_hobi` kategorisine düşüyordu. Çözüm: `bisiklet yaka` (13 karakter)
kalıbını `giyim`e eklemek — skorlama en uzun eşleşmeyi seçtiği için
`bisiklet`i (8 karakter) yeniyor.

### 3. Süresi geçmiş kataloglar vitrini dolduruyordu

Scraper bugüne en yakın 8 kataloğu alıyordu; bu "en yakın" hesabı geçmişi de
kapsadığı için bütçe eski kataloglarla doluyor, kullanıcı artık alamayacağı
fiyatları görüyordu. Artık geçerli kataloglar önceliklendiriliyor, uygulama
da süresi geçenleri gizliyor ("Geçmiş" filtresiyle görülebilir — fiyat
geçmişi için veri saklanıyor).

### Cihazda görülen düzen hatası

Sabit `childAspectRatio` ile kart yüksekliği verilince uzun ürün adları
`BOTTOM OVERFLOWED BY 17 PIXELS` hatasına yol açıyordu. Sihirli sayıyı
büyütmek yerine yapı değiştirildi: görsel `Expanded` ile kalan alanı yutuyor,
metin ihtiyacı kadar yer alıyor. Artık yazı ölçeği ne olursa olsun taşma
imkânsız.

---

## Üç marketin veri mimarisi — üç ayrı yöntem

Aynı işi yapan üç market, veriyi tamamen farklı veriyor:

| | BİM | ŞOK | Migros |
|---|---|---|---|
| Teknoloji | ASP.NET | Next.js App Router | Angular SPA |
| Veri nerede | HTML'in içinde | RSC payload'ında | REST API'de |
| Ayrıştırma | regex | payload çöz + parantez eşle | `jsonDecode` |
| Kategori | ❌ yok (katalog) | ✅ `breadCrumbs` | ✅ `categoryAscendants` |
| Liste fiyatı | ❌ yok | ✅ `prices.original` | ✅ `regularPrice` |
| Fiyat birimi | TL | TL | **kuruş** (3995 = 39,95 ₺) |
| Sayfalama | tarih anahtarı | `?page=N` + `totalPages` | `?sayfa=N` + `pageCount` |

### ŞOK: RSC payload'ı

ŞOK ürünler için **XHR yapmıyor** — sunucuda render edip sayfaya gömüyor:

```js
self.__next_f.push([1,"...\"hotProductId\":null,\"sku\":{\"id\":\"867144.1\"..."])
```

`/api/v1/...` uçları `401 UNAUTHORIZED` veriyor, ama sayfanın kendisi herkese
açık. Yöntem: tüm `push` parçalarını birleştir, kaçışlarını çöz, ürün
nesnelerini parantez eşleyerek çıkar. Parantez eşleme **string içini saymaz** —
yoksa adında `{` geçen bir ürün ayrıştırmayı bozardı.

### Migros: açık REST API

Kimlik doğrulama gerektirmeyen en temiz kaynak:

```
GET /rest/search/screens/<slug>-c-<id>?sayfa=N
GET /rest/categories
```

⚠️ **Fiyatlar kuruş cinsinden.** `shownPrice: 3095` → 30,95 ₺. Yüze bölmeyi
unutmak fiyatları 100 kat şişirir ve hiçbir hata vermez.

### Kategori çözümü — marketin kendi verisi esas

Anahtar kelime tahmini artık sadece boşluk doldurucu. Sıra:

1. **Ürünün yaprak kategorisi** — ŞOK `breadCrumbs`, Migros `category.name`.
   Retailer'ın kendi taksonomisi; tahminden çok daha güvenilir.
2. **Ürün adı** — sınıflandırıcı (BİM'de tek seçenek, çünkü BİM kategori vermiyor).
3. **Sayfanın üst kategorisi** — son çare.

Sonuç: 1.781 üründe sınıflandırılamayan **7 tane** (%0,4).

---

## Cloudflare'in arkası: headless tarayıcı

A101 ve CarrefourSA düz HTTP isteğine **403** veriyor. Gerçek bir tarayıcı
açınca ikisi de geçiyor (ölçüldü: A101 4,1 sn, CarrefourSA 4,8 sn).

### Neden Playwright değil, Dart + CDP

Playwright Node ister. Bu makinede Node yok — yani Playwright'la yazılan bir
fetcher **yerelde hiç çalıştırılamaz**, yalnızca CI'da. Kör kod demek.

`dart:io` WebSocket açabildiği için Chrome DevTools Protokolü doğrudan
konuşuluyor: ek bağımlılık yok, aynı araç zincirinde kalınıyor ve her şey
yerelde çalıştırılabiliyor. Sürücü ~170 satır: `tools/fetch/browser.dart`.

### Taşıyıcı ile ayrıştırıcı ayrı

Tarayıcı **yalnızca taşıyıcı**: sayfayı açar, HTML'i verir. Ayrıştırma saf
Dart fonksiyonlarında yapılır (`parseA101`, `parseCarrefour`) — girdisi
`String`, çıktısı `Map`. Böylece parser'lar tarayıcı açmadan test edilebiliyor.

Beklemede sabit süre yok; beklenen içeriğin belirmesi yoklanıyor. Challenge
hızlı geçerse boşuna beklenmiyor, yavaş geçerse erken pes edilmiyor.

### A101: hash'li sınıflara güvenme

A101 de Next.js, ama ürünler hidrasyondan sonra DOM'da — `__next_f` boşalmış,
XHR hiç yok. CSS sınıfları her yayında değişen hash'ler (`f-_eGW_priceValue`),
onlara dayanmak kırılgan olurdu.

Çapa olarak **ürün bağlantısının kalıbı** kullanılıyor:

```
/anne-bebek-oyuncak/molfix-bebek-bezi-no-5-junior-78-adet_p-23000853
   └── kategori                                              └── kimlik
```

Bir tuzak: kartta önce kampanya **rozeti** geliyor, ürün fotoğrafı sonra.
Ayırt eden şey yol — ürün fotoğrafları `livephotos` altında, rozetler değil.
Ayrıca her ürünün iki bağlantısı var (metin + görsel), tekilleştirme şart.

### CarrefourSA: en zengin kaynak

Her ürün için sayfada gizli bir `div.dataLayerItemData` var ve ürünün tamamını
`data-*` niteliklerinde taşıyor: kimlik, ad, marka, **üç seviyeli kategori**,
güncel fiyat, liste fiyatı, indirim, görsel. Analitik (GTM) için konduğundan
sunum katmanından bağımsız — tasarım değişse de yerinde kalıyor.

İki incelik: marka alanı bazen çözülmüş ad ("ALTUS"), bazen iç kod
("BRN-1392") taşıyor; görsel 96×96 geliyor, kart için 600×600'e yükseltiliyor.

Sayfalama yok — kategori sayfası ürünlerin tamamını tek seferde veriyor. Ama
sayfa içinden `fetch` ile istenince boş dönüyor; gerçek bir gezinme gerekiyor.

### CI'da bu ikisi yayını durdurmaz

Cloudflare veri merkezi IP'lerine ev bağlantılarından **çok daha sert**
davranıyor. GitHub runner'ında A101/CarrefourSA takılabilir. Bu yüzden
workflow'da bu ikisi "elden geldiğince": takılırlarsa uyarı verilir, yayın
devam eder. Diğer üç market için eşik sert — biri çökerse yayın durur.

Chrome yoksa (yerel geliştirme) bu iki kaynak sessizce atlanır.

### Bu ikisi ne kadar veriyor — ve neden sınırlı

Ölçülen davranış: her iki site de bir tarayıcı oturumunda **ilk sayfayı**
geçiriyor, sonrakilere `Attention Required` döndürüyor. 20 saniye arayla
denendi, değişmedi — yani hız sınırı değil, oturum bazlı bot skoru.

Her sayfa için yeni oturum açmak bunu atlatırdı; **yapılmadı**. Bot korumasını
atlatmak sitenin açıkça belirttiği isteğe karşı gelmek olur. Bunun yerine
scraper engel sayfasını tanıyıp (`isBlockedPage`) o kaynak için **duruyor**.

Pratik sonuç: sayfa listelerinin **başına en değerli sayfa** konuyor, çünkü
geçen tek sayfa o oluyor.

| Market | Alınan | Kaynak |
|---|---|---|
| A101 | ~169 ürün | Aldın Aldın bu hafta broşürü |
| CarrefourSA | ~142 ürün | Kişisel Bakım kategorisi |

A101'in `robots.txt`'i katalog sayfalarına izin veriyor (yalnızca arama
sayfaları yasak). CarrefourSA'nın `robots.txt`'i Cloudflare arkasında —
okunamıyor bile.

Daha fazlası isteniyorsa doğru yol teknik değil ticari: bu iki zincirin
kurumsal veri / bayi programına başvurmak.

---

## Ürün detay sayfası

Grid'den bir karta dokununca açılır; görsel Hero geçişiyle yerinde büyür.

Asıl değeri **"Diğer marketlerde benzer"** bölümü: beş zincirin katalogları tek
yerde olduğu için aynı tür ürünün başka markette kaça satıldığı görülüyor,
fiyat farkı da yazılı ("40,45 ₺ pahalı").

### Eşleştirmede iddia neden ölçülü

İlk denenen naif kelime örtüşmesi ürünlerin %53'üne eş buluyordu — ama çöp:

```
"Triathlon T-250 Pilates Yoga Bar MOR"  ↔  "Gliss MOR Şampuan 250 ml"
```

Renk ("mor") ve sayı ("250") üzerinden eşleşmiş. Böyle bir kıyası kullanıcıya
fiyat karşılaştırması diye göstermek, özelliğin hiç olmamasından kötü olurdu.

Çözüm, eşleşmeyi ayırt ediciliği olan kelimelere dayandırmak: renk, ambalaj,
ölçü ve dolgu kelimeleri ("beyaz", "paket", "500", "süper") atılıyor. Üstüne:

- **aynı kategori zorunlu**
- ya **iki** ayırt edici kelime ortak, ya da **marka aynı** olup bir kelime tutar

Oran %53'ten **%21,5'e** indi — az ama savunulabilir. Yukarıdaki yanlış pozitif
artık reddediliyor ve bu bir regresyon testi (`similar_products_test.dart`).

Eşleştirme ada dayanıyor, barkoda değil. Bu yüzden ekranda "aynı ürün" değil
**"Ada göre eşleştirildi, aynı ürün olmayabilir"** yazıyor.

### Görsel yükleme tek yerde

`cached_network_image` web'de çalışmıyor (disk önbelleği `sqflite` istiyor).
Bu bir kez kartta çözülmüştü; detay sayfası yazılırken `CachedNetworkImage`
doğrudan kullanılınca **aynı hata geri geldi**. Artık ortak bir widget var —
`ui/widgets/product_image.dart` — ve proje genelinde `CachedNetworkImage`
doğrudan hiçbir yerde kullanılmıyor, yani hata üçüncü kez tekrarlanamaz.

---

## Telefona kablosuz bağlanmak

Android'in "Kablosuz hata ayıklama" özelliği her açılışta **rastgele bir port**
seçiyor; elle yazılan port bir süre sonra tutmuyor. İki çözüm var:

**Sabit port (kalıcı, önerilen).** Bir kerelik USB gerekir, sonrası tamamen
kablosuz:

```
adb -s <USB_SERI> tcpip 5555
adb connect <TELEFON_IP>:5555
```

Port artık hep 5555. Telefon yeniden başlatılana kadar kalıcı.

**Kablosuz keşif (kablo hiç yok).** Portu mDNS duyurusundan okur:

```
powershell -ExecutionPolicy Bypass -File tools\telefon-baglan.ps1
```

Önce son başarılı adresi dener (`tools/.telefon-adresi`, depoya girmez),
bulamazsa güncel portu mDNS duyurusundan kendisi bulur. Adresi elle
vermek için: `-Adres 192.168.x.x:5555`.

---

## Favoriler ve fiyat düşüşü

### Önce eksik olan şey: kıyas noktası

"Fiyat düştü" diyebilmek için eski fiyat lazım. Katalog her taramada sıfırdan
yazıldığı için eski fiyat hiçbir yerde kalmıyordu.

Kıyas noktasını **cihazda** tutmak yanlış olurdu: kullanıcı ürünü favorilemeden
önceki düşüşü kaçırır, uygulamayı yeni kuran hiçbir şey göremez.

Bu yüzden diff **CI'da** alınıyor. Scraper yazmadan önce bir önceki çıktıyı
okuyup fiyatı değişen ürünlere `previousPrice` ekliyor. Düşüş bilgisi katalogla
birlikte CDN'den herkese gidiyor — ilk açılışta bile dolu geliyor.

### İki ayrı "eski fiyat" var, karıştırılmamalı

| Alan | Ne demek | Kaynak |
|---|---|---|
| `oldPrice` | Marketin aynı anda ilan ettiği liste fiyatı | Marketin kendisi |
| `previousPrice` | Bizim bir önceki taramamızdaki fiyat | Bizim diff'imiz |

İlki anlık bir indirimi anlatır (üstü çizili gösterilen), ikincisi zaman
içindeki değişimi. Bir ürün ikisine birden sahip olabilir. Bu ayrım bir
regresyon testiyle korunuyor.

### Favoriler

Cihazda saklanır (`shared_preferences`), sunucu yok. Sadece kimlik değil,
**favoriye alındığı andaki fiyat** da saklanıyor — çünkü `previousPrice`
yalnızca ~6 saatlik pencereyi kapsıyor, oysa kullanıcının asıl merak ettiği
"beğendiğimden beri ne oldu".

Uyarı üretilirken önce favoriye alınan ana bakılır (daha uzun pencere), düşüş
yoksa son taramaya. Hangisine göre düştüğü kullanıcıya ayrı söylenir.

### Alarm ne zaman çalışır — ve ne zaman çalışmaz

Uygulama açıldığında gridin üstünde şerit çıkar: "3 favorinin fiyatı düştü".

**Arka planda bildirim yok.** Bunun için WorkManager (Android) ve
BGTaskScheduler (iOS) gerekir, ve ikisi de güvenilmez:

- iOS, arka plan görevinin ne zaman çalışacağına kendi karar verir; uygulamayı
  seyrek açan kullanıcıda haftalarca hiç çalışmayabilir.
- MIUI/Xiaomi gibi Android sürümleri arka plan işini agresifçe öldürür —
  kullanıcı pil optimizasyonunu elle kapatmazsa çalışmaz.

Söz verilen bir bildirimin gelmemesi, hiç vaat etmemekten kötü. Gerçekten
güvenilir push istenirse doğru yol sunucu tarafı (FCM) — ve o, bu projenin
"sunucusuz" tercihini bozar. Bilinçli bir takas.

### Rozet metninde ok karakteri kullanılmaz

Fiyat düşüşü rozeti önce `↓ %25` yazıyordu. Web'de **tofu kutusu** olarak
çizildi: Flutter ikon fontunu tree-shake ediyor ve bu karakter altta kalıyor.
Artık `Icons.south` ikonu kullanılıyor — her platformda aynı çiziliyor.
