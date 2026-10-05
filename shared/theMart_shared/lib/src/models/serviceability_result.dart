/// Result of the `checkServiceability` Cloud Function for one location.
class ServiceabilityResult {
  const ServiceabilityResult({
    required this.serviceable,
    this.zoneId,
    this.storeId,
  });

  factory ServiceabilityResult.fromMap(Map<String, dynamic> map) =>
      ServiceabilityResult(
        serviceable: map['serviceable'] as bool? ?? false,
        zoneId: map['zoneId'] as String?,
        storeId: map['storeId'] as String?,
      );

  final bool serviceable;

  /// The matching zone and the store that fulfils it; null when the
  /// location is outside every active zone.
  final String? zoneId;
  final String? storeId;

  Map<String, dynamic> toMap() => {
    'serviceable': serviceable,
    'zoneId': zoneId,
    'storeId': storeId,
  };
}
