import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/theme/app_theme.dart';
import 'package:frontend/screens/home/expense_detail_screen.dart';
import 'package:frontend/screens/home/expense_receipt_screen.dart';
import 'package:frontend/screens/receipt_viewer/receipt_viewer_screen.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/auth_service.dart';
import 'package:frontend/services/expense_service.dart';
import 'package:frontend/services/receipt_service.dart';
import 'package:frontend/widgets/receipt_image.dart';

// 1x1 transparent PNG
final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

const _imagePath = '/api/receipts/7/image/';

/// receipt-service giả: trả ảnh PNG, hoặc lỗi mạng ở [failFirst] lần đầu.
class _FakeReceiptService extends ReceiptService {
  _FakeReceiptService({this.failFirst = 0});

  int failFirst;
  final requested = <String>[];

  @override
  Future<Uint8List> downloadImage(String imagePath) async {
    requested.add(imagePath);
    if (failFirst > 0) {
      failFirst--;
      throw ApiException.network;
    }
    return _pngBytes;
  }
}

ExpenseEntry _expense({String? imageUrl, String categoryType = 'Ăn uống'}) => ExpenseEntry(
  id: 'abcdef123456',
  amount: 1250000,
  category: categoryType,
  categoryType: categoryType,
  date: DateTime(2026, 12, 6),
  note: '',
  receiptImageUrl: imageUrl,
);

Widget _app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void main() {
  setUp(() {
    ReceiptImage.clearCache();
    AuthSession.instance.clear();
  });

  group('ExpenseDetailScreen (EX-39)', () {
    testWidgets('hiển thị ảnh hóa đơn và chạm để mở màn xem toàn màn hình', (tester) async {
      final receipts = _FakeReceiptService();
      await tester.pumpWidget(
        _app(ExpenseDetailScreen(expense: _expense(imageUrl: _imagePath), receiptService: receipts)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReceiptImage), findsOneWidget);
      expect(find.byIcon(Icons.zoom_out_map), findsOneWidget);
      expect(find.text('Không có ảnh'), findsNothing);

      await tester.tap(find.byType(ReceiptImage));
      await tester.pumpAndSettle();

      expect(find.byType(ReceiptViewerScreen), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.text('Ảnh hóa đơn'), findsOneWidget);
      // Ảnh đã tải ở màn chi tiết được dùng lại, không tải lần hai
      expect(receipts.requested, [_imagePath]);
    });

    testWidgets('không có ảnh: hiện "Không có ảnh" và chạm không mở gì', (tester) async {
      await tester.pumpWidget(_app(ExpenseDetailScreen(expense: _expense(), receiptService: _FakeReceiptService())));
      await tester.pumpAndSettle();

      expect(find.text('Không có ảnh'), findsOneWidget);
      expect(find.byType(ReceiptImage), findsNothing);

      await tester.tap(find.text('Không có ảnh'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptViewerScreen), findsNothing);
    });

    testWidgets('chuỗi tiếng Việt và biểu tượng danh mục hiển thị đúng', (tester) async {
      await tester.pumpWidget(_app(ExpenseDetailScreen(expense: _expense(), receiptService: _FakeReceiptService())));
      await tester.pumpAndSettle();

      expect(find.text('PHIẾU CHI TIẾT'), findsOneWidget);
      expect(find.text('1.250.000 đ'), findsOneWidget);
      expect(find.text('Sửa phiếu chi'), findsOneWidget);
      expect(find.byIcon(Icons.restaurant_outlined), findsOneWidget);

      await tester.pumpWidget(
        _app(ExpenseDetailScreen(expense: _expense(categoryType: 'Đi lại'), receiptService: _FakeReceiptService())),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.directions_bus_outlined), findsOneWidget);
    });
  });

  group('ReceiptViewerScreen (EX-39)', () {
    Future<TransformationController> pumpViewer(WidgetTester tester, ReceiptService service) async {
      await tester.pumpWidget(_app(ReceiptViewerScreen(imageUrl: _imagePath, receiptService: service)));
      await tester.pumpAndSettle();
      return tester.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!;
    }

    Future<void> doubleTap(WidgetTester tester) async {
      final center = tester.getCenter(find.byType(InteractiveViewer));
      await tester.tapAt(center);
      await tester.pump(kDoubleTapMinTime);
      await tester.tapAt(center);
      await tester.pumpAndSettle();
    }

    testWidgets('phóng to được: giới hạn 1x–5x, chạm hai lần để phóng to rồi thu nhỏ', (tester) async {
      final controller = await pumpViewer(tester, _FakeReceiptService());
      final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));

      expect(viewer.minScale, 1);
      expect(viewer.maxScale, 5);
      expect(controller.value.getMaxScaleOnAxis(), 1);

      await doubleTap(tester);
      expect(controller.value.getMaxScaleOnAxis(), closeTo(ReceiptViewerScreen.doubleTapScale, 0.001));

      await doubleTap(tester);
      expect(controller.value.getMaxScaleOnAxis(), 1);
    });

    testWidgets('tải ảnh lỗi: báo lỗi tiếng Việt và "Thử lại" tải lại được', (tester) async {
      final receipts = _FakeReceiptService(failFirst: 1);
      await pumpViewer(tester, receipts);

      expect(find.text('Không tải được ảnh hóa đơn'), findsOneWidget);

      await tester.tap(find.text('Thử lại'));
      // Nút nằm trong vùng nhận chạm hai lần: chạm đơn được xử lý sau thời gian chờ chạm hai lần
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();

      expect(find.text('Không tải được ảnh hóa đơn'), findsNothing);
      expect(find.byType(Image), findsOneWidget);
      expect(receipts.requested, [_imagePath, _imagePath]);
    });

    testWidgets('nút Đóng quay về màn trước', (tester) async {
      final receipts = _FakeReceiptService();
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => ReceiptViewerScreen.open(context, _imagePath, receiptService: receipts),
              child: const Text('mở'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('mở'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptViewerScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Đóng'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptViewerScreen), findsNothing);
    });
  });

  testWidgets('ExpenseReceiptScreen: chạm ảnh nhỏ mở cùng màn xem ảnh (EX-39)', (tester) async {
    await tester.pumpWidget(_app(ExpenseReceiptScreen(expense: _expense(imageUrl: _imagePath))));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ReceiptImage));
    await tester.pumpAndSettle();

    expect(find.byType(ReceiptViewerScreen), findsOneWidget);
  });
}
