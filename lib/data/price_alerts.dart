import '../models/product.dart';

/// Favorilerde fiyat düşüşü tespiti.
///
/// İki ayrı kıyas var ve ikisi farklı soruya cevap veriyor:
///
///   • `previousPrice` — son taramaya göre (katalogdan, ~6 saat).
///     "Bugün ne değişti?"
///   • `priceWhenAdded` — favoriye alındığı ana göre (cihazdan).
///     "Beğendiğimden beri ne oldu?"
///
/// Uyarı için ikisinden HERHANGİ biri düşüş gösteriyorsa yeter, ama hangisine
/// göre düştüğü kullanıcıya ayrı ayrı söylenir — yoksa aynı düşüş iki kez
/// bildirilmiş gibi görünür.
class PriceAlert {
  const PriceAlert({
    required this.product,
    required this.referencePrice,
    required this.source,
  });

  final Product product;

  /// Kıyas noktası: düşüşten önceki fiyat.
  final double referencePrice;
  final AlertSource source;

  double get currentPrice => product.price ?? referencePrice;
  double get drop => referencePrice - currentPrice;

  int get dropPercent =>
      referencePrice <= 0 ? 0 : ((drop / referencePrice) * 100).round();
}

enum AlertSource {
  /// Son taramaya göre düştü.
  lastScrape,

  /// Favoriye alındığından beri düştü.
  sinceFavorited,
}

/// [favoritePrices]: ürün kimliği → favoriye alındığındaki fiyat (bilinmiyorsa
/// null). Yalnızca bu haritadaki ürünler değerlendirilir.
List<PriceAlert> findFavoriteDrops(
  Iterable<Product> catalog,
  Map<String, double?> favoritePrices,
) {
  final alerts = <PriceAlert>[];
  for (final product in catalog) {
    if (!favoritePrices.containsKey(product.id)) continue;
    final now = product.price;
    if (now == null) continue;

    // Favoriye alındığındaki fiyat daha uzun bir pencereyi kapsadığı için
    // önce o denenir; düşüş yoksa son taramaya bakılır.
    final whenAdded = favoritePrices[product.id];
    if (whenAdded != null && now < whenAdded) {
      alerts.add(PriceAlert(
        product: product,
        referencePrice: whenAdded,
        source: AlertSource.sinceFavorited,
      ));
      continue;
    }

    final previous = product.previousPrice;
    if (previous != null && now < previous) {
      alerts.add(PriceAlert(
        product: product,
        referencePrice: previous,
        source: AlertSource.lastScrape,
      ));
    }
  }

  // En büyük düşüş önce: kullanıcı önce kazancı büyük olanı görsün.
  alerts.sort((a, b) => b.drop.compareTo(a.drop));
  return alerts;
}
