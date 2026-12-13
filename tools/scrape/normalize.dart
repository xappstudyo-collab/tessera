/// Marketler arası ortak normalizasyon.
library;

import 'package:indirimliurunler/data/category_classifier.dart';

/// Kategori çözümü — marketin kendi taksonomisi esas alınır.
///
/// Sıra önemli:
///   1. Ürünün yaprak kategorisi ("Kulak Çubuğu") — retailer'ın kendi verisi,
///      ürün adından tahminden çok daha güvenilir.
///   2. Ürün adı — yaprak kategori yoksa ya da eşleşmediyse.
///   3. Sayfanın üst kategorisi — son çare.
///
/// BİM katalog yayınladığı için kategori vermiyor; orada yalnızca 2. adım var.
String resolveCategory(String? leafCategory, String name, String fallback) {
  if (leafCategory != null && leafCategory.isNotEmpty) {
    final byLeaf = classifyCategory(leafCategory);
    if (byLeaf != 'diger') return byLeaf;
  }
  final byName = classifyCategory(name);
  return byName != 'diger' ? byName : fallback;
}

/// HTML nitelik değerlerindeki varlık kaçışlarını çözer.
///
/// Türkçe ürün adları kesme işareti taşıyor ("Kağıt Havlu 16'lı") ve bunlar
/// kaynağa göre ham ya da `&#39;` olarak geliyor. Çözülmezse ad bozuk görünür.
String unescapeHtml(String value) {
  var out = value;
  const named = {
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&apos;': "'",
    '&nbsp;': ' ',
  };
  named.forEach((k, v) => out = out.replaceAll(k, v));
  out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
    final code = int.tryParse(m.group(1)!);
    return code == null ? m.group(0)! : String.fromCharCode(code);
  });
  out = out.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
    final code = int.tryParse(m.group(1)!, radix: 16);
    return code == null ? m.group(0)! : String.fromCharCode(code);
  });
  return out.trim();
}

/// "1.234,56" ya da "₺469,00" → 469.0
double? parseTrPrice(String? raw) {
  if (raw == null) return null;
  final m = RegExp(r'(\d{1,3}(?:\.\d{3})*|\d+),(\d{2})').firstMatch(raw);
  if (m == null) {
    final plain = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(raw);
    return plain == null ? null : double.tryParse(plain.group(1)!);
  }
  return double.tryParse('${m.group(1)!.replaceAll('.', '')}.${m.group(2)}');
}
