import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/utils/currency.dart';
import 'package:frontend/core/utils/expense_period.dart';
import 'package:frontend/services/expense_service.dart';

ExpenseEntry _expense(String id, double amount, DateTime date, {String category = 'Ăn uống'}) => ExpenseEntry(
  id: id,
  amount: amount,
  category: category,
  categoryType: category,
  date: date,
  note: '',
);

/// Thời điểm theo giờ Việt Nam (UTC+7), biểu diễn bằng UTC để test không phụ thuộc múi giờ máy chạy test.
DateTime _vn(int year, int month, int day, [int hour = 12, int minute = 0]) =>
    DateTime.utc(year, month, day, hour, minute).subtract(const Duration(hours: 7));

void _expectRange(ExpensePeriod period, DateTime start, DateTime end) {
  expect(period.start, DateTime.utc(start.year, start.month, start.day), reason: 'start of $period');
  expect(period.end, DateTime.utc(end.year, end.month, end.day), reason: 'end of $period');
}

void main() {
  group('formatVnd', () {
    test('định dạng phân cách hàng nghìn bằng dấu chấm và ký hiệu ₫', () {
      expect(formatVnd(0), '0 ₫');
      expect(formatVnd(999), '999 ₫');
      expect(formatVnd(1000), '1.000 ₫');
      expect(formatVnd(1250000), '1.250.000 ₫');
      expect(formatVnd(1234567890), '1.234.567.890 ₫');
    });

    test('làm tròn về đồng, xử lý số âm và giá trị không hợp lệ', () {
      expect(formatVnd(1250000.4), '1.250.000 ₫');
      expect(formatVnd(999.5), '1.000 ₫');
      expect(formatVnd(-45000), '-45.000 ₫');
      expect(formatVnd(double.nan), '0 ₫');
      expect(formatVnd(double.infinity), '0 ₫');
    });
  });

  group('ExpensePeriod.current - kỳ ngày', () {
    test('là ngày hôm nay theo giờ Việt Nam', () {
      final period = ExpensePeriod.current(PeriodType.day, _vn(2026, 12, 6, 9));
      _expectRange(period, DateTime(2026, 12, 6), DateTime(2026, 12, 6));
      expect(period.dayCount, 1);
      expect(period.label, 'Ngày 06/12/2026');
    });

    test('17:30 UTC ngày 31/12/2026 đã là 00:30 ngày 01/01/2027 ở Việt Nam', () {
      final now = DateTime.utc(2026, 12, 31, 17, 30);
      _expectRange(ExpensePeriod.current(PeriodType.day, now), DateTime(2027, 1, 1), DateTime(2027, 1, 1));
      _expectRange(ExpensePeriod.current(PeriodType.month, now), DateTime(2027, 1, 1), DateTime(2027, 1, 31));
    });

    test('16:59 UTC ngày 31/12/2026 vẫn là 23:59 ngày 31/12/2026 ở Việt Nam', () {
      final now = DateTime.utc(2026, 12, 31, 16, 59);
      _expectRange(ExpensePeriod.current(PeriodType.day, now), DateTime(2026, 12, 31), DateTime(2026, 12, 31));
      _expectRange(ExpensePeriod.current(PeriodType.month, now), DateTime(2026, 12, 1), DateTime(2026, 12, 31));
    });
  });

  group('ExpensePeriod.current - kỳ tuần (bắt đầu thứ Hai)', () {
    test('hôm nay là thứ Hai: tuần bắt đầu từ hôm nay', () {
      final period = ExpensePeriod.current(PeriodType.week, _vn(2026, 11, 30, 0, 5)); // thứ Hai
      _expectRange(period, DateTime(2026, 11, 30), DateTime(2026, 12, 6));
    });

    test('hôm nay là Chủ nhật: tuần bắt đầu từ thứ Hai liền trước', () {
      final period = ExpensePeriod.current(PeriodType.week, _vn(2026, 12, 6, 23, 59)); // Chủ nhật
      _expectRange(period, DateTime(2026, 11, 30), DateTime(2026, 12, 6));
      expect(period.start.weekday, DateTime.monday);
      expect(period.end.weekday, DateTime.sunday);
      expect(period.dayCount, 7);
      expect(period.label, 'Tuần 30/11 – 06/12/2026');
    });

    test('tuần vắt qua hai tháng', () {
      final period = ExpensePeriod.current(PeriodType.week, _vn(2026, 12, 2)); // thứ Tư
      _expectRange(period, DateTime(2026, 11, 30), DateTime(2026, 12, 6));
    });

    test('tuần vắt qua năm mới: 29/12/2025 – 04/01/2026', () {
      for (final day in [_vn(2025, 12, 29), _vn(2025, 12, 31), _vn(2026, 1, 1), _vn(2026, 1, 4)]) {
        final period = ExpensePeriod.current(PeriodType.week, day);
        _expectRange(period, DateTime(2025, 12, 29), DateTime(2026, 1, 4));
        expect(period.rangeLabel, '29/12/2025 – 04/01/2026');
      }
    });

    test('days liệt kê đủ 7 ngày liên tiếp', () {
      final days = ExpensePeriod.current(PeriodType.week, _vn(2026, 1, 1)).days;
      expect(days, [
        for (final d in [29, 30, 31]) DateTime.utc(2025, 12, d),
        for (final d in [1, 2, 3, 4]) DateTime.utc(2026, 1, d),
      ]);
    });
  });

  group('ExpensePeriod.current - kỳ tháng', () {
    test('tháng 2/2028 (năm nhuận) có 29 ngày', () {
      final period = ExpensePeriod.current(PeriodType.month, _vn(2028, 2, 15));
      _expectRange(period, DateTime(2028, 2, 1), DateTime(2028, 2, 29));
      expect(period.dayCount, 29);
    });

    test('tháng 2/2026 có 28 ngày', () {
      final period = ExpensePeriod.current(PeriodType.month, _vn(2026, 2, 28));
      _expectRange(period, DateTime(2026, 2, 1), DateTime(2026, 2, 28));
      expect(period.dayCount, 28);
    });

    test('tháng 2/2100 không nhuận (chia hết cho 100, không chia hết cho 400)', () {
      expect(ExpensePeriod.current(PeriodType.month, _vn(2100, 2, 1)).dayCount, 28);
      expect(ExpensePeriod.current(PeriodType.month, _vn(2000, 2, 1)).dayCount, 29);
    });

    test('tháng 30 ngày và 31 ngày', () {
      _expectRange(ExpensePeriod.current(PeriodType.month, _vn(2026, 11, 30)), DateTime(2026, 11, 1), DateTime(2026, 11, 30));
      _expectRange(ExpensePeriod.current(PeriodType.month, _vn(2026, 12, 1)), DateTime(2026, 12, 1), DateTime(2026, 12, 31));
      expect(ExpensePeriod.current(PeriodType.month, _vn(2026, 12, 6)).label, 'Tháng 12/2026');
    });
  });

  group('summarize', () {
    final monthPeriod = ExpensePeriod.containing(PeriodType.month, DateTime(2026, 2, 1));

    test('tính khoản chi đúng ngày đầu và ngày cuối kỳ, bỏ ngày liền trước và liền sau', () {
      final summary = summarize([
        _expense('before', 1000, DateTime(2026, 1, 31)),
        _expense('first', 20000, DateTime(2026, 2, 1)),
        _expense('middle', 300000, DateTime(2026, 2, 14, 18, 45)),
        _expense('last', 4000000, DateTime(2026, 2, 28, 23, 59)),
        _expense('after', 50000000, DateTime(2026, 3, 1)),
      ], monthPeriod);

      expect(summary.total, 4320000);
      expect(summary.count, 3);
      expect(summary.expenses.map((e) => e.id), ['first', 'middle', 'last']);
      expect(formatVnd(summary.total), '4.320.000 ₫');
    });

    test('kỳ tuần: ranh giới thứ Hai và Chủ nhật', () {
      final week = ExpensePeriod.containing(PeriodType.week, DateTime(2026, 12, 6));
      final summary = summarize([
        _expense('sun-before', 1, DateTime(2026, 11, 29)),
        _expense('mon', 10, DateTime(2026, 11, 30)),
        _expense('sun', 100, DateTime(2026, 12, 6)),
        _expense('mon-after', 1000, DateTime(2026, 12, 7)),
      ], week);
      expect(summary.total, 110);
      expect(summary.count, 2);
    });

    test('kỳ ngày chỉ tính khoản chi cùng ngày lịch', () {
      final day = ExpensePeriod.containing(PeriodType.day, DateTime(2026, 12, 6));
      final summary = summarize([
        _expense('yesterday', 1, DateTime(2026, 12, 5, 23, 59)),
        _expense('today-0h', 10, DateTime(2026, 12, 6)),
        _expense('today-23h', 100, DateTime(2026, 12, 6, 23, 59)),
        _expense('tomorrow', 1000, DateTime(2026, 12, 7)),
      ], day);
      expect(summary.total, 110);
    });

    test('khoản chi trùng id chỉ được cộng một lần', () {
      final lunch = _expense('lunch', 45000, DateTime(2026, 2, 10));
      final summary = summarize([lunch, lunch, _expense('lunch', 45000, DateTime(2026, 2, 10))], monthPeriod);
      expect(summary.total, 45000);
      expect(summary.count, 1);
    });

    test('không có khoản chi trong kỳ: tổng 0', () {
      final summary = summarize([_expense('old', 1000, DateTime(2025, 2, 10))], monthPeriod);
      expect(summary.isEmpty, isTrue);
      expect(summary.total, 0);
      expect(formatVnd(summary.total), '0 ₫');
    });

    test('tổng các kỳ khớp nhau: ngày ⊂ tuần ⊂ tháng, không trùng không sót', () {
      final expenses = [
        for (var day = 1; day <= 31; day++) _expense('d$day', day * 1000.0, DateTime(2026, 12, day)),
      ];
      final dayTotals = [
        for (var day = 1; day <= 31; day++)
          summarize(expenses, ExpensePeriod.containing(PeriodType.day, DateTime(2026, 12, day))).total,
      ];
      final monthTotal = summarize(expenses, ExpensePeriod.containing(PeriodType.month, DateTime(2026, 12, 6))).total;
      expect(dayTotals.reduce((a, b) => a + b), monthTotal);
      expect(monthTotal, 496000); // 1000 * (1 + ... + 31)

      final weekTotal = summarize(expenses, ExpensePeriod.containing(PeriodType.week, DateTime(2026, 12, 6))).total;
      expect(weekTotal, 21000); // chỉ 1/12 → 6/12 thuộc tháng 12 (30/11 không có trong dữ liệu)
    });
  });
}
