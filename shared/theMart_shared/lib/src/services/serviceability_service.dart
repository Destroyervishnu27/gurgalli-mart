import 'package:cloud_functions/cloud_functions.dart';

import '../models/model_utils.dart';
import '../models/serviceability_result.dart';
import 'firebase_config.dart';

/// Checks whether a location falls inside an active delivery zone, via the
/// `checkServiceability` Cloud Function. The radius check runs only on the
/// server.
class ServiceabilityService {
  ServiceabilityService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: functionsRegion);

  final FirebaseFunctions _functions;

  Future<ServiceabilityResult> check({
    required double lat,
    required double lng,
  }) async {
    final result = await _functions
        .httpsCallable('checkServiceability')
        .call<Object?>({'lat': lat, 'lng': lng});
    return ServiceabilityResult.fromMap(toStringMap(result.data));
  }
}
