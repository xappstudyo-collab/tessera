import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'data/product_repository.dart';
import 'ui/home_page.dart';

void main() {
  runApp(const IndirimliUrunlerApp());
}

class IndirimliUrunlerApp extends StatelessWidget {
  const IndirimliUrunlerApp({super.key});

  /// CI'nın yayınladığı katalog adresi.
  /// Repo GitHub'a bağlandıktan sonra burayı doldur:
  ///   `https://cdn.jsdelivr.net/gh/xappstudyo-collab/tessera@main/data/products.json`
  /// `null` kaldığı sürece uygulama gömülü veriyle çalışır.
  static const String? catalogUrl = null;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'İndirimli Ürünler',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: HomePage(
        repository: ProductRepository(remoteUrl: catalogUrl),
      ),
    );
  }
}
