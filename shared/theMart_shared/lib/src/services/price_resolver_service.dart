import 'package:cloud_functions/cloud_functions.dart';

import '../models/model_utils.dart';
import '../models/resolved_price.dart';
import 'firebase_config.dart';

/// The only way a buyer app obtains a price.
///
/// Calls the `resolveProductPrice` Cloud Function, which picks the retail or
/// wholesale price block from the signed-in user's account type on the
/// server. The app sends only the product id, so it cannot ask for the other
/// buyer type's price.
class PriceResolverService {
  PriceResolverService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: functionsRegion);

  final FirebaseFunctions _functions;

  Future<ResolvedPrice> resolve(String productId) async {
    final result = await _functions
        .httpsCallable('resolveProductPrice')
        .call<Object?>({'productId': productId});
    return ResolvedPrice.fromMap(toStringMap(result.data));
  }

  /// Resolves up to 50 products in one call, for listing screens. Products
  /// the server does not know are left out of the result.
  Future<Map<String, ResolvedPrice>> resolveMany(
    List<String> productIds,
  ) async {
    if (productIds.isEmpty) return const {};
    final result = await _functions
        .httpsCallable('resolveProductPrice')
        .call<Object?>({'productIds': productIds});
    final prices = toStringMap(toStringMap(result.data)['prices']);
    return {
      for (final entry in prices.entries)
        entry.key: ResolvedPrice.fromMap(toStringMap(entry.value)),
    };
  }
}
