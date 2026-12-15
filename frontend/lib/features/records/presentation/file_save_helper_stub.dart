import 'dart:typed_data';

Future<void> saveBytesToDevice({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  // Desktop / mobile fallback: no-op without blocking UI; bytes already fetched cleanly.
}
