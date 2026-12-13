/// Migros Sanal Market scraper.
///
/// Migros Angular SPA; veriyi açık bir REST API'den çekiyor, kimlik doğrulama
/// istemiyor:
///   `GET /rest/search/screens/<slug>-c-<id>?sayfa=N`
///
/// Dönen veri BİM'den çok daha zengin: indirim oranı, liste/satış fiyatı,
/// marka ve gerçek kategori ağacı hazır geliyor.
///
/// DİKKAT: fiyatlar KURUŞ cinsinden (3995 = 39,95 ₺).
library;

import 'dart:convert';
import 'dart:io';

import 'http_util.dart';
import 'normalize.dart';

const _base = 'https://www.migros.com.tr';

/// Gıda dışı üst kategoriler → bizim taksonomimizdeki karşılığı.
/// Ürünün kendi alt kategorisi daha özgül olduğunda o tercih edilir.
const nonFoodCategories = <String, String>{
  'elektronik-c-a6': 'teknoloji',
  'ev-yasam-c-a': 'ev_yasam',
  'deterjan-temizlik-c-7': 'temizlik',
  'kisisel-bakim-kozmetik-saglik-c-8': 'kisisel_bakim',
  'kagit-islak-mendil-c-8d': 'kisisel_bakim',
  'bebek-c-9': 'bebek_cocuk',
  'kitap-kirtasiye-oyuncak-c-118ec': 'kirtasiye_ofis',
  'cicek-c-502': 'bahce_hobi',
  'evcil-hayvan-c-a0': 'petshop',
};

  double? _lira(Object? kurus) {
  if (kurus is num && kurus > 0) return kurus / 100.0;
  return null;
}

List<Map<String, dynamic>> parseScreen(String body, String fallbackCategory) {
  final json = jsonDecode(body) as Map<String, dynamic>;
  final info = (json['data'] as Map?)?['searchInfo'] as Map?;
  final items = (info?['storeProductInfos'] as List?) ?? const [];
  final out = <Map<String, dynamic>>[];

  for (final raw in items) {
    if (raw is! Map) continue;
    final name = raw['name'] as String?;
    if (name == null || name.isEmpty) continue;

    final sku = raw['sku']?.toString() ?? raw['id']?.toString();
    final brand = (raw['brand'] as Map?)?['name'] as String?;
    final leaf = (raw['category'] as Map?)?['name'] as String?;

    final shown = _lira(raw['shownPrice']);
    final regular = _lira(raw['regularPrice']);

    String? image;
    final images = raw['images'] as List?;
    if (images != null && images.isNotEmpty) {
      final urls = (images.first as Map?)?['urls'] as Map?;
      image = (urls?['PRODUCT_DETAIL'] ?? urls?['PRODUCT_LIST']) as String?;
    }

    final pretty = raw['prettyName'] as String?;

    out.add({
      'id': 'migros-$sku',
      'market': 'migros',
      'category': resolveCategory(leaf, name, fallbackCategory),
      'name': name,
      if (brand != null && brand.isNotEmpty) 'brand': brand,
      'price': ?shown,
      // Liste fiyatı yalnızca gerçekten indirim varsa anlamlı.
      if (regular != null && shown != null && regular > shown)
        'oldPrice': regular,
      'imageUrl': ?image,
      if (pretty != null) 'sourceUrl': '$_base/$pretty',
    });
  }
  return out;
}

/// Gıda dışı kategorileri gezip ürünleri toplar.
Future<List<Map<String, dynamic>>> scrapeMigros({int pagesPerCategory = 3}) async {
  final client = newClient();
  final all = <String, Map<String, dynamic>>{};
  try {
    for (final entry in nonFoodCategories.entries) {
      var added = 0;
      for (var page = 1; page <= pagesPerCategory; page++) {
        final url =
            '$_base/rest/search/screens/${entry.key}${page > 1 ? '?sayfa=$page' : ''}';
        try {
          final body = await httpGet(client, url,
              headers: {'accept': 'application/json'});
          final items = parseScreen(body, entry.value);
          if (items.isEmpty) break;
          for (final it in items) {
            all[it['id'] as String] = it;
          }
          added += items.length;
        } catch (e) {
          stderr.writeln('    ${entry.key} s.$page → HATA: $e');
          break;
        }
        await Future<void>.delayed(politeDelay);
      }
      stderr.writeln('    ${entry.key.padRight(34)} → $added ürün');
    }
  } finally {
    client.close(force: true);
  }
  return all.values.toList();
}
