import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../../models/product.dart';

/// Ürün görseli — platforma göre ayrışır.
///
/// `cached_network_image` disk önbelleği için `sqflite` kullanıyor; web'de bu
/// desteklenmediği için istek hiç çıkmıyor ve alan boş kalıyor. Web'de düz
/// `Image.network`, mobilde önbellekli sürüm kullanılır.
///
/// Bu ayrım tek yerde durmalı: bir kez kartta çözülmüş, sonra detay sayfasında
/// `CachedNetworkImage` doğrudan kullanılınca aynı hata geri gelmişti. Ortak
/// widget olduğu sürece tekrarlanamaz.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.product,
    this.fit = BoxFit.cover,
    this.iconSize = 36,
    this.background,
  });

  final Product product;
  final BoxFit fit;
  final double iconSize;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url = product.imageUrl;
    final fallback = Center(
      child: Icon(product.category.icon,
          size: iconSize, color: theme.colorScheme.outlineVariant),
    );

    return ColoredBox(
      color: background ?? theme.colorScheme.surfaceContainerHighest,
      child: url == null
          ? fallback
          : kIsWeb
              ? Image.network(
                  url,
                  fit: fit,
                  errorBuilder: (a, b, c) => fallback,
                  loadingBuilder: (a, child, progress) =>
                      progress == null ? child : const _Spinner(),
                )
              : CachedNetworkImage(
                  imageUrl: url,
                  fit: fit,
                  fadeInDuration: const Duration(milliseconds: 150),
                  placeholder: (a, b) => const _Spinner(),
                  errorWidget: (a, b, c) => fallback,
                ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
}
