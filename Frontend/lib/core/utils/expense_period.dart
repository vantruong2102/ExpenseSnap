import '../../services/expense_service.dart';

/// Loại kỳ thống kê (US-23). Dùng chung cho tổng chi theo kỳ (EX-23), biểu đồ tròn (EX-24) và biểu đồ cột (US-25).
enum PeriodType { day, week, month }

extension PeriodTypeLabel on PeriodType {
  /// Nhãn trên bộ chọn kỳ.
  String get label => switch (this) {
    PeriodType.day => 'Ngày',
    PeriodType.week => 'Tuần',
    PeriodType.month => 'Tháng',
  };

  /// Tên kỳ hiện tại, ví dụ "Tháng này".
  String get currentLabel => switch (this) {
    PeriodType.day => 'Hôm nay',
    PeriodType.week => 'Tuần này',
    PeriodType.month => 'Tháng này',
  };
}

/// Việt Nam (Asia/Ho_Chi_Minh) luôn là UTC+7, không có giờ mùa hè.
const Duration vietnamUtcOffset = Duration(hours: 7);

/// Ngày lịch hiện tại ở Việt Nam, không phụ thuộc múi giờ của máy.
DateTime vietnamToday(DateTime now) {
  final vietnam = now.toUtc().add(vietnamUtcOffset);
  return _dateOnly(vietnam);
}

/// Ngày lịch thuần (năm/tháng/ngày) biểu diễn bằng nửa đêm UTC, để cộng trừ ngày không bị lệch vì múi giờ.
DateTime _dateOnly(DateTime date) => DateTime.utc(date.year, date.month, date.day);

String _two(int value) => value.toString().padLeft(2, '0');

/// Một kỳ thống kê: khoảng ngày lịch [start, end], tính cả hai đầu.
class ExpensePeriod {
  ExpensePeriod._(this.type, this.start, this.end);

  /// Kỳ [type] chứa ngày lịch [date] (chỉ lấy năm/tháng/ngày của [date]). Tuần bắt đầu từ thứ Hai.
  factory ExpensePeriod.containing(PeriodType type, DateTime date) {
    final day = _dateOnly(date);
    switch (type) {
      case PeriodType.day:
        return ExpensePeriod._(type, day, day);
      case PeriodType.week:
        final monday = day.subtract(Duration(days: day.weekday - DateTime.monday));
        return ExpensePeriod._(type, monday, monday.add(const Duration(days: 6)));
      case PeriodType.month:
        // Ngày 0 của tháng sau là ngày cuối của tháng này: tự đúng với tháng 28/29/30/31 ngày và năm nhuận
        return ExpensePeriod._(type, DateTime.utc(day.year, day.month, 1), DateTime.utc(day.year, day.month + 1, 0));
    }
  }

  /// Kỳ [type] hiện tại theo giờ Việt Nam.
  factory ExpensePeriod.current(PeriodType type, DateTime now) => ExpensePeriod.containing(type, vietnamToday(now));

  final PeriodType type;

  /// Ngày đầu kỳ (nửa đêm UTC, chỉ dùng năm/tháng/ngày).
  final DateTime start;

  /// Ngày cuối kỳ, tính cả ngày này.
  final DateTime end;

  /// Số ngày trong kỳ.
  int get dayCount => end.difference(start).inDays + 1;

  /// Các ngày trong kỳ theo thứ tự (dùng cho biểu đồ cột theo ngày).
  List<DateTime> get days => List.generate(dayCount, (index) => start.add(Duration(days: index)));

  /// Ngày lịch của [date] (theo năm/tháng/ngày đã lưu, không đổi múi giờ) có thuộc kỳ không.
  bool contains(DateTime date) {
    final day = _dateOnly(date);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  /// Khoảng ngày: `06/12/2026`, `30/11 – 06/12/2026`, `29/12/2025 – 04/01/2026`, `12/2026`.
  String get rangeLabel {
    switch (type) {
      case PeriodType.day:
        return '${_two(start.day)}/${_two(start.month)}/${start.year}';
      case PeriodType.week:
        final from = start.year == end.year
            ? '${_two(start.day)}/${_two(start.month)}'
            : '${_two(start.day)}/${_two(start.month)}/${start.year}';
        return '$from – ${_two(end.day)}/${_two(end.month)}/${end.year}';
      case PeriodType.month:
        return '${_two(start.month)}/${start.year}';
    }
  }

  /// Nhãn đầy đủ: `Ngày 06/12/2026`, `Tuần 30/11 – 06/12/2026`, `Tháng 12/2026`.
  String get label => '${type.label} $rangeLabel';

  @override
  bool operator ==(Object other) =>
      other is ExpensePeriod && other.type == type && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(type, start, end);

  @override
  String toString() => 'ExpensePeriod($label)';
}

/// Kết quả tổng hợp khoản chi trong một kỳ.
class ExpenseSummary {
  const ExpenseSummary({required this.period, required this.expenses, required this.total});

  final ExpensePeriod period;

  /// Các khoản chi thuộc kỳ, đã bỏ trùng theo id, giữ thứ tự đầu vào.
  final List<ExpenseEntry> expenses;

  /// Tổng số tiền (đồng).
  final double total;

  int get count => expenses.length;
  bool get isEmpty => expenses.isEmpty;
}

/// Tổng chi trong [period]: cộng `amount` của các khoản có ngày chi thuộc kỳ (tính cả ngày đầu và ngày cuối).
/// Khoản chi trùng id chỉ được tính một lần.
ExpenseSummary summarize(Iterable<ExpenseEntry> expenses, ExpensePeriod period) {
  final seenIds = <String>{};
  final inPeriod = <ExpenseEntry>[];
  var total = 0.0;
  for (final expense in expenses) {
    if (!seenIds.add(expense.id)) continue;
    if (!period.contains(expense.date)) continue;
    inPeriod.add(expense);
    total += expense.amount;
  }
  return ExpenseSummary(period: period, expenses: List.unmodifiable(inPeriod), total: total);
}
