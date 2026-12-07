import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:frontend/core/theme/app_theme.dart';
import 'package:frontend/screens/home/home_screen.dart';
import 'package:frontend/screens/transactions/transactions_screen.dart';

// Như MockFirebaseApp mặc định nhưng có storageBucket: HomeScreen tạo ExpenseService,
// mà FirebaseStorage.instance báo lỗi no-bucket nếu app không có bucket (giá trị giả, không gọi mạng).
class _FirebaseCoreMockWithBucket extends MockFirebaseApp {
  @override
  Future<List<CoreInitializeResponse>> initializeCore() async {
    return [
      CoreInitializeResponse(
        name: defaultFirebaseAppName,
        options: CoreFirebaseOptions(
          apiKey: '123',
          projectId: '123',
          appId: '123',
          messagingSenderId: '123',
          storageBucket: 'test-bucket',
        ),
        pluginConstants: {},
      ),
    ];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestFirebaseCoreHostApi.setUp(_FirebaseCoreMockWithBucket());

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  testWidgets('renders transactions with the app theme on a phone viewport', (tester) async {
    tester.view.physicalSize = const Size(384, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: TransactionsScreen(onBack: () {}, onProfile: () {}, onCapture: () {}),
        ),
      ),
    );

    expect(find.text('Giao dịch'), findsOneWidget);
    expect(find.text('Danh sách'), findsOneWidget);
    expect(find.text('Không tìm thấy khoản chi phù hợp'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();

    expect(find.text('Lọc theo danh mục'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starts on home and returns to home from the profile tab', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const HomeScreen()));

    expect(find.text('Chào Bạn'), findsOneWidget);
    expect(find.text('Không tìm thấy khoản chi phù hợp'), findsNothing);

    await tester.tap(find.text('Giao dịch'));
    await tester.pumpAndSettle();
    expect(find.text('Không tìm thấy khoản chi phù hợp'), findsOneWidget);

    await tester.tap(find.text('Cá nhân'));
    await tester.pumpAndSettle();
    expect(find.text('MỤC THIẾT LẬP'), findsOneWidget);

    await tester.tap(find.text('Trang chủ'));
    await tester.pumpAndSettle();

    expect(find.text('Chào Bạn'), findsOneWidget);
    expect(find.text('MỤC THIẾT LẬP'), findsNothing);

    await tester.tap(find.text('Cá nhân'));
    await tester.pumpAndSettle();
    expect(find.text('MỤC THIẾT LẬP'), findsOneWidget);

    await tester.tap(find.text('Giao dịch'));
    await tester.pumpAndSettle();

    expect(find.text('Không tìm thấy khoản chi phù hợp'), findsOneWidget);
    expect(find.text('Chức năng sẽ được phát triển ở Sprint sau.'), findsNothing);
  });
}
