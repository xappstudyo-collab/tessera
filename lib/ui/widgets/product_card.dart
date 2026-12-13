import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../models/product.dart';
import 'product_image.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  final Product product;
  final VoidCallback? onTap;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final validity = formatValidity(product.validUntil);
    final discount = product.discountPercent;
    final drop = product.priceDropPercent;

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Görsel kalan alanı yutar, metin ihtiyacı kadar yer alır.
            // Sabit bir en-boy oranı verilirse, uzun ürün adı veya büyük yazı
            // ölçeği kartı taşırıyor (cihazda "BOTTOM OVERFLOWED" hatası).
            // Bu kurulumda taşma yapısal olarak imkânsız.
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Detaya geçişte görsel yerinde büyüsün diye ortak etiket.
                  Hero(
                    tag: 'urun_${product.id}',
                    child: ProductImage(product: product),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: _Badge(
                      text: product.market.label,
                      background: product.market.color,
                      foreground: Colors.white,
                    ),
                  ),
                  if (discount != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _Badge(
                        text: '%$discount',
                        background: theme.colorScheme.tertiary,
                        foreground: theme.colorScheme.onTertiary,
                      ),
                    ),
                  // Fiyat düşüşü rozeti sol ALTTA: sağ üstü indirim rozeti,
                  // sağ altı kalp tutuyor. Üçü de aynı köşeye binmemeli.
                  if (drop != null)
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: _Badge(
                        text: '%$drop',
                        icon: Icons.south,
                        background: Colors.green.shade700,
                        foreground: Colors.white,
                      ),
                    ),
                  if (onToggleFavorite != null)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: _FavoriteButton(
                        isFavorite: isFavorite,
                        onPressed: onToggleFavorite!,
                        productName: product.name,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.brand != null && product.brand!.isNotEmpty)
                    Text(
                      product.brand!.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.outline,
                        letterSpacing: 0.4,
                      ),
                    ),
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600, height: 1.25),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Text(
                          product.price == null
                              ? '—'
                              : formatTl(product.price!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: product.market.color,
                          ),
                        ),
                      ),
                      if (product.oldPrice != null)
                        Text(
                          formatTl(product.oldPrice!),
                          style: theme.textTheme.labelSmall?.copyWith(
                            decoration: TextDecoration.lineThrough,
                            color: theme.colorScheme.outline,
                          ),
                        ),
                    ],
                  ),
                  if (validity != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.schedule,
                            size: 11, color: theme.colorScheme.outline),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            validity,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall
                                ?.copyWith(color: theme.colorScheme.outline),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.text,
    required this.background,
    required this.foreground,
    this.icon,
  });

  final String text;
  final Color background;
  final Color foreground;

  /// Ok gibi iÅaretler iÃ§in. DÃ¼z metinde '↓' kullanÄ±lmÄ±yor: ikon fontu
  /// tree-shake edildiÄinde web'de tofu kutusu olarak Ã§iziliyor (Ã¶lÃ§Ã¼ldÃ¼).
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 11, color: foreground),
              const SizedBox(width: 2),
            ],
            Text(
              text,
              style: TextStyle(
                color: foreground,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      );
}


/// Kalp düğmesi — kartın kendi dokunuşunu yutmaması için ayrı.
class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({
    required this.isFavorite,
    required this.onPressed,
    required this.productName,
  });

  final bool isFavorite;
  final VoidCallback onPressed;
  final String productName;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isFavorite
          ? '$productName favorilerden çıkar'
          : '$productName favorilere ekle',
      child: Material(
        color: Colors.black.withValues(alpha: 0.35),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              size: 20,
              color: isFavorite ? Colors.red.shade400 : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
