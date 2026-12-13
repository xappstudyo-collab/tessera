import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../data/favorites_store.dart';
import '../data/similar_products.dart';
import '../models/product.dart';
import 'widgets/product_image.dart';

/// Tek ürünün detayı.
///
/// Asıl değeri "diğer marketlerde" bölümü: beş zincirin katalogları tek yerde
/// olduğu için aynı tür ürünün başka markette kaça satıldığı görülebiliyor.
/// İddia ölçülü tutuluyor — "aynı ürün" değil "benzer ürün" deniyor, çünkü
/// eşleştirme ada dayanıyor, barkoda değil.
class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({
    super.key,
    required this.product,
    required this.catalog,
    this.favorites,
  });

  final Product product;

  /// Benzerlerini aramak icin tum katalog.
  final List<Product> catalog;

  /// Yuklenmediyse kalp cizilmez.
  final FavoritesStore? favorites;

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final catalog = widget.catalog;
    final favorites = widget.favorites;
    final theme = Theme.of(context);
    final similar = findSimilar(product, catalog);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 320,
            pinned: true,
            actions: [
              if (favorites != null)
                IconButton(
                  tooltip: favorites.contains(product.id)
                      ? 'Favorilerden Ã§Ä±kar'
                      : 'Favorilere ekle',
                  icon: Icon(
                    favorites.contains(product.id)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: favorites.contains(product.id)
                        ? Colors.red.shade400
                        : null,
                  ),
                  onPressed: () async {
                    await favorites.toggle(product.id,
                        priceNow: product.price);
                    if (mounted) setState(() {});
                  },
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Hero(
                tag: 'urun_${product.id}',
                child: ProductImage(
                  product: product,
                  fit: BoxFit.contain,
                  iconSize: 96,
                  background: Colors.white,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            sliver: SliverList.list(
              children: [
                _MarketRow(product: product),
                const SizedBox(height: 14),
                if (product.brand != null && product.brand!.isNotEmpty) ...[
                  Text(
                    product.brand!.toUpperCase(),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(product.name, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 18),
                _PriceBlock(product: product),
                if (product.priceDropPercent != null) ...[
                  const SizedBox(height: 10),
                  _PriceDropLine(product: product),
                ],
                if (product.sourceUrl != null) ...[
                  const SizedBox(height: 20),
                  _OpenAtMarketButton(product: product),
                ],
                if (similar.isNotEmpty) ...[
                  const SizedBox(height: 32),
                  _SimilarSection(
                    product: product,
                    similar: similar,
                    catalog: catalog,
                    favorites: favorites,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MarketRow extends StatelessWidget {
  const _MarketRow({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final validity = formatValidity(product.validUntil);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: product.market.color,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            product.market.label,
            style: theme.textTheme.labelLarge
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
          ),
        ),
        Chip(
          avatar: Icon(product.category.icon, size: 16),
          label: Text(product.category.label),
          visualDensity: VisualDensity.compact,
        ),
        if (validity != null)
          Chip(
            avatar: const Icon(Icons.schedule, size: 16),
            label: Text(validity),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

class _PriceBlock extends StatelessWidget {
  const _PriceBlock({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final price = product.price;
    if (price == null) {
      return Text('Fiyat bilgisi yok',
          style: theme.textTheme.titleMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant));
    }
    final discount = product.discountPercent;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          formatTl(price),
          style: theme.textTheme.displaySmall?.copyWith(
            color: product.market.color,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 12),
        if (product.oldPrice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              formatTl(product.oldPrice!),
              style: theme.textTheme.titleMedium?.copyWith(
                decoration: TextDecoration.lineThrough,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const Spacer(),
        if (discount != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '%$discount indirim',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}

class _OpenAtMarketButton extends StatelessWidget {
  const _OpenAtMarketButton({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: () async {
        final uri = Uri.tryParse(product.sourceUrl!);
        if (uri == null) return;
        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Bağlantı açılamadı')),
          );
        }
      },
      icon: const Icon(Icons.open_in_new),
      label: Text('${product.market.label} sitesinde aç'),
    );
  }
}

class _SimilarSection extends StatelessWidget {
  const _SimilarSection({
    required this.product,
    required this.similar,
    required this.catalog,
    required this.favorites,
  });

  final Product product;
  final List<Product> similar;
  final List<Product> catalog;
  final FavoritesStore? favorites;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Diğer marketlerde benzer',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        // Eşleştirme ürün adına dayanıyor, barkoda değil: aynı ürün olduğu
        // iddia edilmiyor. Kullanıcı kıyası kendi yapsın diye adlar tam yazılı.
        Text(
          'Ada göre eşleştirildi, aynı ürün olmayabilir',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        for (final other in similar)
          _SimilarTile(
              reference: product,
              other: other,
              catalog: catalog,
              favorites: favorites),
      ],
    );
  }
}

class _SimilarTile extends StatelessWidget {
  const _SimilarTile({
    required this.reference,
    required this.other,
    required this.catalog,
    required this.favorites,
  });

  final Product reference;
  final Product other;
  final List<Product> catalog;
  final FavoritesStore? favorites;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = reference.price, b = other.price;
    final diff = (a != null && b != null) ? b - a : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ProductDetailPage(
              product: other,
              catalog: catalog,
              favorites: favorites,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: ProductImage(
                    product: other,
                    fit: BoxFit.contain,
                    iconSize: 24,
                    background: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      other.market.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: other.market.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      other.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    other.price == null ? '—' : formatTl(other.price!),
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (diff != null && diff != 0)
                    Text(
                      diff < 0
                          ? '${formatTl(-diff)} ucuz'
                          : '${formatTl(diff)} pahalı',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: diff < 0 ? Colors.green.shade700 : theme.colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Son taramaya göre fiyat düştüyse gösterilen satır.
///
/// Kıyas noktası açıkça yazılıyor ("önceki tarama"), çünkü kullanıcı
/// "neye göre düştü" diye sorabilmeli; rakamın kaynağı belirsiz kalmamalı.
class _PriceDropLine extends StatelessWidget {
  const _PriceDropLine({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final before = product.previousPrice!;
    final drop = -(product.priceChange!);

    return Row(
      children: [
        Icon(Icons.trending_down, size: 18, color: Colors.green.shade700),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'Önceki taramaya göre ${formatTl(drop)} ucuzladı '
            '(${formatTl(before)})',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.green.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
