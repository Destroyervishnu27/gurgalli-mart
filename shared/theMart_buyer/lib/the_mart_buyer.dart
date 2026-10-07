/// The shopping app shared by The Mart's Customer and Wholesaler apps.
///
/// An app's `main` initialises Firebase and runs [BuyerApp] inside a
/// `ProviderScope` that overrides [buyerConfigProvider] with its
/// [BuyerAppConfig]. Everything else lives in this package.
library;

export 'src/app.dart';
export 'src/buyer_config.dart';
