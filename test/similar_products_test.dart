import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:indirimliurunler/data/similar_products.dart';
import 'package:indirimliurunler/models/market.dart';
import 'package:indirimliurunler/models/product.dart';
import 'package:indirimliurunler/models/product_category.dart';

Product p(
  String id,
  Market market,
  String name, {
  ProductCategory category = ProductCategory.teknoloji,
  String? brand,
  double price = 100,
}) =>
    Product(
      id: id,
      market: market,
      category: category,
      name: name,
      brand: brand,
      price: price,
    );

void main() {
  group('Ayırt edici kelimeler', () {
    test('renk ve ölçü kelimeleri elenir', () {
      final t = contentTokens('Triathlon T-250 Pilates Yoga Bar Mor');
      expect(t, contains('pilates'));
      expect(t, contains('yoga'));
      expect(t, isNot(contains('mor')), reason: 'renk ayırt edici değil');
      expect(t, isNot(contains('250')), reason: 'ölçü ayırt edici değil');
    });

    test('ambalaj ve dolgu kelimeleri elenir', () {
      final t = contentTokens("Süper Kalite Yeni Paket Kulaklık 2'li 500 gr");
      expect(t, contains('kulaklik'));
      expect(t, isNot(contains('paket')));
      expect(t, isNot(contains('super')));
      expect(t, isNot(contains('kalite')));
    });
  });

  group('Eşleştirme', () {
    test('renk/sayı üzerinden yanlış eşleşme kurulmaz', () {
      // Ölçülen gerçek bir yanlış pozitif: ikisi de "mor" ve "250" taşıyor.
      final hedef = p('1', Market.a101, 'Triathlon T-250 Pilates Yoga Bar Mor',
          category: ProductCategory.bahceHobi);
      final yanlis = p('2', Market.carrefoursa,
          'Gliss Blonde Perfector Onarıcı Mor Şampuan 250 ml',
          category: ProductCategory.bahceHobi);
      expect(findSimilar(hedef, [yanlis]), isEmpty);
    });

    test('aynı kategori zorunlu', () {
      final hedef = p('1', Market.a101, 'Philips Led Ampul',
          category: ProductCategory.teknoloji);
      final baskaKat = p('2', Market.migros, 'Philips Led Ampul',
          category: ProductCategory.gida);
      expect(findSimilar(hedef, [baskaKat]), isEmpty);
    });

    test('aynı market eşleşmez', () {
      final hedef = p('1', Market.a101, 'Philips Led Ampul');
      final ayniMarket = p('2', Market.a101, 'Philips Led Ampul');
      expect(findSimilar(hedef, [ayniMarket]), isEmpty);
    });

    test('iki ayırt edici kelime tutarsa eşleşir', () {
      final hedef = p('1', Market.a101, 'Sunny Led Ampul Beyaz 9W');
      final es = p('2', Market.migros, 'Philips Led Ampul Sarı 8W');
      expect(findSimilar(hedef, [es]).single.id, '2');
    });

    test('marka aynıysa tek kelime yeter', () {
      final hedef = p('1', Market.a101, 'Arzum Blender', brand: 'Arzum');
      final es = p('2', Market.sok, 'Arzum Doğrayıcı', brand: 'Arzum');
      expect(findSimilar(hedef, [es]).single.id, '2');
    });

    test('marka farklıysa tek kelime yetmez', () {
      final hedef = p('1', Market.a101, 'Arzum Blender', brand: 'Arzum');
      final zayif = p('2', Market.sok, 'Fakir Doğrayıcı Blender', brand: 'Fakir');
      // Yalnızca "blender" ortak → eşik altı.
      expect(findSimilar(hedef, [zayif]), isEmpty);
    });

    test('sonuçlar ucuzdan pahalıya sıralanır', () {
      final hedef = p('1', Market.a101, 'Led Ampul Spot');
      final pahali = p('2', Market.sok, 'Led Ampul Spot', price: 200);
      final ucuz = p('3', Market.migros, 'Led Ampul Spot', price: 50);
      expect(findSimilar(hedef, [pahali, ucuz]).map((e) => e.id).toList(),
          ['3', '2']);
    });
  });

  group('Gerçek katalog üzerinde kalite', () {
    final file = File('assets/data/products.json');
    final all = (jsonDecode(file.readAsStringSync())['products'] as List)
        .cast<Map<String, dynamic>>()
        .map(Product.fromJson)
        .toList();

    test('katalog yüklenir', () => expect(all.length, greaterThan(1000)));

    test('hiçbir eşleşme kategori ya da market sınırını aşmaz', () {
      var kontrol = 0;
      for (final target in all.take(400)) {
        for (final s in findSimilar(target, all)) {
          expect(s.category, target.category);
          expect(s.market, isNot(target.market));
          kontrol++;
        }
      }
      expect(kontrol, greaterThan(0), reason: 'hiç eşleşme çıkmadıysa ölçüm yok');
    });

    test('eşleşme oranı makul aralıkta', () {
      final ornek = all.take(600).toList();
      final esiOlan = ornek.where((t) => findSimilar(t, all).isNotEmpty).length;
      final oran = esiOlan / ornek.length;
      stdout.writeln('  eşi olan ürün oranı: %${(oran * 100).toStringAsFixed(1)}');
      // Çok düşükse özellik işe yaramaz, çok yüksekse eşik gevşemiş demektir.
      expect(oran, greaterThan(0.02));
      expect(oran, lessThan(0.60));
    });
  });
}
