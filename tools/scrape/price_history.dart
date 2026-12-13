import 'dart:convert';
import 'dart:io';

/// Fiyat geçmişi — "fiyat düştü" diyebilmek için kıyas noktası.
///
/// Katalog her tarandığında sıfırdan yazılıyor; eski fiyat hiçbir yerde
/// kalmıyordu. Kıyas noktasını kullanıcının cihazında tutmak da olmaz:
/// ürünü favoriye almadan önceki düşüşü kaçırır, uygulamayı yeni kuran
/// hiçbir şey göremez.
///
/// Bu yüzden diff CI'da alınıyor: scraper yazmadan ÖNCE bir önceki çıktıyı
/// okuyup fiyatı değişen ürünlere `previousPrice` ekliyor. Böylece düşüş
/// bilgisi katalogla birlikte CDN'den herkese gidiyor.

/// [outPath]'teki önceki katalogdan ürün kimliği → fiyat eşlemesi.
/// Dosya yoksa ya da bozuksa boş döner; ilk çalıştırmada diff olmaması
/// normaldir, hata değil.
Map<String, double> readPreviousPrices(String outPath) {
  final file = File(outPath);
  if (!file.existsSync()) return const {};
  try {
    final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final products = data['products'];
    if (products is! List) return const {};
    final out = <String, double>{};
    for (final p in products) {
      if (p is! Map) continue;
      final id = p['id'];
      final price = p['price'];
      if (id is String && price is num) out[id] = price.toDouble();
    }
    return out;
  } catch (_) {
    // Bozuk dosya yüzünden tarama durmamalı.
    return const {};
  }
}

/// Fiyatı değişen ürünlere `previousPrice` ekler, değişen sayısını döner.
///
/// `oldPrice` ile karıştırılmamalı: o, marketin kendi ilan ettiği liste
/// fiyatı (aynı anda geçerli). `previousPrice` ise BİZİM bir önceki
/// taramamızdaki fiyat — zaman içindeki değişim.
PriceDiff applyPriceHistory(
  List<Map<String, dynamic>> products,
  Map<String, double> previous,
) {
  if (previous.isEmpty) return const PriceDiff(0, 0, 0);
  var dropped = 0, raised = 0;
  for (final p in products) {
    final id = p['id'];
    final price = p['price'];
    if (id is! String || price is! num) continue;
    final before = previous[id];
    if (before == null || before == price) continue;
    p['previousPrice'] = before;
    if (price < before) {
      dropped++;
    } else {
      raised++;
    }
  }
  return PriceDiff(dropped, raised, previous.length);
}

class PriceDiff {
  const PriceDiff(this.dropped, this.raised, this.comparedAgainst);

  final int dropped;
  final int raised;
  final int comparedAgainst;

  bool get isFirstRun => comparedAgainst == 0;

  @override
  String toString() => isFirstRun
      ? 'ilk çalıştırma, kıyas yok'
      : '$dropped düştü, $raised yükseldi '
          '($comparedAgainst ürünle kıyaslandı)';
}
