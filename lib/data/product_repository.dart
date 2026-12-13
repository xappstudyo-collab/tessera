import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../models/product.dart';

/// Katalog verisi kaynağı.
///
/// Mimari kararı: uygulama marketleri KENDİ ÇEKMEZ. CI'da (GitHub Actions)
/// üretilen tek bir statik JSON'u CDN'den okur.
///   • Market HTML'i değişince scraper düzeltilir, uygulama güncellenmez.
///   • A101/CarrefourSA Cloudflare arkasında; telefondan geçilemez.
///   • Binlerce cihazın market sitelerini dövmesi engellenir.
/// Sunucu yok, maliyet yok — ama kırılgan istemci scraping'i de yok.
class ProductRepository {
  ProductRepository({this.remoteUrl, http.Client? client})
      : _client = client ?? http.Client();

  /// CI çıktısının yayınlandığı adres. `null` ise yalnızca gömülü veri kullanılır.
  /// Örn: `https://cdn.jsdelivr.net/gh/xappstudyo-collab/tessera@main/data/products.json`
  final String? remoteUrl;
  final http.Client _client;

  static const _assetPath = 'assets/data/products.json';

  CatalogSnapshot? _cache;

  Future<CatalogSnapshot> load({bool forceRefresh = false}) async {
    if (_cache != null && !forceRefresh) return _cache!;

    final url = remoteUrl;
    if (url != null) {
      try {
        final res = await _client
            .get(_resolve(url, forceRefresh: forceRefresh))
            .timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          final snap = _parse(utf8.decode(res.bodyBytes), fromCache: false);
          _cache = snap;
          return snap;
        }
        debugPrint('Uzak katalog HTTP ${res.statusCode}, gömülü veriye dönülüyor');
      } catch (e) {
        debugPrint('Uzak katalog alınamadı ($e), gömülü veriye dönülüyor');
      }
    }

    final raw = await rootBundle.loadString(_assetPath);
    final snap = _parse(raw, fromCache: true);
    _cache = snap;
    return snap;
  }

  /// Web'de adrese bir sürüm parametresi ekler; mobilde adresi olduğu gibi verir.
  ///
  /// Neden gerekli: CDN yanıtı `max-age=604800` ile geliyor, yani TARAYICI
  /// dosyayı yedi gün saklıyor. Katalog altı saatte bir yenilendiği için web
  /// sürümü aksi hâlde günlerce eski veri gösterirdi. CDN kenarındaki on iki
  /// saatlik önbelleği ise iş akışı her yayından sonra temizliyor; burada
  /// çözülen yalnızca tarayıcı tarafı.
  ///
  /// Neden yalnızca web: Dart'ın `HttpClient`'ı yanıt önbelleklemiyor, o başlık
  /// mobilde zaten işlemiyor. Parametreyi orada da eklemek sadece adresi
  /// kirletirdi.
  ///
  /// Damga otuz dakikalık kovalara yuvarlanıyor. Her istekte değişseydi tarayıcı
  /// 846 KB'ı her açılışta yeniden indirirdi; altı saatte bir güncellenen bir
  /// katalog için yarım saatlik gecikme fazlasıyla yeterli. Kullanıcı elle
  /// yenilediğinde (`forceRefresh`) kova atlanıp o anın damgası kullanılıyor.
  Uri _resolve(String url, {required bool forceRefresh}) {
    final uri = Uri.parse(url);
    if (!kIsWeb) return uri;

    final ms = DateTime.now().millisecondsSinceEpoch;
    final stamp = forceRefresh ? ms : ms ~/ _cacheBucket.inMilliseconds;
    return uri.replace(
      queryParameters: {...uri.queryParameters, 'v': '$stamp'},
    );
  }

  static const _cacheBucket = Duration(minutes: 30);

  CatalogSnapshot _parse(String raw, {required bool fromCache}) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final items = (json['products'] as List)
        .cast<Map<String, dynamic>>()
        .map(Product.fromJson)
        .toList();
    return CatalogSnapshot(
      products: items,
      generatedAt: DateTime.tryParse(json['generatedAt'] as String? ?? ''),
      sources: (json['sources'] as Map?)?.cast<String, dynamic>().map(
                (k, v) => MapEntry(k, v.toString()),
              ) ??
          const {},
      isOffline: fromCache,
    );
  }
}

class CatalogSnapshot {
  const CatalogSnapshot({
    required this.products,
    required this.generatedAt,
    required this.sources,
    required this.isOffline,
  });

  final List<Product> products;
  final DateTime? generatedAt;
  final Map<String, String> sources;

  /// Gömülü (uygulamayla gelen) veri mi kullanıldı?
  final bool isOffline;
}
