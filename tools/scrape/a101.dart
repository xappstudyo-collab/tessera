import 'dart:io';

import '../fetch/browser.dart';
import 'normalize.dart';

/// A101 — Cloudflare arkasında, Next.js App Router.
///
/// Ürünler sunucuda HTML'e render ediliyor (hidrasyondan sonra `__next_f`
/// boşalıyor, XHR hiç yok), ama CSS sınıfları her yayında değişen hash'ler:
/// `f-_eGW_priceValue`. Bu yüzden sınıf adlarına hiç dayanılmıyor.
///
/// Çapa olarak ürün bağlantısının kalıbı kullanılıyor:
///   /anne-bebek-oyuncak/molfix-bebek-bezi-no-5-junior-78-adet_p-23000853
/// Bu kalıp hem ürün kimliğini hem de **kategoriyi** veriyor ve ürün URL'si
/// olduğu için yayından yayına kaymıyor.

/// Katalog sayfası slug'ı → sayfa geneli için yedek kategori.
const a101Pages = <String, String>{
  'aldin-aldin-bu-hafta-brosuru': 'diger',
  'aldin-aldin-gelecek-hafta-brosuru': 'diger',
  'afisler-aldin-aldin-ekstra-bu-hafta-brosuru': 'diger',
  'afisler-haftanin-yildizlari': 'diger',
  'afisler-pati-bu-hafta-brosuru': 'petshop',
};

/// A101'in kendi URL taksonomisi → bizim vitrin kategorilerimiz.
const a101CategorySlugs = <String, String>{
  'anne-bebek-oyuncak': 'bebek_cocuk',
  'kozmetik-kisisel-bakim': 'kisisel_bakim',
  'elektronik': 'teknoloji',
  'giyim-ayakkabi-aksesuar': 'giyim',
  'ev-yasam': 'ev_yasam',
  'oto-bahce-yapi': 'bahce_hobi',
  'kitap-kirtasiye': 'kirtasiye_ofis',
  'temizlik-hijyen': 'temizlik',
  'petshop': 'petshop',
  'market': 'gida',
};

/// Ürün kartının bağlantısı: `/<kategori>/<slug>_p-<id>`
final _productAnchor = RegExp(
  r'<a[^>]*?title="([^"]*)"[^>]*?href="(/([a-z0-9-]+)/[a-z0-9-]*_p-(\d+))"',
);

/// Ürün fotoğrafı `livephotos` yolunda; kampanya rozetleri `Image/get/`
/// yolunda. Ayırt edilmezse kartlara rozet görseli düşer.
final _photo = RegExp(r'src="(https://[^"]*livephotos/[^"]+)"');
final _price = RegExp(r'₺\s*(\d{1,3}(?:\.\d{3})*,\d{2})');

List<Map<String, dynamic>> parseA101(String html, String fallbackCategory) {
  final matches = _productAnchor.allMatches(html).toList();
  final out = <Map<String, dynamic>>[];
  final seen = <String>{};

  for (var i = 0; i < matches.length; i++) {
    final m = matches[i];
    final id = m.group(4)!;
    if (!seen.add(id)) continue;

    // Kartın alanı: bu bağlantıdan, BAŞKA bir ürüne ait ilk bağlantıya kadar.
    // Aynı ürünün görsel ve metin bağlantıları ard arda geldiği için sadece
    // kimliği farklı olan ilk eşleşmede durulur.
    var end = html.length;
    for (var j = i + 1; j < matches.length; j++) {
      if (matches[j].group(4) != id) {
        end = matches[j].start;
        break;
      }
    }
    final card = html.substring(m.start, end);

    final price = parseTrPrice(_price.firstMatch(card)?.group(1));
    if (price == null) continue; // fiyatsız kart vitrine çıkmaz

    final slug = m.group(3)!;
    out.add({
      'id': 'a101_$id',
      'market': 'a101',
      'name': unescapeHtml(m.group(1)!),
      'category': resolveCategory(
        a101CategorySlugs[slug] == null ? null : slug.replaceAll('-', ' '),
        unescapeHtml(m.group(1)!),
        a101CategorySlugs[slug] ?? fallbackCategory,
      ),
      'price': price,
      'imageUrl': ?_photo.firstMatch(card)?.group(1),
      'sourceUrl': 'https://www.a101.com.tr${m.group(2)}',
    });
  }
  return out;
}

Future<List<Map<String, dynamic>>> scrapeA101() async {
  final chrome = await HeadlessChrome.launch();
  final all = <Map<String, dynamic>>[];
  final seen = <String>{};
  try {
    for (final entry in a101Pages.entries) {
      try {
        final html = await chrome.open(
          'https://www.a101.com.tr/${entry.key}',
          waitFor: 'a[href*="_p-"][title]',
        );
        if (isBlockedPage(html)) {
          stderr.writeln('    Cloudflare otomatik erişimi reddetti — '
              'bu kaynak için durduruluyor.');
          break;
        }
        final items = parseA101(html, entry.value);
        var added = 0;
        for (final item in items) {
          if (seen.add(item['id'] as String)) {
            all.add(item);
            added++;
          }
        }
        stdout.writeln('    ${entry.key.padRight(42)} → $added ürün');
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
