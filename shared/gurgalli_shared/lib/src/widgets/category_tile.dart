import 'package:flutter/material.dart';

import '../models/category_model.dart';
import '../theme/brand_colors.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_image.dart';

/// A category image with its name underneath. Used for the Home screen's
/// category tiles and, with [selected], for the left-hand category rail on
/// the category listing screen.
class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.category,
    this.selected = false,
    this.onTap,
  });

  final CategoryModel category;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: selected ? context.brand.primary : AppColors.textPrimary,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: selected ? context.brand.light : null,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              child: SizedBox.square(
                dimension: 56,
                child: AppImage(
                  url: category.bannerImage,
                  placeholderIcon: Icons.category_outlined,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              category.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: labelStyle,
            ),
          ],
        ),
      ),
    );
  }
}
