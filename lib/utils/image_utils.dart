// lib/utils/image_utils.dart
import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Compress and resize image bytes to speed up uploads.
/// - targetMaxWidth: maximum width (keeps aspect ratio)
/// - jpegQuality: 1..100
/// Returns new bytes encoded as JPEG.
Future<Uint8List> compressImageBytes(
  Uint8List inputBytes, {
  int targetMaxWidth = 1280,
  int jpegQuality = 80,
}) async {
  try {
    final decoded = img.decodeImage(inputBytes);
    if (decoded == null) return inputBytes; // fallback

    img.Image processed = decoded;

    if (decoded.width > targetMaxWidth) {
      final newHeight =
          (decoded.height * (targetMaxWidth / decoded.width)).round();
      processed = img.copyResize(
        decoded,
        width: targetMaxWidth,
        height: newHeight,
        interpolation: img.Interpolation.average,
      );
    }

    final jpg = img.encodeJpg(processed, quality: jpegQuality);
    return Uint8List.fromList(jpg);
  } catch (_) {
    // If compression fails, return original bytes
    return inputBytes;
  }
}
