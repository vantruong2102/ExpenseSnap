import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart' show setupFirebaseCoreMocks;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/theme/app_theme.dart';
import 'package:frontend/screens/home/home_screen.dart';
import 'package:frontend/screens/statistics/statistics_screen.dart';
import 'package:frontend/services/expense_service.dart';
import 'package:frontend/services/receipt_service.dart';

const _uid = 'firebase-uid-1';

/// 12:00 Chủ nhật 06/12/2026 giờ Việt Nam.
DateTime _fixedNow() => DateTime.utc(2026, 12, 6, 5);

/// ExpenseService lỗi khi tải trong [failures] lần đầu, sau đó trả [expenses].
class _FlakyExpenseService extends ExpenseService {
  _FlakyExpenseService({required this.failures, this.expenses = const []})
    : super(auth: MockFirebaseAuth(), firestore: FakeFirebaseFirestore(), receiptService: ReceiptService());

  int failures;
  final List<ExpenseEntry> expenses;
  int calls = 0;

  @override
  Future<List<ExpenseEntry>> listExpenses() async {
    calls++;
    if (failures > 0) {
      failures--;
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
    return expenses;
  }
}

Future<void> _pumpStatistics(WidgetTester tester, ExpenseService service) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: StatisticsScreen(expenseService: service, clock: _fixedNow)),
    ),
  );
  await tester.pumpAndSettle();
}

String _total(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('statistics-total'))).data!;

