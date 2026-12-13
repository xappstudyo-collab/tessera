/// Katalog toplayıcı CLI.
///
///   dart run tools/scrape/main.dart            → assets/data/products.json
///   dart run tools/scrape/main.dart --out x.json
///   dart run tools/scrape/main.dart --only bim,sok
///
/// Bu araç UYGULAMANIN İÇİNDE DEĞİL, CI'da (GitHub Actions) çalışır.
/// Sebebi: bir market yapısını değiştirdiğinde scraper'ı düzeltmek yeterli
/// olur; kullanıcıların uygulamayı güncellemesi gerekmez.
library;

import 'dart:convert';
import 'dart:io';

import '../fetch/browser.dart';
import 'a101.dart';
import 'bim.dart';
import 'carrefour.dart';
import 'migros.dart';
import 'price_history.dart';
import 'sok.dart';

typedef Source = Future<List<Map<String, dynamic>>> Function();

Future<void> main(List<String> args) async {
  String? arg(String name) {
    final i = args.indexOf(name);
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final outPath = arg('--out') ?? 'assets/data/products.json';
  final only = arg('--only')?.split(',').map((s) => s.trim()).toSet();

  final sources = <String, Source>{
    'bim': scrapeBim,
    'sok': scrapeSok,
    'migros': scrapeMigros,
    'a101': scrapeA101,
    'carrefoursa': scrapeCarrefour,
  };
  final labels = {
    'bim': 'BİM',
    'sok': 'ŞOK',
    'migros': 'Migros',
    'a101': 'A101',
    'carrefoursa': 'CarrefourSA',
  };

  // A101 ve CarrefourSA Cloudflare arkasında: HTTP isteği 403 alıyor, sayfayı
  // ancak gerçek bir tarayıcı açabiliyor. Chrome yoksa bu ikisi atlanır —
  // diğer üç market yayına devam eder, katalog eksik ama sağlam kalır.
  final browserSources = {'a101', 'carrefoursa'};
  final hasChrome = HeadlessChrome.findChrome() != null;

  // Diff, dosyanın üzerine yazılmadan ÖNCE alınmalı.
  final previousPrices = readPreviousPrices(outPath);

  final products = <Map<String, dynamic>>[];
  final report = <String, String>{};

  for (final e in sources.entries) {
    final label = labels[e.key]!;
    if (only != null && !only.contains(e.key)) {
      report[label] = 'atlandı';
      continue;
    }
    if (browserSources.contains(e.key) && !hasChrome) {
      report[label] = 'atlandı — Chrome bulunamadı';
      stderr.writeln('  : Chrome yok, atlanıyor');
      continue;
    }
    stderr.writeln('  $label:');
    try {
      final items = await e.value();
      products.addAll(items);
      report[label] = '${items.length} ürün';
    } catch (err) {
      report[label] = 'HATA: $err';
      stderr.writeln('    $err');
    }
  }

  final priceDiff = applyPriceHistory(products, previousPrices);

  products.sort((a, b) {
    final c = (a['market'] as String).compareTo(b['market'] as String);
    if (c != 0) return c;
    final d = (a['category'] as String).compareTo(b['category'] as String);
    return d != 0 ? d : (a['name'] as String).compareTo(b['name'] as String);
  });

  final file = File(outPath);
  await file.parent.create(recursive: true);
  await file.writeAsString(
    const JsonEncoder.withIndent('  ').convert({
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
      'count': products.length,
      'sources': report,
      'products': products,
    }),
    encoding: utf8,
  );

  // --- Özet ---
  stdout.writeln('\n=== KAYNAK DURUMU ===');
  report.forEach((k, v) => stdout.writeln('  ${k.padRight(12)} $v'));

  final byCat = <String, int>{};
  final byMarket = <String, int>{};
  var withImage = 0, withDiscount = 0;
  for (final p in products) {
    byCat.update(p['category'] as String, (v) => v + 1, ifAbsent: () => 1);
    byMarket.update(p['market'] as String, (v) => v + 1, ifAbsent: () => 1);
    if (p['imageUrl'] != null) withImage++;
    if (p['oldPrice'] != null) withDiscount++;
  }

  stdout.writeln('\n=== KATEGORİ DAĞILIMI ===');
  final sorted = byCat.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  for (final e in sorted) {
    stdout.writeln('  ${e.key.padRight(15)} ${e.value}');
  }

  final nonFood = products.where((p) => p['category'] != 'gida').length;
  stdout.writeln('\n=== ÖZET ===');
  stdout.writeln('  market dağılımı : $byMarket');
  stdout.writeln('  toplam          : ${products.length}');
  stdout.writeln('  gıda dışı       : $nonFood');
  stdout.writeln('  görselli        : $withImage');
  stdout.writeln('  indirimli       : $withDiscount');
  stdout.writeln('  fiyat değişimi  : $priceDiff');
  stdout.writeln('  → $outPath');
}
