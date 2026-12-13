import '../models/product.dart';
import 'category_classifier.dart';

/// Marketler arası "benzer ürün" eşleştirme.
///
/// Amaç fiyat kıyası ama iddia ölçülü: AYNI ürün olduğu söylenmiyor, benzer
/// ürün deniyor. Sebebi ölçümle bulundu — naif kelime örtüşmesi şunu üretiyor:
///
///   "Triathlon T-250 Pilates Yoga Bar MOR"  ↔  "Gliss MOR Şampuan 250 ml"
///
/// Renk ("mor") ve sayı ("250") üzerinden eşleşmiş. Böyle bir kıyası kullanıcıya
/// fiyat karşılaştırması diye göstermek, özelliğin hiç olmamasından kötü.
/// Bu yüzden eşleşme ayırt ediciliği olmayan kelimeler üzerinden kurulamaz.

/// Ayırt ediciliği olmayan kelimeler: renk, ambalaj, ölçü, dolgu.
/// Bunlar iki ürünün aynı tür olduğunu göstermez.
const _noiseWords = <String>{
  // renkler
  'beyaz', 'siyah', 'mavi', 'kirmizi', 'yesil', 'sari', 'mor', 'pembe',
  'gri', 'kahverengi', 'lacivert', 'turuncu', 'bej', 'krem', 'ekru',
  'antrasit', 'bordo', 'turkuaz', 'altin', 'gumus', 'renkli', 'desenli',
  // ölçü ve ambalaj
  'adet', 'adetli', 'paket', 'kutu', 'poset', 'sise', 'kavanoz', 'tekli',
  'ikili', 'ucl', 'set', 'takim', 'boy', 'numara', 'cift', 'rulo',
  'gr', 'gram', 'kg', 'ml', 'lt', 'litre', 'cm', 'mm', 'metre', 'cc', 'watt',
  // dolgu
  'ile', 'icin', 'yeni', 'ozel', 'super', 'mega', 'maxi', 'mini', 'plus',
  'extra', 'ekstra', 'klasik', 'orjinal', 'orijinal', 'kalite', 'urun',
};

/// Sayı ya da sayı+birim ("250", "5l", "1kg") — ayırt edici değil.
final _measurement = RegExp(r'^\d+[a-z]*$');

/// Ürün adından ayırt edici kelimeleri çıkarır.
Set<String> contentTokens(String name) {
  return normalizeTr(name)
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .split(RegExp(r'\s+'))
      .where((t) =>
          t.length >= 3 && !_noiseWords.contains(t) && !_measurement.hasMatch(t))
      .toSet();
}

/// [target] ile benzer, BAŞKA marketlerdeki ürünler.
///
/// Eşik bilerek yüksek: az ama savunulabilir sonuç, çok ama yanlış sonuçtan
/// iyidir. Kural — aynı kategori ZORUNLU, üstüne ya iki ayırt edici kelime
/// ortak olacak ya da marka aynı olup bir kelime tutacak.
List<Product> findSimilar(
  Product target,
  List<Product> all, {
  int limit = 6,
}) {
  final targetTokens = contentTokens(target.name);
  if (targetTokens.isEmpty) return const [];

  final targetBrand = target.brand == null ? null : normalizeTr(target.brand!);

  final scored = <(Product, int)>[];
  for (final other in all) {
    if (other.market == target.market) continue;
    if (other.category != target.category) continue;
    if (!other.isActive) continue;

    final shared = contentTokens(other.name).intersection(targetTokens);
    if (shared.isEmpty) continue;

    final sameBrand = targetBrand != null &&
        other.brand != null &&
        normalizeTr(other.brand!) == targetBrand;

    // Marka aynıysa tek ortak kelime yeter; değilse en az iki.
    if (shared.length < 2 && !sameBrand) continue;

    scored.add((other, shared.length * 10 + (sameBrand ? 5 : 0)));
  }

  scored.sort((a, b) {
    final byScore = b.$2.compareTo(a.$2);
    if (byScore != 0) return byScore;
    // Fiyatı olmayan ürün sona.
    final pa = a.$1.price, pb = b.$1.price;
    if (pa == null) return pb == null ? 0 : 1;
    if (pb == null) return -1;
    return pa.compareTo(pb);
  });
  return scored.take(limit).map((e) => e.$1).toList();
}
