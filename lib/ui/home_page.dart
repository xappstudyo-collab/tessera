import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../data/favorites_store.dart';
import '../data/price_alerts.dart';
import '../data/product_repository.dart';
import '../models/market.dart';
import '../models/product.dart';
import '../models/product_category.dart';
import 'product_detail_page.dart';
import 'widgets/product_card.dart';

/// Kategori filtresi için "Tümü" ve "Gıda dışı" sanal seçenekleri.
enum _CatFilter { nonFood, all }

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.repository});

  final ProductRepository repository;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<CatalogSnapshot> _future;

  final _searchCtrl = TextEditingController();
  final Set<Market> _markets = {};

  /// Katalogda gerçekten ürünü olan marketler; filtre düğmesi yalnızca bunlara
  /// çıkar. Boş bir düğmeye basıp boş ızgara görmek kullanıcıya uygulamanın
  /// bozuk olduğunu düşündürüyor — oysa o market o taramada hiç veri vermemiş
  /// olabiliyor (A101 ve CarrefourSA, CI'nın veri merkezi IP'sinden böyle).
  ///
  /// `build` içinde bir kez doldurulur: tüm katalogu tarıyor ve `build` her
  /// tuş vuruşunda yeniden çalışıyor.
  Set<Market> _marketsInCatalog = const {};
  ProductCategory? _category;
  _CatFilter _catFilter = _CatFilter.nonFood;
  String _query = '';
  bool _showExpired = false;
  bool _onlyFavorites = false;

  /// Favoriler asenkron yükleniyor; gelene kadar kalp çizilmez.
  FavoritesStore? _favorites;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.load();
    FavoritesStore.load().then((store) {
      if (mounted) setState(() => _favorites = store);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _future = widget.repository.load(forceRefresh: true));
    await _future;
  }

  /// Katalogda en az bir ürünü olan marketler.
  ///
  /// TÜM katalogdan hesaplanır, ekrandaki filtre sonucundan değil: aksi hâlde
  /// BİM seçili iken diğer marketlerin düğmesi kaybolur ve seçim bir daha
  /// genişletilemezdi.
  Set<Market> _marketsWithProducts(List<Product> all) {
    final found = <Market>{};
    for (final p in all) {
      found.add(p.market);
      if (found.length == Market.values.length) break;
    }
    return found;
  }

  /// Seçili marketlerin katalogda karşılığı olanları.
  ///
  /// Kesişim alınıyor çünkü seçili bir market sonraki taramada katalogdan
  /// düşebilir: düğmesi gizlenir ama seçim kalır ve ızgara, kullanıcının
  /// temizlemesi mümkün olmayan bir biçimde boşalırdı.
  Set<Market> get _activeMarkets => _markets.intersection(_marketsInCatalog);

  List<Product> _filter(List<Product> all) {
    final q = _query.trim().toLowerCase();
    final markets = _activeMarkets;
    return all.where((p) {
      // Süresi geçmiş katalog ürünü vitrine çıkmaz. Scraper geçmiş
      // katalogları da topluyor (fiyat geçmişi için değerli), ama kullanıcı
      // artık alamayacağı bir fiyatı görmemeli.
      if (!_showExpired && !p.isActive) return false;
      if (_onlyFavorites && !(_favorites?.contains(p.id) ?? false)) {
        return false;
      }
      if (markets.isNotEmpty && !markets.contains(p.market)) return false;
      if (_category != null) {
        if (p.category != _category) return false;
      } else if (_catFilter == _CatFilter.nonFood && p.category.isFood) {
        return false;
      }
      if (q.isNotEmpty && !p.displayTitle.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _toggleFavorite(Product product) async {
    final store = _favorites;
    if (store == null) return;
    await store.toggle(product.id, priceNow: product.price);
    if (!mounted) return;
    setState(() {});
  }

  /// Favorilerdeki fiyat dÃ¼ÅÃ¼Åleri. Favori yoksa boÅ liste dÃ¶ner.
  List<PriceAlert> _alerts(List<Product> catalog) {
    final store = _favorites;
    if (store == null || store.count == 0) return const [];
    return findFavoriteDrops(
      catalog,
      {for (final id in store.ids) id: store.entry(id)?.priceWhenAdded},
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('İndirimli Ürünler',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          FutureBuilder<CatalogSnapshot>(
            future: _future,
            builder: (context, snap) => IconButton(
              tooltip: 'Kaynak durumu',
              icon: const Icon(Icons.info_outline),
              onPressed: snap.hasData
                  ? () => _showSources(context, snap.data!)
                  : null,
            ),
          ),
        ],
      ),
      body: FutureBuilder<CatalogSnapshot>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _ErrorView(error: snap.error!, onRetry: _refresh);
          }
          final data = snap.data!;
          _marketsInCatalog = _marketsWithProducts(data.products);
          final items = _filter(data.products);
          // Bir kez hesaplanÄ±r: tÃ¼m katalogu tarÄ±yor ve build her tuÅ
          // vuruÅunda yeniden Ã§alÄ±ÅÄ±yor.
          final alerts = _alerts(data.products);

          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _buildFilters(context, data)),
                if (alerts.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _PriceAlertBanner(
                      alerts: alerts,
                      onShowFavorites: () =>
                          setState(() => _onlyFavorites = true),
                    ),
                  ),
                if (items.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyView(),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    sliver: SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.crossAxisExtent;
                        final columns = switch (width) {
                          > 1500 => 6,
                          > 1200 => 5,
                          > 900 => 4,
                          > 600 => 3,
                          _ => 2,
                        };
                        // Metin bloğu sütun sayısıyla ölçeklenmiyor; sabit bir
                        // en-boy oranı geniş ekranda altta boşluk bırakıyor.
                        // Bu yüzden kart yüksekliği doğrudan hesaplanır.
                        const spacing = 10.0;
                        final tileWidth =
                            (width - spacing * (columns - 1)) / columns;
                        // marka + 2 satır ad + fiyat + geçerlilik + padding.
                        // Kullanıcının yazı boyutu ayarıyla ölçeklenir; kart
                        // taşmaz (görsel Expanded), bu yalnızca görsele kalan
                        // payı belirler.
                        final textScale = MediaQuery.textScalerOf(context)
                            .scale(1.0)
                            .clamp(1.0, 2.0);
                        final tileHeight = tileWidth / 1.15 + 124.0 * textScale;

                        return SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            mainAxisSpacing: spacing,
                            crossAxisSpacing: spacing,
                            mainAxisExtent: tileHeight,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, i) => ProductCard(
                              product: items[i],
                              isFavorite:
                                  _favorites?.contains(items[i].id) ?? false,
                              onToggleFavorite: _favorites == null
                                  ? null
                                  : () => _toggleFavorite(items[i]),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ProductDetailPage(
                                    product: items[i],
                                    // Benzerler TÜM katalogda aranır; ekrandaki
                                    // filtre sonucu değil, yoksa başka marketin
                                    // ürünü filtre yüzünden görünmez olur.
                                    catalog: data.products,
                                    favorites: _favorites,
                                  ),
                                ),
                              ),
                            ),
                            childCount: items.length,
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilters(BuildContext context, CatalogSnapshot data) {
    final theme = Theme.of(context);
    final counts = <ProductCategory, int>{};
    final markets = _activeMarkets;
    for (final p in data.products) {
      if (!_showExpired && !p.isActive) continue;
      if (markets.isNotEmpty && !markets.contains(p.market)) continue;
      counts.update(p.category, (v) => v + 1, ifAbsent: () => 1);
    }
    final shown = _filter(data.products).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SearchBar(
            controller: _searchCtrl,
            hintText: 'Ürün veya marka ara',
            leading: const Icon(Icons.search),
            elevation: const WidgetStatePropertyAll(0),
            backgroundColor: WidgetStatePropertyAll(
                theme.colorScheme.surfaceContainerHighest),
            trailing: [
              if (_query.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                ),
            ],
            onChanged: (v) => setState(() => _query = v),
          ),
        ),

        // --- Market filtresi ---
        _ChipRow(
          children: [
            for (final m in Market.values)
              if (_marketsInCatalog.contains(m))
                FilterChip(
                  label: Text(m.label),
                  selected: _markets.contains(m),
                  avatar: CircleAvatar(backgroundColor: m.color, radius: 6),
                  selectedColor: m.color.withValues(alpha: 0.18),
                  checkmarkColor: m.color,
                  onSelected: (sel) => setState(() {
                    sel ? _markets.add(m) : _markets.remove(m);
                  }),
                ),
          ],
        ),

        // --- Kategori filtresi ---
        _ChipRow(
          children: [
            ChoiceChip(
              label: const Text('Gıda dışı'),
              selected: _category == null && _catFilter == _CatFilter.nonFood,
              onSelected: (_) => setState(() {
                _category = null;
                _catFilter = _CatFilter.nonFood;
              }),
            ),
            ChoiceChip(
              label: const Text('Tümü'),
              selected: _category == null && _catFilter == _CatFilter.all,
              onSelected: (_) => setState(() {
                _category = null;
                _catFilter = _CatFilter.all;
              }),
            ),
            FilterChip(
              label: const Text('Geçmiş'),
              avatar: const Icon(Icons.history, size: 16),
              selected: _showExpired,
              onSelected: (sel) => setState(() => _showExpired = sel),
            ),
            const SizedBox(width: 4),
            // Favori yokken çip gösterilmez: boş bir listeye götüren düğme
            // kullanıcıya bir şey anlatmıyor.
            if ((_favorites?.count ?? 0) > 0)
              FilterChip(
                label: Text('Favoriler (${_favorites!.count})'),
                avatar: const Icon(Icons.favorite, size: 16),
                selected: _onlyFavorites,
                onSelected: (sel) => setState(() => _onlyFavorites = sel),
              ),
            if ((_favorites?.count ?? 0) > 0) const SizedBox(width: 4),
            for (final c in ProductCategory.values)
              if ((counts[c] ?? 0) > 0)
                ChoiceChip(
                  label: Text('${c.label} (${counts[c]})'),
                  avatar: Icon(c.icon, size: 16),
                  selected: _category == c,
                  onSelected: (sel) =>
                      setState(() => _category = sel ? c : null),
                ),
          ],
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
          child: Row(
            children: [
              Text('$shown ürün',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  )),
              const Spacer(),
              if (data.isOffline)
                Tooltip(
                  message: 'Uygulamayla gelen gömülü veri gösteriliyor',
                  child: Row(children: [
                    Icon(Icons.cloud_off,
                        size: 13, color: theme.colorScheme.outline),
                    const SizedBox(width: 4),
                    Text('gömülü veri',
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: theme.colorScheme.outline)),
                  ]),
                )
              else if (data.generatedAt != null)
                Text('güncelleme: ${formatShortDate(data.generatedAt!.toLocal())}',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: theme.colorScheme.outline)),
            ],
          ),
        ),
      ],
    );
  }

  void _showSources(BuildContext context, CatalogSnapshot data) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kaynak durumu',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('Veri CI üzerinde toplanır, uygulama yalnızca okur.',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 14),
              for (final e in data.sources.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Icon(
                        e.value.contains('ürün')
                            ? Icons.check_circle
                            : Icons.pending_outlined,
                        size: 17,
                        color: e.value.contains('ürün')
                            ? Colors.green
                            : Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                          width: 104,
                          child: Text(e.key,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700))),
                      Expanded(
                          child: Text(e.value,
                              style:
                                  Theme.of(context).textTheme.bodySmall)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            for (final c in children) ...[c, const SizedBox(width: 7)],
          ],
        ),
      );
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off,
                  size: 48, color: Theme.of(context).colorScheme.outlineVariant),
              const SizedBox(height: 12),
              const Text('Bu filtrelerle ürün yok',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('Filtreleri gevşetmeyi dene',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      );
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 46),
              const SizedBox(height: 12),
              const Text('Katalog yüklenemedi',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text('$error',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            ],
          ),
        ),
      );
}

/// Favorilerde fiyat düşüşü varsa gridin üstünde çıkan şerit.
///
/// Uygulama açıldığında görünür. Arka planda bildirim YOK: onun için
/// WorkManager/BGTaskScheduler gerekir ve iOS'ta ne zaman çalışacağına
/// sistem karar verir, MIUI gibi Android sürümleri de arka plan işini
/// agresifçe öldürür. Söz verilen bir bildirimin gelmemesi, hiç
/// vaat etmemekten kötü.
class _PriceAlertBanner extends StatelessWidget {
  const _PriceAlertBanner({required this.alerts, required this.onShowFavorites});

  final List<PriceAlert> alerts;
  final VoidCallback onShowFavorites;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final best = alerts.first;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Material(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onShowFavorites,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(Icons.trending_down,
                    color: theme.colorScheme.onTertiaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alerts.length == 1
                            ? 'Bir favorinin fiyatı düştü'
                            : '${alerts.length} favorinin fiyatı düştü',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onTertiaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${best.product.name} — ${formatTl(best.drop)} ucuzladı',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right,
                    color: theme.colorScheme.onTertiaryContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
