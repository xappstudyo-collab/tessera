import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:indirimliurunler/data/price_alerts.dart';
import 'package:indirimliurunler/models/market.dart';
import 'package:indirimliurunler/models/product.dart';
import 'package:indirimliurunler/models/product_category.dart';

import '../tools/scrape/price_history.dart';

Product p(
  String id, {
  double? price = 100,
  double? oldPrice,
  double? previousPrice,
}) =>
    Product(
      id: id,
      market: Market.bim,
      category: ProductCategory.teknoloji,
      name: 'Ürün $id',
      price: price,
      oldPrice: oldPrice,
      previousPrice: previousPrice,
    );

void main() {
  group('Fiyat geçmişi (CI tarafı)', () {
    test('ilk çalıştırmada kıyas yok, hata da yok', () {
      final items = [
        {'id': 'a', 'price': 10.0}
      ];
      final diff = applyPriceHistory(items, const {});
      expect(diff.isFirstRun, isTrue);
      expect(items.first.containsKey('previousPrice'), isFalse);
    });

    test('yalnızca fiyatı DEĞİŞEN ürüne previousPrice yazılır', () {
      final items = [
        {'id': 'dusen', 'price': 80.0},
        {'id': 'ayni', 'price': 50.0},
        {'id': 'yeni', 'price': 30.0},
      ];
      final diff = applyPriceHistory(
          items, {'dusen': 100.0, 'ayni': 50.0, 'kaybolan': 7.0});

      expect(items[0]['previousPrice'], 100.0);
      expect(items[1].containsKey('previousPrice'), isFalse,
          reason: 'fiyat değişmediyse geçmiş yazılmamalı');
      expect(items[2].containsKey('previousPrice'), isFalse,
          reason: 'katalogda yeni olan ürünün geçmişi yok');
      expect(diff.dropped, 1);
      expect(diff.raised, 0);
    });

    test('zam da sayılır ama düşüşten ayrı', () {
      final items = [
        {'id': 'a', 'price': 120.0}
      ];
      final diff = applyPriceHistory(items, {'a': 100.0});
      expect(diff.dropped, 0);
      expect(diff.raised, 1);
      expect(items.first['previousPrice'], 100.0);
    });

    test('bozuk önceki dosya taramayı durdurmaz', () {
      final f = File('${Directory.systemTemp.path}/bozuk_katalog.json')
        ..writeAsStringSync('{bu json degil');
      expect(readPreviousPrices(f.path), isEmpty);
      f.deleteSync();
    });

    test('önceki dosyadan fiyatlar okunur', () {
      final f = File('${Directory.systemTemp.path}/katalog_test.json')
        ..writeAsStringSync(jsonEncode({
          'products': [
            {'id': 'a', 'price': 12.5},
            {'id': 'b'},
          ]
        }));
      final map = readPreviousPrices(f.path);
      expect(map, {'a': 12.5});
      f.deleteSync();
    });
  });

  group('Model: iki farklı "eski fiyat"', () {
    test('oldPrice indirim, previousPrice zaman içindeki değişim', () {
      // Marketin ilan ettiği liste fiyatı 150, bizim son taramamız 90.
      final item = p('x', price: 80, oldPrice: 150, previousPrice: 90);
      expect(item.discountPercent, 47, reason: 'oldPrice indirimi anlatır');
      expect(item.priceDropPercent, 11, reason: 'previousPrice değişimi');
    });

    test('previousPrice yoksa düşüş yok', () {
      expect(p('x', price: 80, oldPrice: 150).priceDropPercent, isNull);
    });

    test('zam düşüş sayılmaz', () {
      final item = p('x', price: 120, previousPrice: 100);
      expect(item.priceDropped, isFalse);
      expect(item.priceDropPercent, isNull);
    });
  });

  group('Favori uyarıları', () {
    test('favori olmayan ürün uyarı üretmez', () {
      final alerts = findFavoriteDrops([p('a', price: 50, previousPrice: 90)], {});
      expect(alerts, isEmpty);
    });

    test('favoriye alındığındaki fiyat son taramayı yener', () {
      // Kullanıcı 200'e favorilemiş; son tarama 120'ydi, şimdi 100.
      // Asıl merak ettiği 200 → 100, yani 100 TL'lik düşüş.
      final alerts = findFavoriteDrops(
        [p('a', price: 100, previousPrice: 120)],
        {'a': 200.0},
      );
      expect(alerts.single.source, AlertSource.sinceFavorited);
      expect(alerts.single.drop, 100.0);
    });

    test('favoriden beri düşüş yoksa son taramaya bakılır', () {
      final alerts = findFavoriteDrops(
        [p('a', price: 100, previousPrice: 120)],
        {'a': 90.0},
      );
      expect(alerts.single.source, AlertSource.lastScrape);
      expect(alerts.single.drop, 20.0);
    });

    test('hiç düşüş yoksa uyarı yok', () {
      final alerts = findFavoriteDrops(
        [p('a', price: 130, previousPrice: 120)],
        {'a': 90.0},
      );
      expect(alerts, isEmpty);
    });

    test('fiyatı bilinmeyen favori uyarı üretmez', () {
      final alerts =
          findFavoriteDrops([p('a', price: null)], {'a': 90.0});
      expect(alerts, isEmpty);
    });

    test('en büyük düşüş başa gelir', () {
      final alerts = findFavoriteDrops(
        [
          p('kucuk', price: 90, previousPrice: 100),
          p('buyuk', price: 50, previousPrice: 200),
        ],
        {'kucuk': null, 'buyuk': null},
      );
      expect(alerts.map((a) => a.product.id).toList(), ['buyuk', 'kucuk']);
      expect(alerts.first.dropPercent, 75);
    });
  });
}
