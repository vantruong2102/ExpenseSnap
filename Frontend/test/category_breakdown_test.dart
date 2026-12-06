import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/constants/expense_categories.dart';
import 'package:frontend/core/utils/category_breakdown.dart';
import 'package:frontend/core/utils/expense_period.dart';
import 'package:frontend/services/expense_service.dart';

final _period = ExpensePeriod.containing(PeriodType.month, DateTime(2026, 12, 6));
var _nextId = 0;

ExpenseEntry _expense(String categoryType, double amount, {String? category, DateTime? date}) => ExpenseEntry(
  id: 'e${_nextId++}',
  amount: amount,
  category: category ?? categoryType,
  categoryType: categoryType,
  date: date ?? DateTime(2026, 12, 6),
  note: '',
);

List<CategoryShare> _breakdown(List<ExpenseEntry> expenses) => categoryBreakdown(summarize(expenses, _period));

int _sumTenths(List<CategoryShare> shares) => shares.fold(0, (sum, share) => sum + (share.percent * 10).round());

void main() {
  group('phần trăm luôn cộng đúng 100,0%', () {
    test('3 danh mục bằng nhau: 33,4 + 33,3 + 33,3', () {
      final shares = _breakdown([_expense('Ăn uống', 100000), _expense('Đi lại', 100000), _expense('Mua sắm', 100000)]);
      expect(shares.map((s) => s.percent), [33.4, 33.3, 33.3]);
      expect(_sumTenths(shares), 1000);
      // Bằng tiền thì theo thứ tự danh mục cố định
      expect(shares.map((s) => s.category), ['Ăn uống', 'Đi lại', 'Mua sắm']);
    });

    test('1 danh mục chiếm 100%', () {
      final shares = _breakdown([_expense('Y tế', 120000), _expense('Y tế', 30000)]);
      expect(shares, hasLength(1));
      expect(shares.single.amount, 150000);
      expect(shares.single.percent, 100);
      expect(formatPercent(shares.single.percent), '100%');
    });

    test('đủ 8 danh mục với số tiền lẻ', () {
      final amounts = <double>[123457, 98765, 45679, 33333, 22222, 11111, 7777, 1234];
      final shares = _breakdown([
        for (var i = 0; i < 8; i++) _expense(ExpenseCategories.all[i], amounts[i]),
      ]);
      expect(shares, hasLength(8));
      expect(_sumTenths(shares), 1000);
      final total = amounts.reduce((a, b) => a + b);
      for (final share in shares) {
        // Mỗi phần lệch so với giá trị thật không quá 0,1 điểm phần trăm
        expect((share.percent - share.amount / total * 100).abs(), lessThan(0.1 + 1e-9), reason: '$share');
      }
    });

    test('danh mục rất nhỏ vẫn hiện (0,0%) và tổng vẫn 100,0%', () {
      final shares = _breakdown([_expense('Hóa đơn', 9999999), _expense('Giải trí', 1)]);
      expect(shares.map((s) => s.category), ['Hóa đơn', 'Giải trí']);
      expect(shares.map((s) => s.percent), [100.0, 0.0]);
      expect(formatPercent(shares.first.percent), '100%');
      expect(formatPercent(shares.last.percent), '0,0%');
      expect(_sumTenths(shares), 1000);
    });

    test('nhiều tổ hợp ngẫu nhiên có định trước đều cộng đúng 1000 phần nghìn', () {
      var seed = 7;
      int next() => seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      for (var round = 0; round < 200; round++) {
        final count = 1 + next() % 8;
        final shares = _breakdown([
          for (var i = 0; i < count; i++) _expense(ExpenseCategories.all[i], (1 + next() % 5000000).toDouble()),
        ]);
        expect(_sumTenths(shares), 1000, reason: 'round $round: $shares');
      }
    });
  });

  group('gộp, ẩn và sắp xếp danh mục', () {
    test('danh mục có tổng 0 bị ẩn', () {
      final shares = _breakdown([_expense('Ăn uống', 50000), _expense('Mua sắm', 0)]);
      expect(shares.map((s) => s.category), ['Ăn uống']);
    });

    test('danh mục không có khoản chi trong kỳ không xuất hiện', () {
      final shares = _breakdown([
        _expense('Ăn uống', 50000),
        _expense('Giải trí', 300000, date: DateTime(2026, 11, 30)), // ngoài kỳ tháng 12
      ]);
      expect(shares.map((s) => s.category), ['Ăn uống']);
      expect(shares.single.percent, 100);
    });

    test('tên tự đặt trong "Khác", loại rỗng và loại lạ đều gộp vào Khác', () {
      final shares = _breakdown([
        _expense('Khác', 10000, category: 'Quà sinh nhật'),
        _expense('Khác', 20000, category: 'Thú cưng'),
        _expense('', 30000),
        _expense('Di chuyển', 40000), // tên cũ, không thuộc 8 loại
        _expense('Ăn uống', 50000),
      ]);
      expect(shares.map((s) => s.category), ['Khác', 'Ăn uống']);
      expect(shares.first.amount, 100000);
      expect(shares.map((s) => s.percent), [66.7, 33.3]);
    });

    test('sắp theo số tiền giảm dần', () {
      final shares = _breakdown([
        _expense('Ăn uống', 10000),
        _expense('Giáo dục', 500000),
        _expense('Đi lại', 70000),
        _expense('Ăn uống', 80000),
      ]);
      expect(shares.map((s) => s.category), ['Giáo dục', 'Ăn uống', 'Đi lại']);
      expect(shares.map((s) => s.amount), [500000, 90000, 70000]);
    });

    test('không có khoản chi: danh sách rỗng', () {
      expect(_breakdown(const []), isEmpty);
    });
  });

  test('mỗi danh mục một màu riêng; loại lạ dùng màu Khác', () {
    final colors = ExpenseCategories.all.map(ExpenseCategories.colorOf).toSet();
    expect(colors, hasLength(8));
    expect(ExpenseCategories.colorOf('Không rõ'), ExpenseCategories.colorOf('Khác'));
  });

  test('formatPercent dùng dấu phẩy thập phân', () {
    expect(formatPercent(0), '0,0%');
    expect(formatPercent(5), '5,0%');
    expect(formatPercent(33.4), '33,4%');
    expect(formatPercent(66.66), '66,7%');
    expect(formatPercent(99.9), '99,9%');
    expect(formatPercent(100), '100%');
  });
}