void main() {
  late FakeFirebaseFirestore firestore;

  Future<void> addExpense(String uid, String id, double amount, DateTime date, {String category = 'Ăn uống'}) =>
      firestore.collection('users').doc(uid).collection('expenses').doc(id).set({
        'amount': amount,
        'category': category,
        'category_type': category,
        'expense_date': Timestamp.fromDate(date),
        'note': '',
      });

  ExpenseService signedInService() => ExpenseService(
    auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: _uid, email: 'tri@example.com')),
    firestore: firestore,
    receiptService: ReceiptService(),
  );

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    await addExpense(_uid, 'today', 45000, DateTime(2026, 12, 6));
    await addExpense(_uid, 'dec-1', 150000, DateTime(2026, 12, 1));
    await addExpense(_uid, 'nov-30', 200000, DateTime(2026, 11, 30));
    await addExpense(_uid, 'dec-10', 1000000, DateTime(2026, 12, 10));
    await addExpense(_uid, 'last-year', 7000000, DateTime(2025, 12, 6));
    // Khoản chi của người dùng khác cùng ngày: không được tính
    await addExpense('other-user', 'today', 9999999, DateTime(2026, 12, 6));
  });

  testWidgets('mặc định kỳ Tháng, đổi Tuần / Ngày thì tổng đổi đúng', (tester) async {
    await _pumpStatistics(tester, signedInService());

    expect(find.text('Thống kê'), findsOneWidget);
    expect(find.text('THÁNG NÀY · 12/2026'), findsOneWidget);
    expect(_total(tester), '1.195.000 ₫');
    expect(find.text('3 khoản chi'), findsOneWidget);

    await tester.tap(find.text('Tuần'));
    await tester.pumpAndSettle();
    expect(find.text('TUẦN NÀY · 30/11 – 06/12/2026'), findsOneWidget);
    expect(_total(tester), '395.000 ₫');
    expect(find.text('3 khoản chi'), findsOneWidget);

    await tester.tap(find.text('Ngày'));
    await tester.pumpAndSettle();
    expect(find.text('HÔM NAY · 06/12/2026'), findsOneWidget);
    expect(_total(tester), '45.000 ₫');
    expect(find.text('1 khoản chi'), findsOneWidget);

    await tester.tap(find.text('Tháng'));
    await tester.pumpAndSettle();
    expect(_total(tester), '1.195.000 ₫');
    expect(tester.takeException(), isNull);
  });

  testWidgets('kỳ không có khoản chi: hiển thị 0 ₫ và thông báo', (tester) async {
    firestore = FakeFirebaseFirestore();
    await addExpense(_uid, 'old', 50000, DateTime(2026, 10, 1));
    await _pumpStatistics(tester, signedInService());

    expect(_total(tester), '0 ₫');
    expect(find.text('Chưa có khoản chi trong kỳ này'), findsOneWidget);
  });

  testWidgets('chưa đăng nhập: không đọc dữ liệu của ai, tổng 0 ₫', (tester) async {
    final service = ExpenseService(auth: MockFirebaseAuth(), firestore: firestore, receiptService: ReceiptService());
    await _pumpStatistics(tester, service);

    expect(_total(tester), '0 ₫');
    expect(find.text('Chưa có khoản chi trong kỳ này'), findsOneWidget);
  });

  testWidgets('tải lỗi: hiện thông báo và "Thử lại" tải lại được', (tester) async {
    final service = _FlakyExpenseService(
      failures: 1,
      expenses: [
        ExpenseEntry(
          id: 'a',
          amount: 1250000,
          category: 'Mua sắm',
          categoryType: 'Mua sắm',
          date: DateTime(2026, 12, 5),
          note: '',
        ),
      ],
    );
    await _pumpStatistics(tester, service);

    expect(find.text('Không tải được dữ liệu chi tiêu.'), findsOneWidget);
    expect(find.byKey(const ValueKey('statistics-total')), findsNothing);

    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();

    expect(service.calls, 2);
    expect(find.text('Không tải được dữ liệu chi tiêu.'), findsNothing);
    expect(_total(tester), '1.250.000 ₫');
  });

  group('biểu đồ tròn theo danh mục (EX-24)', () {
    setUp(() async {
      firestore = FakeFirebaseFirestore();
      await addExpense(_uid, 'an-uong', 45000, DateTime(2026, 12, 6));
      await addExpense(_uid, 'di-lai', 150000, DateTime(2026, 12, 1), category: 'Đi lại');
      await addExpense(_uid, 'mua-sam', 300000, DateTime(2026, 12, 10), category: 'Mua sắm');
      await addExpense(_uid, 'giai-tri', 200000, DateTime(2026, 11, 30), category: 'Giải trí'); // chỉ thuộc kỳ tuần
      await addExpense('other-user', 'y-te', 9999999, DateTime(2026, 12, 6), category: 'Y tế');
    });

    void useTallViewport(WidgetTester tester) {
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    Map<String, String> legend(WidgetTester tester) {
      final rows = <String, String>{};
      for (final element in find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('category-legend-')).evaluate()) {
        final texts = find
            .descendant(of: find.byWidget(element.widget), matching: find.byType(Text))
            .evaluate()
            .map((e) => (e.widget as Text).data!)
            .toList();
        rows[texts[0]] = '${texts[1]} | ${texts[2]}';
      }
      return rows;
    }

    testWidgets('chú thích có tên, số tiền, phần trăm; đổi kỳ thì biểu đồ cập nhật', (tester) async {
      useTallViewport(tester);
      await _pumpStatistics(tester, signedInService());

      expect(find.text('THEO DANH MỤC'), findsOneWidget);
      expect(find.byKey(const ValueKey('category-pie-chart')), findsOneWidget);
      expect(legend(tester), {
        'Mua sắm': '300.000 ₫ | 60,6%',
        'Đi lại': '150.000 ₫ | 30,3%',
        'Ăn uống': '45.000 ₫ | 9,1%',
      });
      expect(legend(tester).keys.toList(), ['Mua sắm', 'Đi lại', 'Ăn uống']);

      await tester.tap(find.text('Tuần'));
      await tester.pumpAndSettle();
      expect(legend(tester), {
        'Giải trí': '200.000 ₫ | 50,6%',
        'Đi lại': '150.000 ₫ | 38,0%',
        'Ăn uống': '45.000 ₫ | 11,4%',
      });

      await tester.tap(find.text('Ngày'));
      await tester.pumpAndSettle();
      expect(legend(tester), {'Ăn uống': '45.000 ₫ | 100%'});
      expect(find.text('Đi lại'), findsNothing);
      expect(find.text('Y tế'), findsNothing); // dữ liệu của người khác
      expect(tester.takeException(), isNull);
    });

    testWidgets('mỗi danh mục một màu khác nhau', (tester) async {
      useTallViewport(tester);
      await _pumpStatistics(tester, signedInService());

      final colors = find
          .byWidgetPredicate((w) => w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('category-color-'))
          .evaluate()
          .map((e) => ((e.widget as Container).decoration! as BoxDecoration).color)
          .toList();
      expect(colors, hasLength(3));
      expect(colors.toSet(), hasLength(3));
    });

    testWidgets('chạm dòng chú thích: giữa biểu đồ hiện phần trăm của danh mục, chạm lại để bỏ chọn', (tester) async {
      useTallViewport(tester);
      await _pumpStatistics(tester, signedInService());
      expect(find.text('Tổng chi'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('category-legend-Đi lại')));
      await tester.pumpAndSettle();
      expect(find.text('Tổng chi'), findsNothing);
      expect(find.text('Đi lại'), findsNWidgets(2)); // chú thích + giữa biểu đồ
      expect(find.text('30,3%'), findsNWidgets(2));

      await tester.tap(find.byKey(const ValueKey('category-legend-Đi lại')));
      await tester.pumpAndSettle();
      expect(find.text('Tổng chi'), findsOneWidget);
    });

    testWidgets('kỳ không có dữ liệu: hiện thông báo, không vẽ biểu đồ', (tester) async {
      useTallViewport(tester);
      firestore = FakeFirebaseFirestore();
      await addExpense(_uid, 'old', 50000, DateTime(2026, 10, 1), category: 'Mua sắm');
      await _pumpStatistics(tester, signedInService());

      expect(find.text('Chưa có khoản chi trong kỳ này để vẽ biểu đồ.'), findsOneWidget);
      expect(find.byKey(const ValueKey('category-pie-chart')), findsNothing);
    });
  });

  group('tab Thống kê ở Trang chủ', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();

    setUpAll(() async {
      await Firebase.initializeApp();
    });

    testWidgets('mở màn Thống kê thay vì báo "Sprint sau", nút quay lại về Trang chủ', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const HomeScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Thống kê'));
      await tester.pumpAndSettle();

      expect(find.byType(StatisticsScreen), findsOneWidget);
      expect(find.textContaining('Sprint sau'), findsNothing);
      expect(find.text('Chưa có khoản chi trong kỳ này'), findsOneWidget);

      await tester.tap(find.byTooltip('Quay lại'));
      await tester.pumpAndSettle();
      expect(find.byType(StatisticsScreen), findsNothing);
      expect(find.text('Chào Bạn'), findsOneWidget);
    });
  });
}
