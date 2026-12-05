import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/expense_service.dart';
import 'manual_expense_screen.dart';

class ExpenseHistoryScreen extends StatefulWidget {
  const ExpenseHistoryScreen({
    super.key,
    required this.expenses,
    required this.loading,
    required this.loadFailed,
    required this.onRefresh,
  });

  final List<ExpenseEntry> expenses;
  final bool loading;
  final bool loadFailed;
  final Future<void> Function() onRefresh;

  @override
  State<ExpenseHistoryScreen> createState() => _ExpenseHistoryScreenState();
}

class _ExpenseHistoryScreenState extends State<ExpenseHistoryScreen> {
  static const _primary = Color(0xFFBA3020);
  static const _ink = Color(0xFF302923);
  static const _muted = Color(0xFF93877E);
  static const _paper = Color(0xFFFFFDF9);
  static const _border = Color(0xFFEDE6DD);

  static const _categories = <(String, IconData, Color, Color)>[
    ('Ăn uống', Icons.restaurant_outlined, Color(0xFFFFF0DB), Color(0xFFAE5B20)),
    ('Đi lại', Icons.directions_bus_outlined, Color(0xFFE8F3F8), Color(0xFF326B88)),
    ('Mua sắm', Icons.shopping_bag_outlined, Color(0xFFF8EAF0), Color(0xFF9C4963)),
    ('Hóa đơn', Icons.receipt_long_outlined, Color(0xFFF0F1DF), Color(0xFF687331)),
    ('Giải trí', Icons.movie_outlined, Color(0xFFFCE9E5), Color(0xFFB84535)),
    ('Y tế', Icons.local_hospital_outlined, Color(0xFFE5F3EC), Color(0xFF34775A)),
    ('Giáo dục', Icons.menu_book_outlined, Color(0xFFE9EDF7), Color(0xFF4B628A)),
    ('Khác', Icons.more_horiz, Color(0xFFEFEEEB), Color(0xFF655F58)),
  ];

  final _searchController = TextEditingController();
  int _viewIndex = 0;
  String _selectedCategory = 'Tất cả';
  late DateTime _focusedMonth = DateUtils.dateOnly(DateTime.now());
  late DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _formatAmount(num amount) =>
      amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

  (IconData, Color, Color) _categoryStyle(String category) {
    for (final item in _categories) {
      if (item.$1 == category) return (item.$2, item.$3, item.$4);
    }
    return (Icons.more_horiz, const Color(0xFFEFEEEB), const Color(0xFF655F58));
  }

  List<ExpenseEntry> get _filteredExpenses {
    final query = _searchQuery.trim().toLowerCase();
    final result = widget.expenses.where((expense) {
      final categoryMatches = _selectedCategory == 'Tất cả' || expense.categoryType == _selectedCategory;
      final queryMatches =
          query.isEmpty ||
          expense.category.toLowerCase().contains(query) ||
          expense.note.toLowerCase().contains(query) ||
          _formatDate(expense.date).contains(query) ||
          _formatAmount(expense.amount).contains(query);
      final monthMatches = expense.date.year == _focusedMonth.year && expense.date.month == _focusedMonth.month;
      return categoryMatches && queryMatches && monthMatches;
    }).toList();
    result.sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          decoration: const BoxDecoration(
            color: Color(0xFFFFFAF5),
            border: Border(bottom: BorderSide(color: _border)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Giao dịch',
                style: TextStyle(fontFamily: AppFonts.body, fontSize: 20, fontWeight: FontWeight.bold, color: _ink),
              ),
              SizedBox(height: 3),
              Text(
                'LỊCH SỬ KHOẢN CHI',
                style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _muted),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            color: _primary,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              children: [
                _buildViewSelector(),
                const SizedBox(height: 10),
                if (_viewIndex == 0) ...[_buildMonthSelector(), const SizedBox(height: 9)],
                if (_viewIndex == 0) ...[_buildSearchField(), const SizedBox(height: 9)],
                _buildCategoryFilters(),
                const SizedBox(height: 14),
                if (widget.loading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator(color: _primary)),
                  )
                else if (widget.loadFailed)
                  _loadError()
                else if (widget.expenses.isEmpty)
                  _emptyState()
                else if (_filteredExpenses.isEmpty)
                  _noMatches()
                else if (_viewIndex == 0)
                  _buildExpenseList(_filteredExpenses)
                else
                  _buildCalendar(_filteredExpenses),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildViewSelector() => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: const Color(0xFFECE7DF), borderRadius: BorderRadius.circular(8)),
    child: Row(
      children: [
        _viewButton(0, Icons.format_list_bulleted, 'Danh sách'),
        _viewButton(1, Icons.calendar_month_outlined, 'Lịch'),
      ],
    ),
  );

