import 'package:flutter_test/flutter_test.dart';
import 'package:indirimliurunler/data/category_classifier.dart';

void main() {
  group('Türkçe normalizasyon', () {
    test('İ ve ı doğru indirgenir', () {
      expect(normalizeTr('İNDİRİMLİ ÜRÜNLER'), 'indirimli urunler');
      expect(normalizeTr('Çırpıcı ~34 cm'), 'cirpici 34 cm');
    });
  });

  group('Kategori sınıflandırma', () {
    test('ek alan kelimeler yakalanır', () {
      expect(classifyCategory('El ve Vücut Bakım Kremi'), 'kisisel_bakim');
      expect(classifyCategory('2\u2019li Ayaklı Meşrubat Bardağı'), 'mutfak');
      expect(classifyCategory('Bambu Kadın Çorabı'), 'giyim');
    });

    test('daha özgül kelime genel olanı yener', () {
      expect(classifyCategory('Şarjlı Dikey Robot Süpürge'), 'teknoloji');
      expect(classifyCategory('3\u2019lü Gravürlü Porselen Çerezlik'), 'mutfak');
      expect(classifyCategory('Kuru Kayısı Çeşitleri'), 'gida');
    });

    test('gıda dışı vitrin kategorileri ayrışır', () {
      expect(classifyCategory('100 Led Işık Zinciri'), 'ev_yasam');
      expect(classifyCategory('AHŞAP SCRABBLE 2 OYUN 1 ARADA'), 'bebek_cocuk');
      expect(classifyCategory('75 İNÇ 4K ULTRA HD GOOGLE TV'), 'teknoloji');
      expect(classifyCategory('Wc Blok'), 'temizlik');
    });

    test('eşleşme yoksa diger', () {
      expect(classifyCategory('Zzzqqq Xyz'), 'diger');
    });
  });
}
