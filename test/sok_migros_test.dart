import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../tools/scrape/migros.dart';
import '../tools/scrape/normalize.dart';
import '../tools/scrape/sok.dart';

void main() {
  group('Migros', () {
    // Gerçek yanıttan kısaltılmış örnek.
    final body = jsonEncode({
      'successful': true,
      'data': {
        'searchInfo': {
          'pageCount': 88,
          'storeProductInfos': [
            {
              'id': 20000035459956,
              'sku': '35459956',
              'name': "Cle Up Kulak Çubuğu 200'lü",
              'brand': {'name': 'Cle Up'},
              'category': {'name': 'Kulak Çubuğu'},
              'images': [
                {
                  'urls': {
                    'PRODUCT_LIST': 'https://img/a-105x105.jpg',
                    'PRODUCT_DETAIL': 'https://img/a.jpg',
                  }
                }
              ],
              'prettyName': 'cle-up-kulak-cubugu-p-21d1374',
              'regularPrice': 3995,
              'shownPrice': 3095,
              'discountRate': 23,
            },
            {
              'id': 2,
              'sku': '2',
              'name': 'İndirimsiz Ürün',
              'regularPrice': 5000,
              'shownPrice': 5000,
            },
          ],
        }
      }
    });

    final items = parseScreen(body, 'teknoloji');

    test('iki ürün ayrıştırılır', () => expect(items.length, 2));

    test('fiyatlar kuruştan liraya çevrilir', () {
      // Regresyon: API kuruş döndürüyor; 3995 → 39,95 ₺.
      expect(items[0]['price'], 30.95);
      expect(items[0]['oldPrice'], 39.95);
    });

    test('indirim yoksa oldPrice yazılmaz', () {
      expect(items[1]['price'], 50.0);
      expect(items[1].containsKey('oldPrice'), isFalse);
    });

    test('marka, görsel ve kaynak bağlantısı taşınır', () {
      expect(items[0]['brand'], 'Cle Up');
      expect(items[0]['imageUrl'], 'https://img/a.jpg');
      expect(items[0]['sourceUrl'], contains('migros.com.tr/'));
    });

    test('yaprak kategori sınıflandırmayı sürükler', () {
      // "Kulak Çubuğu" → kişisel bakım; sayfanın "teknoloji" fallback'i değil.
      expect(items[0]['category'], 'kisisel_bakim');
    });

    test('hiçbir ipucu yoksa sayfa kategorisine düşer', () {
      expect(items[1]['category'], 'teknoloji');
    });
  });

  group('ŞOK RSC payload', () {
    // Next.js, payload'ı kaçışlı JS string'leri hâlinde gömüyor.
    final inner = jsonEncode({
      'id': '10511.1.1.13412',
      'hotProductId': null,
      'sku': {
        'id': '867144.1',
        'breadCrumbs': [
          {'label': 'Market'},
          {'label': 'Oyuncak'},
        ],
      },
      'product': {
        'id': '867144',
        'name': 'Ahşap Puzzle {özel} Seri',
        'prettyName': 'ahsap-puzzle-p-1',
        'images': [
          {'host': 'https://images.ceptesok.com', 'path': 'a/b.png'}
        ],
      },
      'prices': {
        'discounted': {'value': 899, 'text': '899,00'},
        'original': {'value': 1299, 'text': '1.299,00'},
      },
    });
    final html = '<script>self.__next_f.push([1,${jsonEncode('$inner"totalPages":3')}])</script>';

    test('kaçışlı payload çözülür', () {
      expect(unescapePayload(html), contains('"hotProductId"'));
    });

    test('totalPages okunur', () {
      expect(parseTotalPages(unescapePayload(html)), 3);
    });

    final items = parseProducts(unescapePayload(html), 'ev_yasam');

    test('ürün ayrıştırılır', () => expect(items.length, 1));

    test('ürün adındaki süslü parantez ayrıştırmayı bozmaz', () {
      // Regresyon: parantez eşleme string içini saymamalı.
      expect(items[0]['name'], 'Ahşap Puzzle {özel} Seri');
    });

    test('indirimli ve liste fiyatı ayrı tutulur', () {
      expect(items[0]['price'], 899.0);
      expect(items[0]['oldPrice'], 1299.0);
    });

    test('görsel host + path birleştirilir', () {
      expect(items[0]['imageUrl'], 'https://images.ceptesok.com/a/b.png');
    });

    test('breadCrumbs yaprağı kategoriyi belirler', () {
      expect(items[0]['category'], 'bebek_cocuk');
    });
  });

  group('resolveCategory önceliği', () {
    test('yaprak kategori ürün adını yener', () {
      expect(resolveCategory('Kulak Çubuğu', 'Bisiklet', 'gida'),
          'kisisel_bakim');
    });

    test('yaprak eşleşmezse ürün adına bakılır', () {
      expect(resolveCategory('Zzz Qqq', 'Robot Süpürge', 'gida'), 'teknoloji');
    });

    test('ikisi de eşleşmezse fallback döner', () {
      expect(resolveCategory('Zzz', 'Qqq Xyz', 'ev_yasam'), 'ev_yasam');
    });
  });
}
