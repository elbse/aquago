import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/product.dart';

/// A product's picture in a rounded square: the owner's photo, else the
/// bundled image, else the product's icon, and turns grey when [dimmed].
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.product,
    this.size = 46,
    this.dimmed = false,
  });

  final Product product;
  final double size;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: AppColors.primaryLight,
      child: Icon(
        product.icon,
        color: dimmed ? AppColors.dotInactive : AppColors.primary,
      ),
    );
    final photo = product.photo;
    Widget image = photo != null
        ? Image.memory(
            photo,
            fit: BoxFit.cover,
            semanticLabel: product.name,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => fallback,
          )
        : product.imageAsset.isEmpty
        ? fallback
        : Image.asset(
            product.imageAsset,
            fit: BoxFit.cover,
            semanticLabel: product.name,
            errorBuilder: (_, _, _) => fallback,
          );
    if (dimmed) {
      // Greyscale for products the station is not offering.
      image = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.33, 0.33, 0.33, 0, 0, //
          0.33, 0.33, 0.33, 0, 0, //
          0.33, 0.33, 0.33, 0, 0, //
          0, 0, 0, 0.6, 0,
        ]),
        child: image,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: SizedBox(width: size, height: size, child: image),
    );
  }
}
