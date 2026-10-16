import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

/// Everything that differs between the Customer App and the Wholesaler App.
///
/// The two are separate, independently installed apps built from this one
/// package. Each passes its own config at start-up; nothing in the running
/// app can switch between them.
class BuyerAppConfig {
  const BuyerAppConfig({
    required this.accountType,
    required this.appTitle,
    required this.brandColor,
    required this.tagline,
    required this.otherAppHint,
    required this.wrongAccountTitle,
    required this.wrongAccountMessage,
  });

  /// The retail Customer App.
  static const customer = BuyerAppConfig(
    accountType: AccountType.customer,
    appTitle: 'Gurgalli Mart',
    brandColor: AppColors.customerBlue,
    tagline: 'Groceries & daily essentials, delivered fast',
    otherAppHint: 'Buying in bulk? Get “Gurgalli Wholesale” app.',
    wrongAccountTitle: 'This number is a wholesale account',
    wrongAccountMessage:
        'Please use “Gurgalli Wholesale” app to shop with this number, or '
        'sign in here with a different number.',
  );

  /// The separate Wholesaler App, for shop owners and other bulk buyers.
  static const wholesaler = BuyerAppConfig(
    accountType: AccountType.wholesaler,
    appTitle: 'Gurgalli Wholesale',
    brandColor: AppColors.wholesalePurple,
    tagline: 'Wholesale prices for your business',
    otherAppHint: 'Shopping for your home? Get “Gurgalli Mart” app.',
    wrongAccountTitle: 'This number is a retail customer account',
    wrongAccountMessage:
        'Please use “Gurgalli Mart” app to shop with this number, or sign in '
        'here with a different number.',
  );

  /// The only kind of account this app serves. A new sign-in is created as
  /// this type, and an existing account of the other type is turned away,
  /// because the server prices by account type.
  final AccountType accountType;

  bool get isWholesale => accountType == AccountType.wholesaler;

  /// The app's name in the task switcher.
  final String appTitle;

  /// The app's own colour: its icon's, and the splash screen's background.
  /// Keep it the same as `flutter_native_splash` in the app's pubspec.yaml.
  final Color brandColor;

  /// The line under the logo on the splash screen.
  final String tagline;

  /// Points a shopper who wants the other app to it, on the login screen.
  final String otherAppHint;

  /// Shown when the number that signed in belongs to the other app.
  final String wrongAccountTitle;
  final String wrongAccountMessage;
}

/// The running app's config. Each app's `main` must override this.
final buyerConfigProvider = Provider<BuyerAppConfig>(
  (ref) => throw UnimplementedError(
    'Override buyerConfigProvider with the app\'s BuyerAppConfig in main().',
  ),
);
