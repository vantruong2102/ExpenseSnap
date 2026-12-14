import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/receipt_service.dart';

/// Ảnh hóa đơn của khoản chi.
///
/// Ảnh lưu ở receipt-service (`/api/receipts/{id}/image/`) cần JWT nên được tải qua [ReceiptService]
/// (tự lấy JWT mới khi hết hạn). URL đầy đủ khác (ảnh Firebase Storage cũ) hiển thị bằng Image.network.
class ReceiptImage extends StatefulWidget {
  const ReceiptImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.receiptService,
    this.errorBuilder,
  });

  final String imageUrl;
  final BoxFit fit;
  final int? cacheWidth;
  final ReceiptService? receiptService;

  /// Hiển thị khi không tải được ảnh; mặc định là biểu tượng ảnh lỗi.
  final WidgetBuilder? errorBuilder;

  static bool isProtectedPath(String imageUrl) => imageUrl.startsWith('/');

  // EX-39: nhớ ảnh đã tải (theo đường dẫn) để mở màn xem toàn màn hình không phải tải lại.
  // Lần tải lỗi bị bỏ khỏi bộ nhớ đệm để "Thử lại" tải lại thật.
  static const _maxCached = 20;
  static final Map<String, Future<Uint8List>> _cache = {};

  static Future<Uint8List> _download(String path, ReceiptService service) {
    final cached = _cache.remove(path);
    if (cached != null) return _cache[path] = cached; // đưa về cuối: dùng gần nhất
    final future = service.downloadImage(path);
    _cache[path] = future;
    future.then((_) {}, onError: (Object _) {
      if (identical(_cache[path], future)) _cache.remove(path);
    });
    while (_cache.length > _maxCached) {
      _cache.remove(_cache.keys.first);
    }
    return future;
  }

  @visibleForTesting
  static void clearCache() => _cache.clear();

  @override
  State<ReceiptImage> createState() => _ReceiptImageState();
}

class _ReceiptImageState extends State<ReceiptImage> {
  Future<Uint8List>? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ReceiptImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) _load();
  }

  void _load() {
    _bytes = ReceiptImage.isProtectedPath(widget.imageUrl)
        ? ReceiptImage._download(widget.imageUrl, widget.receiptService ?? ReceiptService())
        : null;
  }

  Widget _error(BuildContext context) =>
      widget.errorBuilder?.call(context) ??
      const Center(child: Icon(Icons.broken_image_outlined, color: Colors.black38));

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) {
      return Image.network(
        widget.imageUrl,
        fit: widget.fit,
        cacheWidth: widget.cacheWidth,
        errorBuilder: (context, _, _) => _error(context),
      );
    }
    return FutureBuilder<Uint8List>(
      future: bytes,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return Image.memory(
            snapshot.data!,
            fit: widget.fit,
            cacheWidth: widget.cacheWidth,
            errorBuilder: (context, _, _) => _error(context),
          );
        }
        if (snapshot.hasError) return _error(context);
        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
      },
    );
  }
}
