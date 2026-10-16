import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

void main() {
  test('each app\'s theme takes its own brand colour', () {
    for (final brand in [
      AppColors.customerBlue,
      AppColors.wholesalePurple,
      AppColors.partnerGreen,
      AppColors.adminNavy,
    ]) {
      final theme = AppTheme.forBrand(brand);
      expect(theme.colorScheme.primary, brand);
      expect(theme.appBarTheme.backgroundColor, brand);
      expect(theme.extension<BrandColors>()!.primary, brand);
    }
  });

  test('the accent is the orange of the logo', () {
    expect(AppColors.accent, const Color(0xFFF5A524));
    expect(AppTheme.light.colorScheme.secondary, AppColors.accent);
  });

  testWidgets('screens read the running app\'s colour from the theme', (
    tester,
  ) async {
    late BrandColors seen;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.forBrand(AppColors.partnerGreen),
        home: Builder(
          builder: (context) {
            seen = context.brand;
            return const SizedBox();
          },
        ),
      ),
    );

    expect(seen.primary, AppColors.partnerGreen);
    expect(seen.light, isNot(AppColors.partnerGreen));
  });
}
