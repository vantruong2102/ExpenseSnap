import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart' show setupFirebaseCoreMocks;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/theme/app_theme.dart';
import 'package:frontend/screens/home/home_screen.dart';
import 'package:frontend/screens/home/manual_expense_screen.dart';
import 'package:frontend/screens/receipt_capture/receipt_capture_screen.dart';
import 'package:frontend/screens/receipt_preview/receipt_preview_screen.dart';
import 'package:frontend/services/expense_service.dart';
import 'package:frontend/services/receipt_service.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

// 1x1 transparent PNG
final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

/// Lưu khoản chi vào Firestore giả; chỉ ghi lại ảnh thay vì tải lên Firebase Storage.
class _FakeExpenseService extends ExpenseService {
  _FakeExpenseService()
    : super(
        auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'uid-1')),
        firestore: FakeFirebaseFirestore(),
        receiptService: ReceiptService(),
      );

  final savedImages = <Uint8List?>[];
  Object? error;

  @override
  Future<void> addExpense({
    required double amount,
    required String category,
    String? categoryType,
    required DateTime expenseDate,
    String note = '',
    String? location,
    String? paymentMethod,
    Uint8List? receiptImageBytes,
    String? receiptImageContentType,
  }) async {
    if (error != null) throw error!;
    savedImages.add(receiptImageBytes);
    await super.addExpense(
      amount: amount,
      category: category,
      categoryType: categoryType,
      expenseDate: expenseDate,
      note: note,
    );
  }
}

class _FakeImagePicker extends ImagePickerPlatform with MockPlatformInterfaceMixin {
  XFile? image;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => image;
}

class _FakeCamera extends Fake with MockPlatformInterfaceMixin implements CameraPlatform {
  @override
  Future<List<CameraDescription>> availableCameras() async => const [
    CameraDescription(name: 'back', lensDirection: CameraLensDirection.back, sensorOrientation: 90),
  ];

  @override
  Future<int> createCameraWithSettings(CameraDescription description, MediaSettings? settings) async => 1;

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) => Stream.value(
    CameraInitializedEvent(cameraId, 720, 1280, ExposureMode.auto, false, FocusMode.auto, false),
  );

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) => StreamController<CameraErrorEvent>().stream;

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      Stream.value(const DeviceOrientationChangedEvent(DeviceOrientation.portraitUp));

  @override
  Future<void> initializeCamera(int cameraId, {ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown}) async {}

  @override
  Future<void> setFlashMode(int cameraId, FlashMode mode) async {}

  @override
  Future<XFile> takePicture(int cameraId) async => XFile.fromData(_pngBytes, name: 'camera.png');

  @override
  Widget buildPreview(int cameraId) => const SizedBox();

  @override
  Future<void> dispose(int cameraId) async {}

  @override
  Future<double> getMaxZoomLevel(int cameraId) async => 1;

  @override
  Future<double> getMinZoomLevel(int cameraId) async => 1;

  @override
  Future<void> setFocusPoint(int cameraId, Point<double>? point) async {}
}

/// Storage khi mất mạng: việc tải ảnh không bao giờ hoàn tất.
class _HangingStorage extends Fake implements FirebaseStorage {
  final task = _HangingUpload();

  @override
  Reference ref([String? path]) => _HangingReference(task);
}

class _HangingReference extends Fake implements Reference {
  _HangingReference(this.task);

  final _HangingUpload task;

  @override
  UploadTask putData(Uint8List data, [SettableMetadata? metadata]) => task;
}

class _HangingUpload extends Fake implements UploadTask {
  bool cancelled = false;

  @override
  Future<TaskSnapshot> timeout(Duration timeLimit, {FutureOr<TaskSnapshot> Function()? onTimeout}) =>
      Completer<TaskSnapshot>().future.timeout(timeLimit, onTimeout: onTimeout);

  @override
  Future<bool> cancel() async => cancelled = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  late _FakeExpenseService expenses;
  late _FakeImagePicker picker;

  setUpAll(() async => Firebase.initializeApp());

