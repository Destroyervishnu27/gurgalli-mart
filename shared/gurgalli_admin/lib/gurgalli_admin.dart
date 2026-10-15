/// Gurgalli Mart's admin panel, shared by the Admin Web and Admin Mobile apps.
///
/// An app's `main` initialises Firebase and runs [AdminApp] inside a
/// `ProviderScope`. Everything else lives in this package.
library;

export 'src/app.dart';

// Called by the Admin Mobile app's `main`, straight after Firebase starts.
// It does nothing in a browser.
export 'package:gurgalli_shared/gurgalli_shared.dart' show startMonitoring;
