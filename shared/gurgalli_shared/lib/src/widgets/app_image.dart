import 'package:flutter/material.dart';

import '../theme/brand_colors.dart';

/// A network image that falls back to a neutral placeholder when there is
/// no URL or the image fails to load.
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.placeholderIcon = Icons.image_outlined,
  });

  final String? url;
  final BoxFit fit;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: context.brand.light,
      child: Center(
        child: Icon(
          placeholderIcon,
          color: context.brand.primary.withValues(alpha: 0.5),
        ),
      ),
    );
    final url = this.url;
    if (url == null || url.isEmpty) return placeholder;
    return Image.network(url, fit: fit, errorBuilder: (_, _, _) => placeholder);
  }
}
