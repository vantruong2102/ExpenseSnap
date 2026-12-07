import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/receipt_service.dart';
import '../../widgets/receipt_image.dart';

/// US-18 (EX-39): xem ảnh hóa đơn toàn màn hình, chụm hai ngón hoặc chạm hai lần để phóng to.
class ReceiptViewerScreen extends StatefulWidget {
  const ReceiptViewerScreen({super.key, required this.imageUrl, this.receiptService});

  final String imageUrl;
  final ReceiptService? receiptService;

  static const double minScale = 1;
  static const double maxScale = 5;
  static const double doubleTapScale = 2.5;

  static Future<void> open(BuildContext context, String imageUrl, {ReceiptService? receiptService}) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ReceiptViewerScreen(imageUrl: imageUrl, receiptService: receiptService),
      ),
    );
  }

  @override
  State<ReceiptViewerScreen> createState() => _ReceiptViewerScreenState();
}

class _ReceiptViewerScreenState extends State<ReceiptViewerScreen> {
  final _transformation = TransformationController();
  Offset _doubleTapPosition = Offset.zero;
  int _attempt = 0;

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_transformation.value.getMaxScaleOnAxis() > ReceiptViewerScreen.minScale + 0.01) {
      _transformation.value = Matrix4.identity();
      return;
    }
    // Phóng to quanh điểm vừa chạm
    const scale = ReceiptViewerScreen.doubleTapScale;
    final point = _doubleTapPosition;
    _transformation.value = Matrix4.identity()
      ..translateByDouble(-point.dx * (scale - 1), -point.dy * (scale - 1), 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  void _retry() => setState(() => _attempt++);

  Widget _error(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.broken_image_outlined, size: 48, color: Colors.white54),
        const SizedBox(height: 10),
        const Text(
          'Không tải được ảnh hóa đơn',
          style: TextStyle(fontFamily: AppFonts.body, fontSize: 13, color: Colors.white),
        ),
        const SizedBox(height: 6),
        TextButton.icon(
          onPressed: _retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Thử lại'),
          style: TextButton.styleFrom(foregroundColor: Colors.white),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Đóng',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Ảnh hóa đơn', style: TextStyle(fontFamily: AppFonts.body, fontSize: 15)),
      ),
      body: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onDoubleTapDown: (details) => _doubleTapPosition = details.localPosition,
              onDoubleTap: _toggleZoom,
              child: InteractiveViewer(
                transformationController: _transformation,
                minScale: ReceiptViewerScreen.minScale,
                maxScale: ReceiptViewerScreen.maxScale,
                child: SizedBox.expand(
                  child: Semantics(
                    image: true,
                    label: 'Ảnh hóa đơn',
                    child: ReceiptImage(
                      key: ValueKey(_attempt),
                      imageUrl: widget.imageUrl,
                      fit: BoxFit.contain,
                      receiptService: widget.receiptService,
                      errorBuilder: _error,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SafeArea(
            top: false,
            minimum: EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text(
              'Chụm hai ngón hoặc chạm hai lần để phóng to',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}
