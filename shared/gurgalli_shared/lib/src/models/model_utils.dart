import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore returns whole numbers as `int`, so every numeric read goes
/// through here rather than an `as double` cast.
double toDouble(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : fallback;

double? toDoubleOrNull(Object? value) => value is num ? value.toDouble() : null;

int toInt(Object? value, [int fallback = 0]) =>
    value is num ? value.toInt() : fallback;

int? toIntOrNull(Object? value) => value is num ? value.toInt() : null;

DateTime? toDateTime(Object? value) =>
    value is Timestamp ? value.toDate() : null;

Timestamp? toTimestamp(DateTime? value) =>
    value == null ? null : Timestamp.fromDate(value);

List<String> toStringList(Object? value) =>
    value is List ? value.whereType<String>().toList() : const [];

/// Converts a nested Firestore/callable map, which arrives as
/// `Map<Object?, Object?>` on some platforms, into a typed map.
Map<String, dynamic> toStringMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

T enumByName<T extends Enum>(List<T> values, Object? name, T fallback) =>
    enumByNameOrNull(values, name) ?? fallback;

T? enumByNameOrNull<T extends Enum>(List<T> values, Object? name) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}