  Widget _buildMonthSelector() => Row(
    children: [
      const Spacer(),
      InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: _pickMonth,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: _paper,
            border: Border.all(color: _border),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'THÁNG ${_focusedMonth.month.toString().padLeft(2, '0')}/${_focusedMonth.year}',
                style: const TextStyle(
                  fontFamily: AppFonts.mono,
                  fontSize: 9,
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 5),
              const Icon(Icons.calendar_today_outlined, size: 13, color: _muted),
            ],
          ),
        ),
      ),
    ],
  );

  Future<void> _pickMonth() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate.year == _focusedMonth.year && _selectedDate.month == _focusedMonth.month
          ? _selectedDate
          : DateTime(_focusedMonth.year, _focusedMonth.month, 1),
      firstDate: DateTime(2000),
      lastDate: DateUtils.dateOnly(DateTime.now()),
      helpText: 'Chọn tháng cần xem',
      cancelText: 'Hủy',
      confirmText: 'Chọn tháng',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _focusedMonth = DateTime(selected.year, selected.month, 1);
      _selectedDate = DateUtils.dateOnly(selected);
    });
  }

  Widget _viewButton(int index, IconData icon, String label) {
    final selected = _viewIndex == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => setState(() => _viewIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? _paper : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: selected ? _border : Colors.transparent),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: selected ? _primary : _muted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: selected ? _ink : _muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField() => TextField(
    controller: _searchController,
    onChanged: (value) => setState(() => _searchQuery = value),
    decoration: InputDecoration(
      hintText: 'Tìm khoản chi, danh mục, ghi chú...',
      hintStyle: const TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: _muted),
      prefixIcon: const Icon(Icons.search, size: 19, color: _muted),
      suffixIcon: _searchQuery.isEmpty
          ? const Icon(Icons.tune, size: 18, color: _muted)
          : IconButton(
              tooltip: 'Xóa tìm kiếm',
              onPressed: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
              icon: const Icon(Icons.close, size: 17),
            ),
      filled: true,
      fillColor: _paper,
      contentPadding: const EdgeInsets.symmetric(vertical: 9),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _primary),
      ),
    ),
    style: const TextStyle(fontFamily: AppFonts.body, fontSize: 12, color: _ink),
  );

  Widget _buildCategoryFilters() => SizedBox(
    height: 35,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        _categoryChip('Tất cả', Icons.apps, _primary, const Color(0xFFFCE9E5)),
        for (final category in _categories) _categoryChip(category.$1, category.$2, category.$4, category.$3),
      ],
    ),
  );

  Widget _categoryChip(String label, IconData icon, Color foreground, Color background) {
    final selected = _selectedCategory == label;
    final chipBackground = selected ? foreground : background;
    final chipForeground = selected ? Colors.white : foreground;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => setState(() => _selectedCategory = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: chipBackground,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: selected ? foreground : foreground.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              if (label == 'Tất cả')
                Text(
                  selected ? '[ TẤT CẢ ]' : 'TẤT CẢ',
                  style: TextStyle(
                    fontFamily: AppFonts.mono,
                    fontSize: 8,
                    color: chipForeground,
                    fontWeight: FontWeight.bold,
                  ),
                )
              else ...[
                Icon(icon, size: 12, color: chipForeground),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 9,
                    color: chipForeground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpenseList(List<ExpenseEntry> entries) {
    final grouped = <DateTime, List<ExpenseEntry>>{};
    for (final expense in entries) {
      final day = DateUtils.dateOnly(expense.date);
      grouped.putIfAbsent(day, () => []).add(expense);
    }
    return Column(
      children: [
        for (final entry in grouped.entries) ...[
          _dayHeader(entry.key, entry.value),
          const SizedBox(height: 7),
          _expenseCard(entry.value),
          const SizedBox(height: 15),
        ],
      ],
    );
  }

  Widget _buildCalendar(List<ExpenseEntry> entries) {
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final today = DateUtils.dateOnly(DateTime.now());
    final cells = <DateTime?>[
      ...List<DateTime?>.filled(firstDay.weekday - 1, null),
      for (var day = 1; day <= daysInMonth; day++) DateTime(_focusedMonth.year, _focusedMonth.month, day),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    final dayTotals = <DateTime, double>{};
    for (final expense in entries) {
      final day = DateUtils.dateOnly(expense.date);
      dayTotals.update(day, (total) => total + expense.amount, ifAbsent: () => expense.amount);
    }
    final selectedEntries = entries.where((expense) => _sameDay(expense.date, _selectedDate)).toList();
    final selectedTotal = selectedEntries.fold<double>(0, (total, expense) => total + expense.amount);
    final monthEntries =
        widget.expenses
            .where((expense) => expense.date.year == _focusedMonth.year && expense.date.month == _focusedMonth.month)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final monthTotal = monthEntries.fold<double>(0, (total, expense) => total + expense.amount);
    final categoryTotals = <String, double>{};
    for (final expense in monthEntries) {
      categoryTotals.update(expense.categoryType, (total) => total + expense.amount, ifAbsent: () => expense.amount);
    }
    final receiptCount = monthEntries.where((expense) => expense.receiptImageUrl?.isNotEmpty ?? false).length;
    final streak = _currentStreak(dayTotals, today);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: _paper,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _border),
            boxShadow: AppTheme.cardShadow,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _monthArrow(Icons.chevron_left, () => _changeMonth(-1)),
                  Expanded(
                    child: Center(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: _pickMonth,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF5F1),
                            border: Border.all(color: _primary.withValues(alpha: 0.45)),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.verified_outlined, size: 15, color: _primary),
                              const SizedBox(width: 6),
                              Text(
                                'Tháng ${_focusedMonth.month}, ${_focusedMonth.year}',
                                style: const TextStyle(
                                  fontFamily: AppFonts.mono,
                                  fontSize: 13,
                                  color: _primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _monthArrow(Icons.chevron_right, () => _changeMonth(1)),
                ],
              ),
              const SizedBox(height: 5),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF5F1),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: const Color(0xFFF2DED5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.local_fire_department, color: _primary, size: 15),
                    const SizedBox(width: 4),
                    const Text(
                      'Chuỗi ghi chép:',
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        fontSize: 9,
                        color: _ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$streak ngày liên tục',
                      style: const TextStyle(
                        fontFamily: AppFonts.mono,
                        fontSize: 9,
                        color: _primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFFEDE5D7), borderRadius: BorderRadius.circular(4)),
                      child: const Text(
                        'ĐANG GIỮ NHỊP',
                        style: TextStyle(
                          fontFamily: AppFonts.mono,
                          fontSize: 7,
                          color: _ink,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final weekday in const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'])
                    Expanded(
                      child: Center(
                        child: Text(
                          weekday,
                          style: TextStyle(
                            fontFamily: AppFonts.mono,
                            fontSize: 9,
                            color: weekday == 'CN' ? _primary : _muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              for (var start = 0; start < cells.length; start += 7)
                Row(
                  children: [
                    for (final date in cells.skip(start).take(7)) Expanded(child: _calendarDay(date, today, dayTotals)),
                  ],
                ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: _border),
              const SizedBox(height: 9),
              Row(
                children: [
                  _legendDot(const Color(0xFFF4A340), 'Chi nhiều'),
                  const SizedBox(width: 13),
                  _legendDot(_primary, 'Ngày đã ghi'),
                  const SizedBox(width: 13),
                  _legendDot(_muted.withValues(alpha: 0.45), 'Chưa phát sinh'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildMonthlySummary(monthEntries, monthTotal, receiptCount, categoryTotals),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _paper,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.receipt_long_outlined, size: 16, color: _ink),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _sameDay(_selectedDate, today)
                          ? 'HÔM NAY · ${_formatDate(_selectedDate)}'
                          : _formatDate(_selectedDate),
                      style: const TextStyle(
                        fontFamily: AppFonts.mono,
                        fontSize: 9,
                        color: _ink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    'Tổng: ${_formatAmount(selectedTotal)} đ',
                    style: const TextStyle(
                      fontFamily: AppFonts.mono,
                      fontSize: 9,
                      color: _primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (selectedEntries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      'Ngày này chưa có khoản chi phù hợp.',
                      style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: _muted),
                    ),
                  ),
                )
              else
                _expenseCard(selectedEntries),
            ],
          ),
        ),
      ],
    );
  }

  int _currentStreak(Map<DateTime, double> dayTotals, DateTime today) {
    var day = today;
    if (!dayTotals.containsKey(day)) day = today.subtract(const Duration(days: 1));
    var count = 0;
    while (dayTotals.containsKey(day)) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  Widget _monthArrow(IconData icon, VoidCallback onPressed) => SizedBox(
    width: 34,
    height: 34,
    child: IconButton(
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      icon: Icon(icon, size: 21, color: _ink),
    ),
  );

  Widget _buildMonthlySummary(
    List<ExpenseEntry> entries,
    double total,
    int receiptCount,
    Map<String, double> categoryTotals,
  ) {
    final sortedCategories = categoryTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _border),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined, size: 17, color: _ink),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'TỔNG THÁNG ${_focusedMonth.month}',
                  style: const TextStyle(
                    fontFamily: AppFonts.mono,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: _primary.withValues(alpha: 0.55)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'THỐNG KÊ',
                  style: TextStyle(
                    fontFamily: AppFonts.mono,
                    fontSize: 7,
                    color: _primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tổng chi phí',
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: _muted),
                ),
              ),
              Text(
                '${_formatAmount(total)} đ',
                style: const TextStyle(
                  fontFamily: AppFonts.mono,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Khoản chi ghi nhận',
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _muted),
                ),
              ),
              Text(
                '${entries.length} khoản',
                style: const TextStyle(
                  fontFamily: AppFonts.mono,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Có ảnh hóa đơn',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _muted),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$receiptCount ảnh',
                style: const TextStyle(
                  fontFamily: AppFonts.mono,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          const Divider(height: 1, color: _border),
          const SizedBox(height: 10),
          if (sortedCategories.isEmpty)
            const Text(
              'Tháng này chưa có khoản chi.',
              style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: _muted),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final category in sortedCategories) _monthlyCategoryChip(category.key, category.value)],
            ),
        ],
      ),
    );
  }

  Widget _monthlyCategoryChip(String category, double amount) {
    final style = _categoryStyle(category);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: style.$2,
        border: Border.all(color: style.$3.withValues(alpha: 0.24)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.$1, size: 11, color: style.$3),
          const SizedBox(width: 4),
          Text(
            '$category: ${_compactAmount(amount)}',
            style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: style.$3, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  String _compactAmount(double amount) {
    if (amount >= 1000000) {
      final value = amount / 1000000;
      return '${value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(1)}M';
    }
    if (amount >= 1000) {
      final value = amount / 1000;
      return '${value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(1)}k';
    }
    return '${amount.round()}đ';
  }

  void _changeMonth(int difference) {
    final nextMonth = DateTime(_focusedMonth.year, _focusedMonth.month + difference, 1);
    final currentMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
    if (nextMonth.isAfter(currentMonth)) return;
    setState(() {
      _focusedMonth = nextMonth;
      _selectedDate = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    });
  }

  Widget _calendarDay(DateTime? date, DateTime today, Map<DateTime, double> totals) {
    if (date == null) return const SizedBox(height: 39);
    final isToday = _sameDay(date, today);
    final selected = _sameDay(date, _selectedDate);
    final total = totals[date] ?? 0;
    final hasExpense = total > 0;
    final foreground = selected
        ? Colors.white
        : isToday || hasExpense
        ? _primary
        : _ink;
    final fill = selected
        ? _primary
        : isToday
        ? const Color(0xFFFFF3EE)
        : Colors.transparent;
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: () => setState(() => _selectedDate = date),
      child: Container(
        height: 44,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected || isToday
                ? _primary
                : hasExpense
                ? _primary.withValues(alpha: 0.55)
                : Colors.transparent,
            width: selected || isToday ? 1.3 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              date.day.toString(),
              style: TextStyle(
                fontFamily: AppFonts.mono,
                fontSize: 10,
                color: foreground,
                fontWeight: isToday || selected || hasExpense ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              hasExpense
                  ? _compactAmount(total)
                  : isToday
                  ? '•'
                  : '',
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(
                fontFamily: AppFonts.mono,
                fontSize: 6,
                color: selected
                    ? Colors.white
                    : isToday
                    ? _primary
                    : const Color(0xFFB77926),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(
        label,
        style: const TextStyle(fontFamily: AppFonts.body, fontSize: 8, color: _muted),
      ),
    ],
  );

  Widget _dayHeader(DateTime date, List<ExpenseEntry> dayExpenses) {
    final today = DateUtils.dateOnly(DateTime.now());
    final total = dayExpenses.fold<double>(0, (sum, expense) => sum + expense.amount);
    final heading = _sameDay(date, today)
        ? 'HÔM NAY  ·  ${_formatDate(date)}'
        : _sameDay(date, today.subtract(const Duration(days: 1)))
        ? 'HÔM QUA  ·  ${_formatDate(date)}'
        : _formatDate(date);
    return Row(
      children: [
        Expanded(
          child: Text(
            heading,
            style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _ink, fontWeight: FontWeight.bold),
          ),
        ),
        Text(
          'Tổng: ${_formatAmount(total)} đ',
          style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _muted),
        ),
      ],
    );
  }

  Widget _expenseCard(List<ExpenseEntry> entries) => Container(
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _border),
      boxShadow: AppTheme.cardShadow,
    ),
    child: Column(
      children: [
        for (var index = 0; index < entries.length; index++) ...[
          _expenseTile(entries[index]),
          if (index < entries.length - 1) const Divider(height: 1, color: _border),
        ],
      ],
    ),
  );

  Widget _expenseTile(ExpenseEntry expense) {
    final style = _categoryStyle(expense.categoryType);
    final imageUrl = expense.receiptImageUrl;
    return ListTile(
      onTap: () async {
        final updated = await Navigator.of(context)
            .push<bool>(MaterialPageRoute(builder: (_) => ExpenseDetailScreen(expense: expense)));
        if (updated == true && mounted) {
          await widget.onRefresh();
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Đã cập nhật khoản chi thành công.')));
          }
        }
      },
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: style.$2,
        child: Icon(style.$1, color: style.$3, size: 17),
      ),
      title: Text(
        expense.category,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontFamily: AppFonts.body, fontSize: 12, fontWeight: FontWeight.w600, color: _ink),
      ),
      subtitle: Text(
        expense.note.trim().isEmpty ? 'Không có ghi chú' : expense.note.trim(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _muted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (imageUrl case final url? when url.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.network(
                url,
                width: 31,
                height: 31,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.broken_image_outlined, size: 18, color: _muted),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            '${_formatAmount(expense.amount)} đ',
            style: const TextStyle(
              fontFamily: AppFonts.mono,
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: _primary,
            ),
          ),
          const SizedBox(width: 2),
          const Icon(Icons.chevron_right, size: 16, color: _muted),
        ],
      ),
    );
  }

  Widget _emptyState() =>
      _messageCard(Icons.receipt_long_outlined, 'Chưa có khoản chi nào', 'Các khoản chi đã lưu sẽ xuất hiện tại đây.');

  Widget _noMatches() => _messageCard(
    Icons.search_off_outlined,
    'Không tìm thấy khoản chi phù hợp',
    'Thử đổi từ khóa hoặc chọn danh mục khác.',
    action: TextButton(
      onPressed: () {
        _searchController.clear();
        setState(() {
          _searchQuery = '';
          _selectedCategory = 'Tất cả';
        });
      },
      child: const Text('Đặt lại bộ lọc'),
    ),
  );

  Widget _loadError() => _messageCard(
    Icons.cloud_off_outlined,
    'Không tải được giao dịch',
    'Kiểm tra kết nối rồi thử lại.',
    action: TextButton(onPressed: widget.onRefresh, child: const Text('Thử lại')),
  );

  Widget _messageCard(IconData icon, String title, String subtitle, {Widget? action}) => Container(
    margin: const EdgeInsets.only(top: 16),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _border),
    ),
    child: Column(
      children: [
        Icon(icon, size: 38, color: _muted),
        const SizedBox(height: 11),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 14, fontWeight: FontWeight.w600, color: _ink),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: _muted),
        ),
        ?action,
      ],
    ),
  );
}

