import 'package:material_ui/material_ui.dart';

/// Takip edilen market zincirleri.
enum Market {
  bim('bim', 'BİM', Color(0xFFE2001A)),
  a101('a101', 'A101', Color(0xFF004B9B)),
  sok('sok', 'ŞOK', Color(0xFFF6A800)),
  migros('migros', 'Migros', Color(0xFFF37021)),
  carrefoursa('carrefoursa', 'CarrefourSA', Color(0xFF0066B3));

  const Market(this.id, this.label, this.color);

  final String id;
  final String label;
  final Color color;

  static Market fromId(String id) => Market.values.firstWhere(
        (m) => m.id == id,
        orElse: () => Market.bim,
      );
}
