import 'package:flutter/material.dart';
import 'package:theMart_shared/the_mart_shared.dart';

/// Stand-in for The Mart's logo until the real artwork exists.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: Icon(
        Icons.storefront_rounded,
        size: size * 0.56,
        color: AppColors.textOnPrimary,
      ),
    );
  }
}