class ExpenseDetailScreen extends StatelessWidget {
  const ExpenseDetailScreen({super.key, required this.expense});

  final ExpenseEntry expense;

  static const _red = Color(0xFFBA3A2A);
  static const _ink = Color(0xFF302923);
  static const _muted = Color(0xFF8E837A);
  static const _line = Color(0xFFE8E1D8);

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _formatTime(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  String _formatAmount(num amount) =>
      amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

  (IconData, Color, Color) _categoryStyle(String category) => switch (category) {
    'Ăn uống' => (Icons.restaurant_outlined, const Color(0xFFFFF0DB), const Color(0xFFAE5B20)),
    'Đi lại' => (Icons.directions_bus_outlined, const Color(0xFFE8F3F8), const Color(0xFF326B88)),
    'Mua sắm' => (Icons.shopping_bag_outlined, const Color(0xFFF8EAF0), const Color(0xFF9C4963)),
    'Hóa đơn' => (Icons.receipt_long_outlined, const Color(0xFFF0F1DF), const Color(0xFF687331)),
    'Giải trí' => (Icons.movie_outlined, const Color(0xFFFCE9E5), const Color(0xFFB84535)),
    'Y tế' => (Icons.local_hospital_outlined, const Color(0xFFE5F3EC), const Color(0xFF34775A)),
    'Giáo dục' => (Icons.menu_book_outlined, const Color(0xFFE9EDF7), const Color(0xFF4B628A)),
    _ => (Icons.more_horiz, const Color(0xFFEFEEEB), const Color(0xFF655F58)),
  };

  String get _shortId => expense.id.length > 8 ? expense.id.substring(0, 8).toUpperCase() : expense.id.toUpperCase();

  Future<void> _editExpense(BuildContext context) async {
    final updated = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ManualExpenseScreen(expense: expense)));
    if (updated == true && context.mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = expense.receiptImageUrl;
    final category = _categoryStyle(expense.categoryType);
    return Scaffold(
      backgroundColor: const Color(0xFFF8F5EF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F5EF),
        centerTitle: true,
        title: Column(
          children: [
            const Text(
              'PHIẾU CHI TIẾT',
              style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _muted),
            ),
            Text(
              '#EXP-$_shortId',
              style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 12, color: _ink, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          onPressed: () => _editExpense(context),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Sửa phiếu chi'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFFFDF9),
            foregroundColor: _ink,
            side: const BorderSide(color: Color(0xFFE8E1D8)),
            elevation: 0,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFDF9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE8E1D8)),
              boxShadow: AppTheme.cardShadow,
            ),
            child: Column(
              children: [
                _receiptImage(imageUrl),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _badge(category.$2, category.$3, category.$1, expense.categoryType),
                    const Spacer(),
                    _badge(const Color(0xFFEAF2E9), const Color(0xFF547A5F), Icons.check_circle_outline, 'ĐÃ GHI NHẬN'),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'TỔNG TIỀN KHOẢN CHI',
                  style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _muted, letterSpacing: 1),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_formatAmount(expense.amount)}₫',
                  style: const TextStyle(
                    fontFamily: AppFonts.mono,
                    fontSize: 29,
                    fontWeight: FontWeight.bold,
                    color: _red,
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: _line),
                _detailRow(
                  Icons.storefront_outlined,
                  'Địa điểm / Món',
                  expense.location?.isNotEmpty == true ? expense.location! : 'Chưa cập nhật',
                ),
                _detailRow(
                  Icons.access_time,
                  'Thời gian',
                  expense.createdAt == null
                      ? _formatDate(expense.date)
                      : '${_formatTime(expense.createdAt!)} · ${_formatDate(expense.date)}',
                ),
                _detailRow(
                  Icons.payments_outlined,
                  'Thanh toán',
                  expense.paymentMethod?.isNotEmpty == true ? expense.paymentMethod! : 'Chưa cập nhật',
                ),
                _detailRow(
                  Icons.notes_outlined,
                  'Ghi chú',
                  expense.note.trim().isEmpty ? 'Chưa có ghi chú' : expense.note.trim(),
                ),
                _detailRow(Icons.people_outline, 'Phân bổ', 'Chi tiêu cá nhân'),
                const SizedBox(height: 10),
                _perforatedDivider(),
                const SizedBox(height: 10),
                _buildBarcode(),
                const SizedBox(height: 5),
                Text(
                  'VN · EXPENSESNAP · $_shortId',
                  style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _receiptImage(String? imageUrl) => ClipRRect(
    borderRadius: BorderRadius.circular(5),
    child: SizedBox(
      width: double.infinity,
      height: 205,
      child: imageUrl != null && imageUrl.isNotEmpty
          ? Image.network(
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => _imagePlaceholder('Không tải được ảnh hóa đơn'),
            )
          : _imagePlaceholder('Chưa có ảnh hóa đơn'),
    ),
  );

  Widget _imagePlaceholder(String label) => Container(
    color: const Color(0xFFF2EDE5),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.receipt_long_outlined, size: 42, color: _muted),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: _muted),
        ),
      ],
    ),
  );

  Widget _badge(Color background, Color foreground, IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: foreground.withValues(alpha: 0.35)),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: foreground),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: foreground, fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );

  Widget _detailRow(IconData icon, String label, String value) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 15, color: _muted),
            const SizedBox(width: 8),
            SizedBox(
              width: 96,
              child: Text(
                label,
                style: const TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: _muted),
              ),
            ),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 11,
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
      const Divider(height: 1, color: _line),
    ],
  );

  Widget _perforatedDivider() => Row(
    children: [
      for (var i = 0; i < 36; i++)
        Expanded(
          child: Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            color: i.isEven ? _muted.withValues(alpha: 0.65) : Colors.transparent,
          ),
        ),
    ],
  );

  Widget _buildBarcode() => SizedBox(
    height: 44,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (var i = 0; i < 42; i++)
          Container(
            width: i % 5 == 0 ? 2 : 1,
            height: i % 3 == 0 ? 35 : 27,
            color: _ink.withValues(alpha: i % 7 == 0 ? 0.38 : 0.62),
          ),
      ],
    ),
  );
}
