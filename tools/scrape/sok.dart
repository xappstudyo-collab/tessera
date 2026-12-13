/// ŞOK Market (Cepte Şok) scraper.
///
/// ŞOK, Next.js App Router kullanıyor. Ürünler için ayrı bir XHR YOK —
/// sunucuda render edilip RSC payload'ına gömülüyor:
///
///   self.__next_f.push([1,"...\"sku\":{\"id\":\"867144.1\"...}..."])
///
/// `/api/v1/...` uçları kimlik doğrulama istiyor (401), ama sayfanın kendisi
/// istemiyor. Bu yüzden doğru yol payload'ı ayrıştırmak.
///
/// Veri zengin: indirimli + liste fiyatı ve `breadCrumbs` ile gerçek kategori.
library;

import 'dart:convert';
import 'dart:io';

import 'http_util.dart';
import 'normalize.dart';

const _base = 'https://www.sokmarket.com.tr';

/// Gıda dışı kategori sayfaları → taksonomimizdeki karşılığı.
const nonFoodCategories = <String, String>{
  'elektronik-c-22769': 'teknoloji',
  'ev-ve-yasam-c-20898': 'ev_yasam',
  'giyim-ve-ayakkabi-ve-aksesuar-c-20886': 'giyim',
  'kisisel-bakim-ve-kozmetik-c-20395': 'kisisel_bakim',
  'kagit-urunler-c-20875': 'kisisel_bakim',
  'temizlik-c-20647': 'temizlik',
  'oyuncak-c-20644': 'bebek_cocuk',
  'anne-bebek-ve-cocuk-c-20634': 'bebek_cocuk',
  'evcil-dostlar-c-20880': 'petshop',
};

final _pushChunk = RegExp(
  r'self\.__next_f\.push\(\[1,("(?:\\.|[^"\\])*")\]\)',
  dotAll: true,
);

/// Sayfadaki tüm RSC parçalarını birleştirip kaçışlarını çözer.
String unescapePayload(String html) {
  final sb = StringBuffer();
  for (final m in _pushChunk.allMatches(html)) {
    try {
      sb.write(jsonDecode(m.group(1)!) as String);
    } catch (_) {
      // Bozuk parça varsa atla; diğerleri yine de işe yarar.
    }
  }
  return sb.toString();
}

/// `start` konumundaki `{` ile eşleşen `}`'a kadar olan metni döndürür.
/// String içindeki süslü parantezler sayılmaz.
String? _balancedObject(String s, int start) {
  var depth = 0;
  var inString = false;
  var escaped = false;
  for (var i = start; i < s.length; i++) {
    final c = s[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (c == r'\') {
        escaped = true;
      } else if (c == '"') {
        inString = false;
      }
      continue;
    }
    if (c == '"') {
      inString = true;
    } else if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) return s.substring(start, i + 1);
    }
  }
  return null;
}

double? _price(Map<String, dynamic> obj, String key) {
  final v = ((obj['prices'] as Map?)?[key] as Map?)?['value'];
  return v is num && v > 0 ? v.toDouble() : null;
}

/// Çözülmüş payload içindeki ürün nesnelerini normalize şemaya çevirir.
List<Map<String, dynamic>> parseProducts(String payload, String fallbackCategory) {
  // Ürün nesneleri bu imzayla başlıyor; buradan ileri doğru parantez eşlenir.
  final anchor = RegExp(r'\{"id":"[^"]*","hotProductId":');
  final out = <Map<String, dynamic>>[];
  final seen = <String>{};

  for (final m in anchor.allMatches(payload)) {
    final text = _balancedObject(payload, m.start);
    if (text == null) continue;

    Map<String, dynamic> obj;
    try {
      obj = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      continue;
    }

    final product = obj['product'] as Map?;
    final name = product?['name'] as String?;
    if (name == null || name.isEmpty) continue;

    final sku = obj['sku'] as Map?;
    final id = (sku?['id'] ?? product?['id'])?.toString();
    if (id == null || !seen.add(id)) continue;

    // ŞOK'un kendi kategori ağacının yaprağı (ör. "Sağlık Ürünleri").
    String? leaf;
    final crumbs = sku?['breadCrumbs'] as List?;
    if (crumbs != null && crumbs.isNotEmpty) {
      leaf = (crumbs.last as Map?)?['label'] as String?;
    }

    String? image;
    final images = product?['images'] as List?;
    if (images != null && images.isNotEmpty) {
      final im = images.first as Map?;
      final host = im?['host'] as String?;
      final path = im?['path'] as String?;
      if (host != null && path != null) image = '$host/$path';
    }

    final discounted = _price(obj, 'discounted');
    final original = _price(obj, 'original');
    final slug = product?['prettyName'] ?? product?['slug'];

    out.add({
      'id': 'sok-$id',
      'market': 'sok',
      'category': resolveCategory(leaf, name, fallbackCategory),
      'name': name,
      'price': ?discounted,
      if (original != null && discounted != null && original > discounted)
        'oldPrice': original,
      'imageUrl': ?image,
      if (slug is String) 'sourceUrl': '$_base/$slug',
    });
  }
  return out;
}

int? parseTotalPages(String payload) {
  final m = RegExp(r'"totalPages":(\d+)').firstMatch(payload);
  return m == null ? null : int.tryParse(m.group(1)!);
}

Future<List<Map<String, dynamic>>> scrapeSok({int maxPages = 4}) async {
  final client = newClient();
  final all = <String, Map<String, dynamic>>{};
  try {
    for (final entry in nonFoodCategories.entries) {
      var added = 0;
      var pages = 1;
      for (var page = 1; page <= maxPages && page <= pages; page++) {
        final url = '$_base/${entry.key}${page > 1 ? '?page=$page' : ''}';
        try {
          final html = await httpGet(client, url);
          final payload = unescapePayload(html);
          if (page == 1) pages = parseTotalPages(payload) ?? 1;
          final items = parseProducts(payload, entry.value);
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
      stderr.writeln('    ${entry.key.padRight(38)} → $added ürün');
    }
  } finally {
    client.close(force: true);
  }
  return all.values.toList();
}
