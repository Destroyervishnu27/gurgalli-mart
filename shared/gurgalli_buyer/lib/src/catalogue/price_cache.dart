import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../providers.dart';
import '../session/session_controller.dart';

/// Server-resolved prices by product id, for the signed-in shopper.
///
/// This is the only place the app holds prices, and everything in it came
/// from the `resolveProductPrice` Cloud Function. A product with no entry
/// yet is still loading; cards show a placeholder until it arrives.
final pricesProvider = NotifierProvider<PriceCache, Map<String, ResolvedPrice>>(
  PriceCache.new,
);

class PriceCache extends Notifier<Map<String, ResolvedPrice>> {
  /// The function accepts at most this many products per call.
  static const _batchSize = 50;

  final Set<String> _requested = {};

  @override
  Map<String, ResolvedPrice> build() {
    // Prices belong to the signed-in account, so they go when it does.
    final session = ref.watch(sessionProvider);
    void clearOnSignOut() {
      if (session.status == SessionStatus.signedOut) {
        _requested.clear();
        state = const {};
      }
    }

    session.addListener(clearOnSignOut);
    ref.onDispose(() => session.removeListener(clearOnSignOut));
    return const {};
  }

  /// Fetches the prices of any of [productIds] not already known or on
  /// their way. Safe to call from a build method: it changes nothing until
  /// the server answers.
  Future<void> ensure(Iterable<String> productIds) async {
    final missing = [
      for (final id in productIds.toSet())
        if (_requested.add(id)) id,
    ];
    for (var start = 0; start < missing.length; start += _batchSize) {
      final batch = missing.skip(start).take(_batchSize).toList();
      try {
        final prices = await ref
            .read(priceResolverServiceProvider)
            .resolveMany(batch);
        if (!ref.mounted) return;
        state = {...state, ...prices};
      } catch (error) {
        debugPrint('Price lookup failed: $error');
      } finally {
        // Anything that did not come back may be asked for again later.
        _requested.removeWhere(
          (id) => batch.contains(id) && !state.containsKey(id),
        );
      }
    }
  }
}
