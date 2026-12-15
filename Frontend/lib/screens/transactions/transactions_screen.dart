import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/expense_service.dart';
import '../../widgets/receipt_image.dart';
import '../home/expense_receipt_screen.dart';
import 'daily_expenses_screen.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({
    super.key,
    required this.onBack,
    required this.onProfile,
    required this.onCapture,
    this.onExpensesChanged,
  });

  final VoidCallback onBack;
  final VoidCallback onProfile;
  final VoidCallback onCapture;
  final Future<void> Function()? onExpensesChanged;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  static const Color red = Color(0xFFBA3020);
  static const Color ink = Color(0xFF302923);
  static const Color muted = Color(0xFF93877E);
  static const Color paper = Color(0xFFFFFDF9);
  static const Color canvas = Color(0xFFF8F5EF);
  static const Color border = Color(0xFFEDE6DD);
  static const List<String> categories = [
    '\u0102n u\u1ed1ng',
    '\u0110i l\u1ea1i',
    'Mua s\u1eafm',
    'H\u00f3a \u0111\u01a1n',
    'Gi\u1ea3i tr\u00ed',
    'Y t\u1ebf',
    'Gi\u00e1o d\u1ee5c',
    'Kh\u00e1c',
  ];
  static const Map<String, Color> _categoryTints = {
    'ĂN UỐNG': Color(0xFFF7EBCB),
    'ĐI CHUYỂN': Color(0xFFE2EDF2),
    'MUA SẮM': Color(0xFFEAE4E0),
    'HÓA ĐƠN': Color(0xFFE2EEE7),
    'GIẢI TRÍ': Color(0xFFECE5F0),
    'KHÁC': Color(0xFFF0E9DE),
  };
  static const Map<String, Color> _categoryInks = {
    'ĂN UỐNG': Color(0xFF8E6618),
    'ĐI CHUYỂN': Color(0xFF365C70),
    'MUA SẮM': Color(0xFF665950),
    'HÓA ĐƠN': Color(0xFF386A51),
    'GIẢI TRÍ': Color(0xFF68517B),
    'KHÁC': Color(0xFF806743),
  };

  final Set<String> _selectedCategories = {};
  final ExpenseService _expenseService = ExpenseService();
  List<ExpenseEntry> _expenses = [];
  bool _loadingExpenses = true;
  String? _loadError;
  DateTime _selectedMonth = DateTime.now();
  String _query = '';
  bool _isCalendarView = false;

  @override
  void initState() {
    super.initState();
    _loadExpenses();
  }

  Future<void> _loadExpenses() async {
    try {
      final expenses = await _expenseService.listExpenses();
      if (!mounted) return;
      setState(() {
        _expenses = expenses;
        _loadingExpenses = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingExpenses = false;
        _loadError = error.toString();
      });
    }
  }

  List<ExpenseEntry> get _monthExpenses => _expenses
      .where((expense) => expense.date.year == _selectedMonth.year && expense.date.month == _selectedMonth.month)
      .toList();

  static final _searchReplacements = <RegExp, String>{
    RegExp('[àáảãạăằắẳẵặâầấẩẫậ]'): 'a',
    RegExp('[èéẻẽẹêềếểễệ]'): 'e',
    RegExp('[ìíỉĩị]'): 'i',
    RegExp('[òóỏõọôồốổỗộơờớởỡợ]'): 'o',
    RegExp('[ùúủũụưừứửữự]'): 'u',
    RegExp('[ỳýỷỹỵ]'): 'y',
    RegExp('đ'): 'd',
    RegExp(r'[\u0300-\u036f]'): '',
    RegExp(r'\s+'): ' ',
  };

  static String _normalizeSearch(String value) {
    var text = value.toLowerCase();
    for (final entry in _searchReplacements.entries) {
      text = text.replaceAll(entry.key, entry.value);
    }
    return text.trim();
  }

  List<ExpenseEntry> get _visibleExpenses {
    final query = _normalizeSearch(_query);
    return _monthExpenses.where((expense) {
      if (_selectedCategories.isNotEmpty && !_selectedCategories.contains(expense.categoryType)) return false;
      if (query.isEmpty) return true;
      final searchable = _normalizeSearch(
        '${expense.category} ${expense.categoryType} ${expense.location ?? ''} ${expense.note}',
      );
      return searchable.contains(query);
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
  }

  double get _monthTotal => _monthExpenses.fold(0, (sum, expense) => sum + expense.amount);

  double get _todayTotal {
    final today = DateTime.now();
    return _monthExpenses
        .where((expense) => _isSameDay(expense.date, today))
        .fold(0, (sum, expense) => sum + expense.amount);
  }

  @override
  Widget build(BuildContext context) {
    final hasFilters = _selectedCategories.isNotEmpty || _query.trim().isNotEmpty;
    final month = '${_selectedMonth.month.toString().padLeft(2, '0')}/${_selectedMonth.year}';

    return SafeArea(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _buildHeader(),
          if (_isCalendarView)
            _buildCalendarContent()
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: _viewToggle()),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: _chooseMonth,
                        icon: const Icon(Icons.calendar_today_outlined, size: 12),
                        label: Text(
                          'THÁNG $month',
                          style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ink,
                          backgroundColor: paper,
                          side: const BorderSide(color: Color(0xFFDCD5CC)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                          minimumSize: const Size(0, 34),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Color(0xFFCFC6BA))),
                    ),
                    child: Row(
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(left: 2),
                          child: Icon(Icons.search, size: 19, color: Color(0xFF6E675F)),
                        ),
                        Expanded(
                          child: TextField(
                            onChanged: (value) => setState(() => _query = value),
                            style: const TextStyle(fontFamily: AppFonts.body, fontSize: 12, color: ink),
                            decoration: const InputDecoration(
                              hintText: 'Tìm khoản chi, địa điểm, ghi chú...',
                              hintStyle: TextStyle(
                                fontFamily: AppFonts.body,
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                                color: Color(0xFF756E66),
                              ),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                              isDense: true,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _showCategoryFilter,
                          icon: const Icon(Icons.tune, size: 17, color: Color(0xFF6E675F)),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          constraints: const BoxConstraints(minWidth: 30, minHeight: 36),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      children: [
                        _categoryChip('TẤT CẢ', _selectedCategories.isEmpty, () => setState(_selectedCategories.clear)),
                        ...categories.map(
                          (category) => Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: _categoryChip(
                              _categoryLabel(category),
                              _selectedCategories.contains(category),
                              () => _toggleCategory(category),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: paper,
                      border: Border.all(color: border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'HÔM NAY',
                            style: TextStyle(
                              fontFamily: AppFonts.mono,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: ink,
                            ),
                          ),
                        ),
                        Text(
                          'Tổng: ${_formatVnd(_todayTotal)} đ',
                          style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_loadingExpenses)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_loadError != null)
                    _loadFailure()
                  else if (_visibleExpenses.isEmpty)
                    _emptyState(hasFilters)
                  else
                    ..._visibleExpenses.map(_expenseTile),
                  if (_selectedCategories.isNotEmpty)
                    Center(
                      child: TextButton.icon(
                        onPressed: () => setState(_selectedCategories.clear),
                        icon: const Icon(Icons.clear, size: 15),
                        label: const Text('Bỏ lọc danh mục'),
                        style: TextButton.styleFrom(
                          foregroundColor: red,
                          textStyle: const TextStyle(fontFamily: AppFonts.body, fontSize: 11),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() => _isCalendarView
      ? _buildCalendarHeader()
      : Container(
          padding: const EdgeInsets.fromLTRB(14, 5, 14, 6),
          decoration: const BoxDecoration(
            color: Color(0xFFFFFAF5),
            border: Border(bottom: BorderSide(color: border)),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back, size: 20, color: ink),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              ),
              const Expanded(
                child: Column(
                  children: [
                    Text(
                      'Giao dịch',
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: ink,
                      ),
                    ),
                    Text(
                      'SỔ HÓA ĐƠN',
                      style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: widget.onProfile,
                icon: const Icon(Icons.account_circle_outlined, size: 22, color: ink),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              ),
            ],
          ),
        );

  Widget _viewToggle() => Container(
    height: 36,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: const Color(0xFFF1ECE5),
      border: Border.all(color: const Color(0xFFDED7CE)),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      children: [
        _segment('Danh sách', !_isCalendarView, () => setState(() => _isCalendarView = false)),
        _segment('Lịch', _isCalendarView, _openCalendar),
      ],
    ),
  );

  Widget _buildCalendarHeader() => Container(
    padding: const EdgeInsets.fromLTRB(16, 7, 16, 8),
    decoration: const BoxDecoration(
      color: Color(0xFFFFFAF5),
      border: Border(bottom: BorderSide(color: border)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SỔ HÓA ĐƠN',
                style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: muted),
              ),
              const SizedBox(height: 2),
              const Text(
                'Giao dịch',
                style: TextStyle(fontFamily: AppFonts.body, fontSize: 17, fontWeight: FontWeight.bold, color: ink),
              ),
            ],
          ),
        ),
        SizedBox(width: 166, child: _viewToggle()),
      ],
    ),
  );

  Widget _buildCalendarContent() {
    final firstWeekday = DateTime(_selectedMonth.year, _selectedMonth.month, 1).weekday;
    final dayCount = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
    final cellCount = ((firstWeekday - 1 + dayCount + 6) ~/ 7) * 7;
    final monthName = 'Tháng ${_selectedMonth.month}, ${_selectedMonth.year}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            decoration: BoxDecoration(
              color: paper,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F0E6),
                    border: Border.all(color: const Color(0xFFE3DCCE)),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    'THÁNG ${_selectedMonth.month.toString().padLeft(2, '0')} · ${_selectedMonth.year}',
                    style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: muted),
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    IconButton(
                      onPressed: _previousMonth,
                      icon: const Icon(Icons.chevron_left, color: muted, size: 20),
                      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                      padding: EdgeInsets.zero,
                    ),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _chooseMonth,
                        icon: const Icon(Icons.local_fire_department_outlined, size: 15),
                        label: Text(
                          monthName,
                          style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: red,
                          backgroundColor: const Color(0xFFFFF8F5),
                          side: const BorderSide(color: Color(0xFFE7A69C)),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _nextMonth,
                      icon: const Icon(Icons.chevron_right, color: muted, size: 20),
                      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                _buildReceiptStatus(),
                const SizedBox(height: 10),
                _buildWeekdayLabels(),
                const SizedBox(height: 5),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: cellCount,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    crossAxisSpacing: 5,
                    mainAxisSpacing: 5,
                    childAspectRatio: 0.95,
                  ),
                  itemBuilder: (context, index) {
                    final day = index - (firstWeekday - 1) + 1;
                    if (day < 1 || day > dayCount) return const SizedBox.shrink();
                    return _buildDayCell(day);
                  },
                ),
                const SizedBox(height: 10),
                _buildCalendarLegend(),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _buildMonthSummary(),
          const SizedBox(height: 9),
          SizedBox(
            height: 42,
            child: FilledButton.icon(
              onPressed: widget.onCapture,
              icon: const Icon(Icons.camera_alt_outlined, size: 16),
              label: const Text(
                'Chụp hóa đơn',
                style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, fontWeight: FontWeight.w600),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: red,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayLabels() {
    const weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    return Row(
      children: weekdays
          .map(
            (day) => Expanded(
              child: Center(
                child: Text(
                  day,
                  style: TextStyle(
                    fontFamily: AppFonts.mono,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: day == 'CN' ? red : muted,
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildReceiptStatus() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
    decoration: BoxDecoration(color: const Color(0xFFF8F2EA), borderRadius: BorderRadius.circular(6)),
    child: Row(
      children: [
        const Icon(Icons.calendar_month_outlined, size: 14, color: muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            _loadingExpenses
                ? 'Đang tải khoản chi...'
                : _loadError != null
                ? 'Không tải được dữ liệu khoản chi.'
                : _monthExpenses.isEmpty
                ? 'Chưa có dữ liệu chi tiêu trong tháng này.'
                : '${_monthExpenses.length} khoản chi trong tháng · ${_formatVnd(_monthTotal)} đ',
            style: const TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: muted),
          ),
        ),
        if (_loadError != null)
          IconButton(
            onPressed: _loadExpenses,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.refresh, size: 16, color: red),
          ),
      ],
    ),
  );

  String? _latestReceiptUrl(List<ExpenseEntry> expenses) {
    DateTime? latest;
    String? url;
    for (final expense in expenses) {
      final image = expense.receiptImageUrl?.trim();
      if (image == null || image.isEmpty) continue;
      final addedAt = expense.receiptImageAddedAt ?? expense.createdAt ?? expense.date;
      if (latest == null || addedAt.isAfter(latest)) {
        latest = addedAt;
        url = image;
      }
    }
    return url;
  }

  Widget _buildDayCell(int day) {
    final date = DateTime(_selectedMonth.year, _selectedMonth.month, day);
    final dayExpenses = _monthExpenses.where((expense) => _isSameDay(expense.date, date)).toList();
    final total = dayExpenses.fold<double>(0, (sum, expense) => sum + expense.amount);
    final hasExpenses = dayExpenses.isNotEmpty;
    final imageUrl = _latestReceiptUrl(dayExpenses);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openDay(date, dayExpenses),
        borderRadius: BorderRadius.circular(5),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: hasExpenses ? const Color(0xFFFFF0DB) : const Color(0xFFFFFDF9),
            border: Border.all(color: hasExpenses ? const Color(0xFFE5A239) : const Color(0xFFEDE7DF)),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imageUrl != null)
                ReceiptImage(
                  key: ValueKey(imageUrl),
                  imageUrl: imageUrl,
                  cacheWidth: 192,
                  errorBuilder: (_) => const SizedBox.shrink(),
                ),
              Padding(
                padding: const EdgeInsets.all(2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _dayLabel('$day', imageUrl != null),
                    if (hasExpenses)
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _dayLabel(_compactVnd(total), imageUrl != null, amount: true),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayLabel(String text, bool hasImage, {bool amount = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
    decoration: BoxDecoration(
      color: hasImage ? const Color(0xF2FFFDF9) : null,
      borderRadius: BorderRadius.circular(3),
    ),
    child: Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontFamily: AppFonts.mono,
        fontSize: amount ? 7 : 8,
        fontWeight: amount || hasImage ? FontWeight.bold : FontWeight.normal,
        color: amount ? red : (hasImage ? ink : muted),
      ),
    ),
  );

  Future<void> _openDay(DateTime date, List<ExpenseEntry> expenses) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => DailyExpensesScreen(date: date, expenses: expenses, onCapture: widget.onCapture),
    ),
  );

  void _openCalendar() {
    setState(() => _isCalendarView = true);
  }

  Widget _buildCalendarLegend() => const Padding(
    padding: EdgeInsets.only(top: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _LegendItem(color: Color(0xFFE5A239), label: 'Chi tiêu'),
        _LegendItem(color: red, label: 'Chuỗi streak'),
        _LegendItem(color: Color(0xFFC4BDB4), label: 'Không phát sinh'),
      ],
    ),
  );

  Widget _buildMonthSummary() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: paper,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.receipt_long_outlined, size: 14, color: ink),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'TỔNG THÁNG ${_selectedMonth.month.toString().padLeft(2, '0')}',
                style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, fontWeight: FontWeight.bold, color: ink),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F2EA),
                border: Border.all(color: const Color(0xFFE8D8C6)),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _loadingExpenses
                    ? 'ĐANG TẢI'
                    : _monthExpenses.isEmpty
                    ? 'CHƯA CÓ DỮ LIỆU'
                    : '${_monthExpenses.length} KHOẢN CHI',
                style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 7, color: muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Tổng chi',
                style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: muted),
              ),
            ),
            Text(
              _loadingExpenses ? '-- đ' : '${_formatVnd(_monthTotal)} đ',
              style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 14, fontWeight: FontWeight.bold, color: red),
            ),
          ],
        ),
        const Divider(height: 14, color: border),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Hóa đơn ghi nhận',
                style: TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: muted),
              ),
            ),
            Text(
              '${_monthExpenses.where((expense) => expense.receiptImageUrl?.isNotEmpty == true).length} hóa đơn',
              style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, fontWeight: FontWeight.bold, color: ink),
            ),
          ],
        ),
      ],
    ),
  );

  void _previousMonth() => setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1));

  void _nextMonth() => setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1));

  String _categoryLabel(String category) => category == 'Di chuyển' ? 'ĐI CHUYỂN' : category.toUpperCase();

  Widget _segment(String label, bool selected, VoidCallback onTap) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? paper : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          boxShadow: selected ? const [BoxShadow(color: Color(0x14000000), blurRadius: 2, offset: Offset(0, 1))] : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppFonts.body,
            fontSize: 10,
            color: selected ? red : muted,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    ),
  );

  Widget _categoryChip(String label, bool selected, VoidCallback onTap) {
    final allChip = label == 'TẤT CẢ';
    final fill = allChip ? (selected ? red : paper) : (_categoryTints[label] ?? paper);
    final textColor = allChip ? (selected ? Colors.white : muted) : (_categoryInks[label] ?? muted);
    final stroke = allChip ? (selected ? red : border) : (_categoryInks[label] ?? border);
    final angle = switch (label) {
      'TẤT CẢ' => -0.07,
      'ĂN UỐNG' => 0.03,
      'ĐI CHUYỂN' => -0.025,
      'MUA SẮM' => 0.035,
      'HÓA ĐƠN' => -0.03,
      'GIẢI TRÍ' => 0.025,
      _ => -0.02,
    };
    return Transform.rotate(
      angle: angle,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 104,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(
              color: stroke.withValues(alpha: selected || allChip ? 1 : 0.55),
              width: selected ? 1.2 : 0.8,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            allChip ? '[ TẤT CẢ ]' : '• $label',
            style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, fontWeight: FontWeight.bold, color: textColor),
          ),
        ),
      ),
    );
  }

  Widget _loadFailure() => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: paper,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      children: [
        const Icon(Icons.cloud_off_outlined, color: muted, size: 28),
        const SizedBox(height: 8),
        const Text(
          'Không tải được khoản chi',
          style: TextStyle(fontFamily: AppFonts.body, fontSize: 12, color: ink),
        ),
        TextButton.icon(
          onPressed: _loadExpenses,
          icon: const Icon(Icons.refresh, size: 15),
          label: const Text('Thử lại'),
        ),
      ],
    ),
  );

  Future<bool> _confirmAndDeleteExpense(ExpenseEntry expense) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa khoản chi?'),
        content: Text(
          'Khoản chi "${expense.location?.trim().isNotEmpty == true ? expense.location : expense.category}" sẽ bị xóa.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa', style: TextStyle(color: red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return false;

    try {
      await _expenseService.deleteExpense(expense);
      await widget.onExpensesChanged?.call();
      if (mounted) setState(() => _expenses.removeWhere((item) => item.id == expense.id));
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không thể xóa khoản chi: $error')));
      }
      return false;
    }
  }

  (IconData, Color, Color) _categoryStyle(ExpenseEntry expense) {
    final category = expense.categoryType.toLowerCase();
    final details = '${expense.category} ${expense.note}'.toLowerCase();
    if (details.contains('điện') || details.contains('electric')) {
      return (Icons.bolt_outlined, const Color(0xFFFFF1D6), const Color(0xFFB57916));
    }
    if (category.contains('mua')) {
      return (Icons.shopping_bag_outlined, const Color(0xFFFFF1F0), const Color(0xFFD65A4A));
    }
    if (category.contains('đi lại') || category.contains('di chuyển')) {
      return (Icons.directions_bus_outlined, const Color(0xFFF0EEEA), const Color(0xFF6E675F));
    }
    if (category.contains('hóa đơn') || category.contains('hoa don')) {
      return (Icons.receipt_long_outlined, const Color(0xFFE2EEE7), const Color(0xFF386A51));
    }
    if (category.contains('giải trí') || category.contains('giai tri')) {
      return (Icons.movie_outlined, const Color(0xFFFCE9E5), const Color(0xFFB84535));
    }
    if (category.contains('y tế') || category.contains('y te')) {
      return (Icons.local_hospital_outlined, const Color(0xFFE5F3EC), const Color(0xFF34775A));
    }
    if (category.contains('giáo dục') || category.contains('giao duc')) {
      return (Icons.menu_book_outlined, const Color(0xFFE9EDF7), const Color(0xFF4B628A));
    }
    if (category.contains('ăn uống') || category.contains('an uong')) {
      return (Icons.restaurant_outlined, const Color(0xFFFFF0DB), const Color(0xFFAE5B20));
    }
    return (Icons.more_horiz, const Color(0xFFF0EEEA), const Color(0xFF6E675F));
  }

  Widget _expenseTile(ExpenseEntry expense) {
    final date = expense.date;
    final title = expense.location?.trim().isNotEmpty == true ? expense.location!.trim() : expense.category;
    final subtitle = [
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
      if (expense.note.trim().isNotEmpty) expense.note.trim(),
    ].join(' · ');
    final categoryStyle = _categoryStyle(expense);
    final categoryFill = categoryStyle.$2;
    final categoryColor = categoryStyle.$3;

    return Dismissible(
      key: ValueKey(expense.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmAndDeleteExpense(expense),
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.only(right: 18),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(color: red, borderRadius: BorderRadius.circular(8)),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: InkWell(
        onTap: () async {
          final updated = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => ExpenseReceiptScreen(expense: expense)),
          );
          if (updated == true) {
            await widget.onExpensesChanged?.call();
            if (mounted) await _loadExpenses();
          }
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: paper,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 88,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Transform.rotate(
                    angle: -0.035,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                      decoration: BoxDecoration(
                        color: categoryFill,
                        border: Border.all(color: categoryColor, width: 1.4),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(categoryStyle.$1, size: 11, color: categoryColor),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              _categoryLabel(expense.categoryType),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppFonts.body,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.4,
                                color: categoryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: AppFonts.body, fontSize: 8, color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '- ${_formatVnd(expense.amount)} đ',
              style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, fontWeight: FontWeight.bold, color: red),
            ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isSameDay(DateTime first, DateTime second) =>
      first.year == second.year && first.month == second.month && first.day == second.day;

  String _formatVnd(num amount) =>
      amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

  String _compactVnd(num amount) {
    if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(amount % 1000000 == 0 ? 0 : 1)}tr';
    if (amount >= 1000) return '${(amount / 1000).round()}k';
    return amount.round().toString();
  }

  Widget _emptyState(bool hasFilters) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 32, 20, 28),
    decoration: BoxDecoration(
      color: paper,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(color: canvas, shape: BoxShape.circle),
          child: const Icon(Icons.receipt_long_outlined, color: muted, size: 23),
        ),
        const SizedBox(height: 12),
        const Text(
          'Không tìm thấy khoản chi phù hợp',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: AppFonts.body, fontSize: 13, fontWeight: FontWeight.w600, color: ink),
        ),
        const SizedBox(height: 6),
        Text(
          hasFilters
              ? 'Khi có dữ liệu, các khoản chi khớp với danh mục đã chọn sẽ hiển thị tại đây.'
              : 'Hãy kiểm tra bộ lọc hoặc thêm khoản chi để bắt đầu theo dõi.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 10, height: 1.5, color: muted),
        ),
        if (_selectedCategories.isNotEmpty) ...[
          const SizedBox(height: 9),
          Text(
            _selectedCategories.join(' · '),
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: red),
          ),
        ],
      ],
    ),
  );

  void _toggleCategory(String category) => setState(() {
    if (!_selectedCategories.add(category)) _selectedCategories.remove(category);
  });

  Future<void> _chooseMonth() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      helpText: 'Chọn tháng',
    );
    if (date != null) setState(() => _selectedMonth = DateTime(date.year, date.month));
  }

  Future<void> _showCategoryFilter() async {
    final draft = Set<String>.of(_selectedCategories);
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Lọc theo danh mục',
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close, color: muted),
                    ),
                  ],
                ),
                const Text(
                  'Chọn một hoặc nhiều danh mục chi tiêu.',
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: muted),
                ),
                const SizedBox(height: 12),
                ...categories.map(
                  (category) => CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeColor: red,
                    title: Text(
                      category,
                      style: const TextStyle(fontFamily: AppFonts.body, fontSize: 12, color: ink),
                    ),
                    value: draft.contains(category),
                    onChanged: (checked) =>
                        setSheetState(() => checked == true ? draft.add(category) : draft.remove(category)),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setSheetState(draft.clear),
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                        child: const Text('Bỏ chọn tất cả'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(sheetContext, draft),
                        style: FilledButton.styleFrom(backgroundColor: red, minimumSize: const Size(0, 48)),
                        child: const Text('Áp dụng'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result != null) {
      setState(() {
        _selectedCategories
          ..clear()
          ..addAll(result);
      });
    }
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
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
        style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 7, color: Color(0xFF93877E)),
      ),
    ],
  );
}
