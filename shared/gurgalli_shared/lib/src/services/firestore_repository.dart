import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Typed access to one Firestore collection. Each collection has a small
/// subclass in `repositories.dart` that adds its own queries.
abstract class FirestoreRepository<T> {
  FirestoreRepository(
    FirebaseFirestore firestore,
    String path, {
    required T Function(String id, Map<String, dynamic> map) fromMap,
    required Map<String, dynamic> Function(T value) toMap,
  }) : collection = firestore
           .collection(path)
           .withConverter<T>(
             fromFirestore: (snapshot, _) =>
                 fromMap(snapshot.id, snapshot.data() ?? const {}),
             toFirestore: (value, _) => toMap(value),
           );

  @protected
  final CollectionReference<T> collection;

  Future<T?> get(String id) async => (await collection.doc(id).get()).data();

  Stream<T?> watch(String id) =>
      collection.doc(id).snapshots().map((snapshot) => snapshot.data());

  /// Creates or replaces the document. Whether the caller is allowed to is
  /// decided by the security rules in `firebase/firestore.rules`.
  Future<void> set(String id, T value) => collection.doc(id).set(value);

  @protected
  Stream<List<T>> watchQuery(Query<T> query) => query.snapshots().map(
    (snapshot) => [for (final doc in snapshot.docs) doc.data()],
  );
}
