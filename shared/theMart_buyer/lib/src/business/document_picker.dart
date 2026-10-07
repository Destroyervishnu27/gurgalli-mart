import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// A document the wholesaler chose to upload: a photo or a PDF.
class PickedDocument {
  const PickedDocument({
    required this.name,
    required this.bytes,
    required this.contentType,
  });

  final String name;
  final Uint8List bytes;

  /// e.g. `image/jpeg` or `application/pdf`; storage rules accept only
  /// images and PDFs.
  final String contentType;
}

/// Lets the user choose a document. Returns null if they cancel. A typedef
/// so tests can supply a document without the system file picker.
typedef DocumentPicker = Future<PickedDocument?> Function();

/// The storage rules allow documents up to this size.
const int maxDocumentBytes = 10 * 1024 * 1024;

const _contentTypes = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'heic': 'image/heic',
  'pdf': 'application/pdf',
};

/// The system file picker, limited to images and PDFs.
Future<PickedDocument?> pickDocumentFromDevice() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: _contentTypes.keys.toList(),
  );
  final file = files.firstOrNull;
  if (file == null) return null;
  final name = file.name;
  final dot = name.lastIndexOf('.');
  final extension = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  return PickedDocument(
    name: name,
    bytes: await file.readAsBytes(),
    contentType: _contentTypes[extension] ?? 'application/octet-stream',
  );
}
