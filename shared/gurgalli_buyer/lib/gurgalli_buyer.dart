/// The shopping app shared by Gurgalli Mart's Customer and Wholesaler apps.
///
/// An app's `main` initialises Firebase and runs [BuyerApp] inside a
/// `ProviderScope` that overrides [buyerConfigProvider] with its
/// [BuyerAppConfig]. Everything else lives in this package.
library;

export 'src/app.dart';
export 'src/buyer_config.dart';

// Called by each app's `main`, straight after Firebase starts.
export 'package:gurgalli_shared/gurgalli_shared.dart' show startMonitoring;
