import 'dart:ui' show Color;

import '../constants/expense_categories.dart';
import 'expense_period.dart';

/// Phần chi của một danh mục trong kỳ (US-24).
class CategoryShare {
  const CategoryShare({required this.category, required this.amount, required this.percent});

  /// Một trong [ExpenseCategories.all].
  final String category;

  /// Tổng số tiền của danh mục trong kỳ (đồng).
  final double amount;

  /// Tỷ lệ phần trăm, 1 chữ số thập phân. Tổng các phần luôn đúng 100,0.
  final double percent;

  Color get color => ExpenseCategories.colorOf(category);

  @override
  String toString() => 'CategoryShare($category, $amount, $percent%)';
}

/// Chia tổng chi của kỳ theo danh mục.
///
/// - Gộp theo `categoryType`; tên tự đặt trong "Khác" và loại rỗng/lạ đều tính vào "Khác".
/// - Bỏ danh mục có tổng ≤ 0.
/// - Sắp xếp theo số tiền giảm dần; bằng nhau thì theo thứ tự trong [ExpenseCategories.all].
/// - Phần trăm làm tròn 1 chữ số thập phân bằng phương pháp phần dư lớn nhất, nên tổng đúng 100,0%.
List<CategoryShare> categoryBreakdown(ExpenseSummary summary) {
  final totals = <String, double>{};
  for (final expense in summary.expenses) {
    final category = ExpenseCategories.normalize(expense.categoryType);
    totals[category] = (totals[category] ?? 0) + expense.amount;
  }

  final order = ExpenseCategories.all;
  final entries = totals.entries.where((entry) => entry.value > 0).toList()
    ..sort((a, b) {
      final byAmount = b.value.compareTo(a.value);
      return byAmount != 0 ? byAmount : order.indexOf(a.key).compareTo(order.indexOf(b.key));
    });
  if (entries.isEmpty) return const [];

  final tenths = _largestRemainder(entries.map((entry) => entry.value).toList(), 1000);
  return [
    for (var i = 0; i < entries.length; i++)
      CategoryShare(category: entries[i].key, amount: entries[i].value, percent: tenths[i] / 10),
  ];
}

/// Chia [units] đơn vị theo tỷ lệ [values] (đều > 0): làm tròn xuống rồi cộng 1 cho các phần có phần dư lớn nhất.
/// Phần dư bằng nhau thì ưu tiên phần đứng trước (đã sắp theo số tiền giảm dần).
List<int> _largestRemainder(List<double> values, int units) {
  final total = values.fold<double>(0, (sum, value) => sum + value);
  final exact = values.map((value) => value / total * units).toList();
  final result = exact.map((value) => value.floor()).toList();
  final remaining = units - result.fold<int>(0, (sum, value) => sum + value);
  final byRemainder = List<int>.generate(values.length, (i) => i)
    ..sort((a, b) {
      final diff = (exact[b] - result[b]).compareTo(exact[a] - result[a]);
      return diff != 0 ? diff : a.compareTo(b);
    });
  for (var k = 0; k < remaining; k++) {
    result[byRemainder[k % byRemainder.length]]++;
  }
  return result;
}

/// Định dạng phần trăm kiểu Việt Nam, 1 chữ số thập phân: `33,4%`, `0,0%`; riêng 100 hiển thị `100%`.
String formatPercent(double percent) {
  final tenths = (percent * 10).round();
  if (tenths == 1000) return '100%';
  return '${tenths ~/ 10},${tenths % 10}%';
}
