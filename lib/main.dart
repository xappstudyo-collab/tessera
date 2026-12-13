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
  ///
  /// Buraya erişilemezse uygulama sessizce gömülü veriye düşer: ilk açılış ve
  /// internetsiz kullanım bu sayede çalışıyor. Ağa hiç çıkmaması istenirse
  /// aşağıdaki `remoteUrl` parametresine `null` geçmek yeterli.
  static const String catalogUrl =
      'https://cdn.jsdelivr.net/gh/xappstudyo-collab/tessera@main/data/products.json';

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
