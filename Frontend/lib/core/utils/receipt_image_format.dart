import 'dart:typed_data';

/// Checks the image signature and returns its actual MIME type.
class ReceiptImageFormat {
  static const unsupportedMessage = 'Chỉ hỗ trợ ảnh JPG/JPEG hoặc PNG.';

  static String contentTypeOf(Uint8List bytes) {
    final isJpeg =
        bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
    if (isJpeg) return 'image/jpeg';

    const pngSignature = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    var isPng = bytes.length >= pngSignature.length;
    for (var index = 0; isPng && index < pngSignature.length; index++) {
      isPng = bytes[index] == pngSignature[index];
    }
    if (isPng) return 'image/png';

    throw const FormatException(unsupportedMessage);
  }
}