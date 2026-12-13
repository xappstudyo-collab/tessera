import 'package:material_ui/material_ui.dart';

/// Gıda dışı odaklı kategori taksonomisi.
/// Marketlerin kendi taksonomileri uyuşmadığı için tek çatı burada kuruluyor.
enum ProductCategory {
  teknoloji('teknoloji', 'Teknoloji', Icons.devices_other, false),
  mutfak('mutfak', 'Mutfak', Icons.kitchen, false),
  evYasam('ev_yasam', 'Ev & Yaşam', Icons.chair, false),
  giyim('giyim', 'Giyim', Icons.checkroom, false),
  kisiselBakim('kisisel_bakim', 'Kişisel Bakım', Icons.spa, false),
  temizlik('temizlik', 'Temizlik', Icons.cleaning_services, false),
  bebekCocuk('bebek_cocuk', 'Bebek & Çocuk', Icons.child_care, false),
  kirtasiyeOfis('kirtasiye_ofis', 'Kırtasiye & Ofis', Icons.edit_note, false),
  bahceHobi('bahce_hobi', 'Bahçe & Hobi', Icons.park, false),
  petshop('petshop', 'Pet Shop', Icons.pets, false),
  gida('gida', 'Gıda', Icons.restaurant, true),
  diger('diger', 'Diğer', Icons.category, false);

  const ProductCategory(this.id, this.label, this.icon, this.isFood);

  final String id;
  final String label;
  final IconData icon;
  final bool isFood;

  /// Uygulamanın ana vitrinini oluşturan gıda dışı kategoriler.
  static List<ProductCategory> get nonFood =>
      ProductCategory.values.where((c) => !c.isFood && c != diger).toList();

  static ProductCategory fromId(String id) => ProductCategory.values.firstWhere(
        (c) => c.id == id,
        orElse: () => diger,
      );
}
