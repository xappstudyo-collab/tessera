/// Türkçe biçimlendirme yardımcıları (ek paket bağımlılığı olmadan).
library;

/// 1234.5 → "1.234,50 ₺"
String formatTl(double value) {
  final fixed = value.toStringAsFixed(2);
  final dot = fixed.indexOf('.');
  final whole = fixed.substring(0, dot);
  final cents = fixed.substring(dot + 1);
  final sb = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) sb.write('.');
    sb.write(whole[i]);
  }
  return '$sb,$cents ₺';
}

const _monthsShort = [
  'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz',
  'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara',
];

/// DateTime → "16 Ara"
String formatShortDate(DateTime d) => '${d.day} ${_monthsShort[d.month - 1]}';

/// Kalan geçerlilik süresini insan diline çevirir.
String? formatValidity(DateTime? until) {
  if (until == null) return null;
  final now = DateTime.now();
  final days = until.difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days < 0) return 'Süresi geçti';
  if (days == 0) return 'Bugün son gün';
  if (days == 1) return 'Yarın bitiyor';
  if (days <= 7) return '$days gün kaldı';
  return '${formatShortDate(until)}\u2019a kadar';
}
