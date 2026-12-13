import 'dart:io';

import '../fetch/browser.dart';
import 'normalize.dart';

/// CarrefourSA — Cloudflare arkasında, SAP Hybris.
///
/// Beş marketin en zengin kaynağı: her ürün için sayfada gizli bir
/// `div.dataLayerItemData` var ve ürünün tamamını `data-*` niteliklerinde
/// taşıyor — kimlik, ad, marka, **üç seviyeli kategori**, güncel fiyat, liste
/// fiyatı, indirim ve görsel. Bu nitelikler analitik (GTM) için konduğu için
/// sunum katmanından bağımsız; tasarım değişse de yerinde kalıyor.
///
/// Sayfalama yok: kategori sayfası ürünlerin tamamını tek seferde veriyor.
/// Ancak sayfa içinden `fetch` ile istenince boş dönüyor; gerçek bir gezinme
/// gerekiyor — bu yüzden headless tarayıcı taşıyıcı olarak şart.

/// Kategori yolu → sayfa geneli için yedek kategori.
/// 9xxx kimlikli sayfalar kampanya sayfası, kalıcı değil; yalnızca
/// 1xxx–2xxx aralığındaki gerçek taksonomi kullanılıyor.
const carrefourCategories = <String, String>{
  '/kisisel-bakim/c/1674': 'kisisel_bakim',
  '/kisisel-bakim-aletleri/c/1696': 'kisisel_bakim',
  '/kagit-urunleri-/c/1821': 'kisisel_bakim',
  '/temizlik-urunleri/c/1556': 'temizlik',
  '/bebek-urunleri/c/1846': 'bebek_cocuk',
  '/oyuncak-ve-oyunlar/c/2128': 'bebek_cocuk',
  '/kirtasiye/c/2149': 'kirtasiye_ofis',
  '/elektronik/c/2286': 'teknoloji',
  '/mutfak-urunleri/c/1965': 'mutfak',
  '/mutfak-aletleri/c/2207': 'mutfak',
  '/giyim/c/1013': 'giyim',
  '/pet-shop/c/2054': 'petshop',
};

final _block = RegExp(r'<div class="dataLayerItemData[^"]*"([^>]*)>');
final _attr = RegExp(r'''data-([a-z_0-9]+)="([^"]*)"''');

/// Marka alanı bazen çözülmüş ad ("ALTUS"), bazen iç kod ("BRN-1392") taşıyor.
final _brandCode = RegExp(r'^BRN-\d+$');

/// Görsel 96x96 küçük hâliyle geliyor; kart için büyüğü isteniyor.
String _upscale(String url) =>
    url.replaceFirst(RegExp(r'/mnresize/\d+/\d+/'), '/mnresize/600/600/');

List<Map<String, dynamic>> parseCarrefour(String html, String fallback) {
  final out = <Map<String, dynamic>>[];
  final seen = <String>{};

  for (final block in _block.allMatches(html)) {
    final a = <String, String>{};
    for (final m in _attr.allMatches(block.group(1)!)) {
      a[m.group(1)!] = unescapeHtml(m.group(2)!);
    }

    final id = a['item_id'];
    final name = a['item_name'];
    final price = double.tryParse(a['price'] ?? '');
    if (id == null || name == null || name.isEmpty || price == null) continue;
    if (!seen.add(id)) continue;
    if (a['in_stock'] == 'false') continue; // stokta yoksa vitrine çıkmaz

    final listPrice = double.tryParse(a['first_price'] ?? '');
    final brand = a['item_brand'];
    final image = a['imageurl'];

    out.add({
      'id': 'carrefoursa_$id',
      'market': 'carrefoursa',
      'name': name,
      'brand': ?(brand != null && brand.isNotEmpty && !_brandCode.hasMatch(brand)
          ? brand
          : null),
      // Kategori sırası: en dar olandan en genişe.
      'category': resolveCategory(
        [a['item_category3'], a['item_category2'], a['item_category']]
            .firstWhere((c) => c != null && c.isNotEmpty, orElse: () => null),
        name,
        fallback,
      ),
      'price': price,
      'oldPrice': ?(listPrice != null && listPrice > price ? listPrice : null),
      'imageUrl': ?(image != null && image.isNotEmpty ? _upscale(image) : null),
    });
  }
  return out;
}

Future<List<Map<String, dynamic>>> scrapeCarrefour() async {
  final chrome = await HeadlessChrome.launch();
  final all = <Map<String, dynamic>>[];
  final seen = <String>{};
  try {
    for (final entry in carrefourCategories.entries) {
      try {
        final html = await chrome.open(
          'https://www.carrefoursa.com${entry.key}',
          waitFor: '.dataLayerItemData',
        );
        if (isBlockedPage(html)) {
          stderr.writeln('    Cloudflare otomatik erişimi reddetti — '
              'bu kaynak için durduruluyor.');
          break;
        }
        final items = parseCarrefour(html, entry.value);
        var added = 0;
        for (final item in items) {
          if (seen.add(item['id'] as String)) {
            all.add(item);
            added++;
          }
        }
        stdout.writeln('    ${entry.key.padRight(34)} → $added ürün');
        // Siteyi yormamak için sayfalar arası nazik bekleme.
        await Future<void>.delayed(const Duration(seconds: 8));
      } catch (e) {
        stderr.writeln('    ${entry.key} atlandı: $e');
      }
    }
  } finally {
    await chrome.close();
  }
  return all;
}