  setUp(() {
    expenses = _FakeExpenseService();
    picker = _FakeImagePicker()..image = XFile.fromData(_pngBytes, name: 'gallery.png');
    ImagePickerPlatform.instance = picker;
    CameraPlatform.instance = _FakeCamera();
  });

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openCapture(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: HomeScreen(expenseService: expenses)));
    await tester.pumpAndSettle();
    expect(find.text('0 đ'), findsWidgets);
    await tester.tap(find.text('Chụp hóa đơn'));
    await tester.pumpAndSettle();
    expect(find.byType(ReceiptCaptureScreen), findsOneWidget);
  }

  final shutter = find.byIcon(Icons.photo_camera);
  final gallery = find.byIcon(Icons.photo_library_outlined);

  Future<void> fillAndSave(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).first, '45000');
    await tapVisible(tester, find.text('Ăn uống'));
    await tester.scrollUntilVisible(find.text('Lưu khoản chi'), 200, scrollable: find.byType(Scrollable).first);
    await tapVisible(tester, find.text('Lưu khoản chi'));
  }

  for (final (name, source) in [('camera (EX-164)', shutter), ('bộ sưu tập (EX-165)', gallery)]) {
    testWidgets('ảnh từ $name: mở form kèm ảnh, lưu xong Trang chủ cập nhật tổng tháng', (tester) async {
      await openCapture(tester);
      await tapVisible(tester, source);
      expect(find.byType(ReceiptPreviewScreen), findsOneWidget);

      await tester.tap(find.text('Nhập khoản chi'));
      await tester.pumpAndSettle();
      expect(find.byType(ManualExpenseScreen), findsOneWidget);

      await fillAndSave(tester);

      expect(expenses.savedImages, [_pngBytes]);
      expect(find.byType(ReceiptCaptureScreen), findsNothing);
      expect(find.text('45.000 đ'), findsWidgets);
      expect(find.text('Đã thêm khoản chi.'), findsOneWidget);
    });
  }

  testWidgets('hủy chọn ảnh: ở lại màn chụp, không báo lỗi', (tester) async {
    picker.image = null;
    await openCapture(tester);
    await tapVisible(tester, gallery);

    expect(find.byType(ReceiptCaptureScreen), findsOneWidget);
    expect(find.byType(ReceiptPreviewScreen), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('file không phải JPG/PNG: báo lỗi tiếng Việt, không mở form', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: ReceiptPreviewScreen(image: XFile.fromData(Uint8List.fromList([1, 2, 3])), expenseService: expenses)),
    );
    await tester.pump();
    tester.takeException(); // Image.memory không giải mã được dữ liệu giả
    await tester.tap(find.text('Nhập khoản chi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    tester.takeException();

    expect(find.text('Chỉ hỗ trợ ảnh JPG/JPEG hoặc PNG.'), findsOneWidget);
    expect(find.byType(ManualExpenseScreen), findsNothing);
  });

  testWidgets('lưu lỗi: giữ form, có "Thử lại" và thử lại lưu được', (tester) async {
    expenses.error = const ReceiptUploadException('Đã mất mạng.');
    await openCapture(tester);
    await tapVisible(tester, gallery);
    await tester.tap(find.text('Nhập khoản chi'));
    await tester.pumpAndSettle();
    await fillAndSave(tester);

    expect(find.byType(ManualExpenseScreen), findsOneWidget);
    expect(find.textContaining('Không tải được ảnh hóa đơn'), findsOneWidget);

    expenses.error = null;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(expenses.savedImages, [_pngBytes]);
    expect(find.text('45.000 đ'), findsWidgets);
  });

  testWidgets('quay lại từ form: về màn xem ảnh, chưa lưu gì', (tester) async {
    await openCapture(tester);
    await tapVisible(tester, gallery);
    await tester.tap(find.text('Nhập khoản chi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();

    expect(find.byType(ReceiptPreviewScreen), findsOneWidget);
    expect(expenses.savedImages, isEmpty);
  });

  testWidgets('mất mạng khi tải ảnh: sau 30 giây báo lỗi, hủy tải và không lưu khoản chi', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final storage = _HangingStorage();
    final service = ExpenseService(
      auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'uid-1')),
      firestore: firestore,
      storage: storage,
      receiptService: ReceiptService(),
    );
    Object? error;
    unawaited(
      service
          .addExpense(amount: 1000, category: 'Ăn uống', expenseDate: DateTime.now(), receiptImageBytes: _pngBytes)
          .catchError((Object e) => error = e),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(error, isNull);
    await tester.pump(const Duration(seconds: 31));
    await tester.pump();

    expect(error, isA<ReceiptUploadException>());
    expect(storage.task.cancelled, isTrue);
    expect((await firestore.collection('users').doc('uid-1').collection('expenses').get()).docs, isEmpty);
  });
}
