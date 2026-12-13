/// BİM "Aktüel Ürünler" scraper.
///
/// BİM klasik ASP.NET ile server-rendered HTML döndürüyor; Cloudflare yok.
/// Kataloglar `Bim_AktuelTarihKey` ile adresleniyor:
///   /Categories/100/aktuel-urunler.aspx?top=1&Bim_AktuelTarihKey=1732
library;

import 'dart:convert';
import 'dart:io';

import 'package:indirimliurunler/data/category_classifier.dart';

const _base = 'https://www.bim.com.tr';
const _listPath = '/Categories/100/aktuel-urunler.aspx';
const _ua =
    'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120.0 Mobile Safari/537.36';

const _months = {
  'ocak': 1, 'subat': 2, 'mart': 3, 'nisan': 4, 'mayis': 5, 'haziran': 6,
  'temmuz': 7, 'agustos': 8, 'eylul': 9, 'ekim': 10, 'kasim': 11, 'aralik': 12,
};

class Catalog {
  Catalog(this.key, this.label, this.from, this.until);
  final String key;
  final String label;
  final DateTime? from;
  final DateTime? until;
  @override
  String toString() => '[$key] $label';
}

Future<String> _get(HttpClient client, String url) async {
  final req = await client.getUrl(Uri.parse(url));
  req.headers.set('user-agent', _ua);
  req.headers.set('accept-language', 'tr-TR,tr;q=0.9');
  req.followRedirects = true;
  final res = await req.close();
  if (res.statusCode != 200) {
    throw HttpException('HTTP ${res.statusCode} — $url');
  }
  return res.transform(utf8.decoder).join();
}

String _clean(String s) => s
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// "16 Aralık Çarşamba" → tek gün · "01-31 Aralık" → aralık
(DateTime?, DateTime?) _parseLabel(String label) {
  final n = normalizeTr(label).trim();
  final month = _months.entries
      .firstWhere((e) => n.contains(e.key), orElse: () => const MapEntry('', 0))
      .value;
  if (month == 0) return (null, null);
  final year = DateTime.now().year;

  final range = RegExp(r'(\d{1,2})\s*-\s*(\d{1,2})').firstMatch(n);
  if (range != null) {
    return (
      DateTime(year, month, int.parse(range.group(1)!)),
      DateTime(year, month, int.parse(range.group(2)!)),
    );
  }
  final single = RegExp(r'(\d{1,2})').firstMatch(n);
  if (single != null) {
    final d = DateTime(year, month, int.parse(single.group(1)!));
    // Haftalık katalog yayın gününden 6 gün geçerli.
    return (d, d.add(const Duration(days: 6)));
  }
  return (null, null);
}

/// Sayfadaki katalog listesini (tarih anahtarı + etiket) çıkarır.
List<Catalog> parseCatalogs(String html) {
  final seen = <String>{};
  final out = <Catalog>[];
  for (final m in RegExp(r'Bim_AktuelTarihKey=(\d+)"[^>]*>([^<]{3,40})')
      .allMatches(html)) {
    final key = m.group(1)!;
    if (!seen.add(key)) continue;
    final label = _clean(m.group(2)!);
    final (from, until) = _parseLabel(label);
    out.add(Catalog(key, label, from, until));
  }
  return out;
}

/// Bir katalog sayfasındaki ürünleri normalize şemaya çevirir.
List<Map<String, dynamic>> parseProducts(String html, Catalog catalog) {
  final out = <Map<String, dynamic>>[];
  final blocks = html.split('<div class="product col-').skip(1);

  for (final b in blocks) {
    String? pick(RegExp re, [int g = 1]) {
      final m = re.firstMatch(b);
      return m == null ? null : _clean(m.group(g)!);
    }

    final name = pick(RegExp(r'<h2 class="title">(.*?)</h2>', dotAll: true));
    if (name == null || name.isEmpty) continue;

    final brand = pick(RegExp(r'<h2 class="subTitle">(.*?)</h2>', dotAll: true));
    final lira = pick(RegExp(r'class="text quantify">\s*([\d.]+)\s*,'));
    final kurus = pick(RegExp(r'class="kusurArea">.*?class="number">\s*(\d+)',
        dotAll: true));
    // BİM, gizli (display:none) katalog gruplarındaki görselleri lazy-load
    // ediyor: `<img xsrc="...">`. JavaScript grup görünür olunca xsrc'yi
    // src'ye çeviriyor. Sunucudan gelen HTML'de ilk grup `src`, geri kalanı
    // `xsrc` kullanıyor — ikisini de yakala, yoksa ürünlerin çoğu görselsiz kalır.
    final image = pick(RegExp(r'<img[^>]*?\sx?src="([^"]+)"'));
    final url = pick(RegExp(r'<a href="(/aktuel-urunler/.*?)"'));
    final dataId = pick(RegExp(r'data-id="(\d+)"'));

    double? price;
    if (lira != null) {
      price = double.tryParse('${lira.replaceAll('.', '')}.${kurus ?? '00'}');
    }

    final slug = (url ?? name)
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '-')
        .toLowerCase();

    out.add({
      'id': 'bim-${catalog.key}-${dataId ?? slug}',
      'market': 'bim',
      'category': classifyCategory(name, brand),
      'name': name,
      if (brand != null && brand.isNotEmpty) 'brand': brand,
      'price': ?price,
      'imageUrl': ?image,
      if (url != null) 'sourceUrl': '$_base$url',
      if (catalog.from != null) 'validFrom': catalog.from!.toIso8601String(),
      if (catalog.until != null) 'validUntil': catalog.until!.toIso8601String(),
    });
  }
  return out;
}

/// Tüm güncel katalogları gezip ürünleri toplar.
Future<List<Map<String, dynamic>>> scrapeBim({int maxCatalogs = 8}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
  final all = <String, Map<String, dynamic>>{};
  try {
    final index = await _get(client, '$_base$_listPath');
    final catalogs = parseCatalogs(index);
    stderr.writeln('  BİM: ${catalogs.length} katalog bulundu');

    // Halen geçerli kataloglar önce; süresi geçenler ancak yer kalırsa.
    // Aksi halde 8 katalogluk bütçe eski kataloglarla doluyor ve vitrin
    // kullanıcının artık alamayacağı fiyatlarla kalıyor.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    int rank(Catalog c) {
      final until = c.until;
      if (until == null) return 2;
      return until.isBefore(today) ? 1 : 0; // 0 = geçerli, 1 = geçmiş
    }

    catalogs.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
      final ad = a.until?.difference(today).inDays.abs() ?? 9999;
      final bd = b.until?.difference(today).inDays.abs() ?? 9999;
      return ad.compareTo(bd);
    });

    for (final c in catalogs.take(maxCatalogs)) {
      try {
        final page =
            await _get(client, '$_base$_listPath?top=1&Bim_AktuelTarihKey=${c.key}');
        final items = parseProducts(page, c);
        for (final it in items) {
          all[it['id'] as String] = it;
        }
        stderr.writeln('    $c → ${items.length} ürün');
      } catch (e) {
        stderr.writeln('    $c → HATA: $e');
      }
    }
  } finally {
    client.close(force: true);
  }
  return all.values.toList();
}
