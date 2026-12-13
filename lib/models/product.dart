import 'market.dart';
import 'product_category.dart';

/// Tek bir market ürünü. Tüm marketler bu tek şemaya normalize edilir.
class Product {
  const Product({
    required this.id,
    required this.market,
    required this.category,
    required this.name,
    this.brand,
    this.price,
    this.oldPrice,
    this.previousPrice,
    this.imageUrl,
    this.sourceUrl,
    this.validFrom,
    this.validUntil,
  });

  final String id;
  final Market market;
  final ProductCategory category;
  final String name;
  final String? brand;
  final double? price;
  /// Marketin aynı anda ilan ettiği liste fiyatı (üstü çizili gösterilen).
  final double? oldPrice;

  /// BİZİM bir önceki taramamızdaki fiyat.  ile karıştırılmamalı:
  /// o anlık bir indirimi, bu zaman içindeki değişimi anlatır.
  final double? previousPrice;
  final String? imageUrl;
  final String? sourceUrl;
  final DateTime? validFrom;
  final DateTime? validUntil;

  /// Varsa indirim yüzdesi (0-100).
  int? get discountPercent {
    final p = price, o = oldPrice;
    if (p == null || o == null || o <= 0 || p >= o) return null;
    return (((o - p) / o) * 100).round();
  }

  /// Son taramaya göre fiyat farkı; düşüşte negatif.
  double? get priceChange {
    final p = price, before = previousPrice;
    if (p == null || before == null) return null;
    return p - before;
  }

  bool get priceDropped => (priceChange ?? 0) < 0;

  /// Düşüş yüzdesi (pozitif tam sayı), düşüş yoksa null.
  int? get priceDropPercent {
    final change = priceChange, before = previousPrice;
    if (change == null || before == null || before <= 0 || change >= 0) {
      return null;
    }
    return ((-change / before) * 100).round();
  }

  String get displayTitle =>
      (brand == null || brand!.isEmpty) ? name : '$brand $name';

  bool get isActive {
    final until = validUntil;
    if (until == null) return true;
    final now = DateTime.now();
    return !until.isBefore(DateTime(now.year, now.month, now.day));
  }

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        id: json['id'] as String,
        market: Market.fromId(json['market'] as String),
        category: ProductCategory.fromId(json['category'] as String? ?? 'diger'),
        name: json['name'] as String,
        brand: json['brand'] as String?,
        price: (json['price'] as num?)?.toDouble(),
        oldPrice: (json['oldPrice'] as num?)?.toDouble(),
        previousPrice: (json['previousPrice'] as num?)?.toDouble(),
        imageUrl: json['imageUrl'] as String?,
        sourceUrl: json['sourceUrl'] as String?,
        validFrom: _date(json['validFrom']),
        validUntil: _date(json['validUntil']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'market': market.id,
        'category': category.id,
        'name': name,
        if (brand != null) 'brand': brand,
        if (price != null) 'price': price,
        if (oldPrice != null) 'oldPrice': oldPrice,
        if (previousPrice != null) 'previousPrice': previousPrice,
        if (imageUrl != null) 'imageUrl': imageUrl,
        if (sourceUrl != null) 'sourceUrl': sourceUrl,
        if (validFrom != null) 'validFrom': validFrom!.toIso8601String(),
        if (validUntil != null) 'validUntil': validUntil!.toIso8601String(),
      };

  static DateTime? _date(Object? v) =>
      v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
}
