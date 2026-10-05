import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

/// Cloud Storage uploads. Takes bytes rather than a `File` so the same call
/// works on Android, iOS, and the Admin web panel.
class StorageService {
  StorageService({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  // Storage paths are defined here once so the apps and
  // `firebase/storage.rules` agree on them.

  static String productImagePath(String productId, String fileName) =>
      'products/$productId/$fileName';

  static String categoryImagePath(String categoryId, String fileName) =>
      'categories/$categoryId/$fileName';

  static String businessDocPath(String uid, String fileName) =>
      'users/$uid/business-docs/$fileName';

  static String partnerKycPath(String partnerId, String fileName) =>
      'deliveryPartners/$partnerId/kyc/$fileName';

  /// Uploads [bytes] to [path] and returns the download URL.
  Future<String> uploadBytes({
    required String path,
    required Uint8List bytes,
    String? contentType,
  }) async {
    final ref = _storage.ref(path);
    await ref.putData(bytes, SettableMetadata(contentType: contentType));
    return ref.getDownloadURL();
  }

  Future<void> delete(String path) => _storage.ref(path).delete();
}
