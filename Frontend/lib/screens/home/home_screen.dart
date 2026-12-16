import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/theme/app_theme.dart';
import '../../services/expense_service.dart';
import '../../services/monthly_budget_service.dart';
import '../receipt_capture/receipt_capture_screen.dart';
import 'expense_receipt_screen.dart';
import 'manual_expense_screen.dart';
import '../profile/profile_screen.dart';
import '../statistics/statistics_screen.dart';
import '../transactions/transactions_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.expenseService});

  final ExpenseService? expenseService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  late final ExpenseService _expenseService = widget.expenseService ?? ExpenseService();
  final _budgetService = MonthlyBudgetService();
  List<ExpenseEntry> _expenses = [];
  double? _monthlyBudget;
  bool _loadingBudget = true;
  bool _loadingExpenses = true;
  bool _expenseLoadFailed = false;

  static const Color red = Color(0xFFBA3020);
  static const Color ink = Color(0xFF302923);
  static const Color muted = Color(0xFF93877E);
  static const Color paper = Color(0xFFFFFDF9);
  static const Color canvas = Color(0xFFF8F5EF);
  static const Color border = Color(0xFFEDE6DD);

  final List<String> _titles = const ['Trang chủ', 'Giao dịch', 'Chụp hóa đơn', 'Thống kê', 'Cá nhân'];

  Future<void> _openReceiptCapture() async {
    await _openTabPage(ReceiptCaptureScreen(expenseService: _expenseService));
    // EX-164/EX-165: có thể vừa thêm khoản chi từ ảnh hóa đơn, nạp lại để tổng chi tháng đúng
    if (mounted) await _loadExpenses();
  }

  Future<void> _openManualExpense() async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const ManualExpenseScreen()));
    if (saved == true && mounted) await _loadExpenses();
  }

  Future<void> _openExpenseReceipt(ExpenseEntry expense) async {
    final updated = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ExpenseReceiptScreen(expense: expense)));
    if (updated == true && mounted) await _loadExpenses();
  }

  Future<void> _openProfile() => _openTabPage(const ProfileScreen());

  Future<void> _openTabPage(Widget page) async {
    final index = await Navigator.of(context).push<int>(MaterialPageRoute<int>(builder: (_) => page));
    if (mounted && index != null) _onTabSelected(index);
  }

  void _onTabSelected(int index) {
    if (index == 2) {
      _openReceiptCapture();
      return;
    }
    if (index == 4) {
      _openProfile();
      return;
    }
    if (index == 0 || index == 1 || index == 3) setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: canvas,
      body: _selectedIndex == 1
          ? TransactionsScreen(
              onBack: () => setState(() => _selectedIndex = 0),
              onProfile: _openProfile,
              onCapture: _openReceiptCapture,
              onExpensesChanged: _loadExpenses,
            )
          : _selectedIndex == 3
          ? StatisticsScreen(
              expenseService: _expenseService,
              onBack: () => setState(() => _selectedIndex = 0),
            )
          : SafeArea(
              child: Column(
                children: [
                  _buildHeader(),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSummaryCard(),
                          const SizedBox(height: 18),
                          _buildSuggestionCard(),
                          const SizedBox(height: 20),
                          _buildRecentHeader(),
                          const SizedBox(height: 10),
                          _buildRecentTransactions(),
                          const SizedBox(height: 17),
                          _buildManualButton(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadExpenses();
    _loadMonthlyBudget();
  }

  Future<void> _loadMonthlyBudget() async {
    try {
      final settings = await _budgetService.load();
      if (!mounted) return;
      setState(() {
        _monthlyBudget = settings.monthlyLimit;
        _loadingBudget = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingBudget = false);
    }
  }

  Future<void> _loadExpenses() async {
    try {
      final expenses = await _expenseService.listExpenses();
      if (!mounted) return;
      setState(() {
        _expenses = expenses;
        _loadingExpenses = false;
        _expenseLoadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingExpenses = false;
        _expenseLoadFailed = true;
      });
    }
  }

  bool _isSameDay(DateTime first, DateTime second) =>
      first.year == second.year && first.month == second.month && first.day == second.day;

  double _totalForMonth(DateTime date) => _expenses
      .where((expense) => expense.date.year == date.year && expense.date.month == date.month)
      .fold(0, (total, expense) => total + expense.amount);

  double _amountForDay(DateTime date) =>
      _expenses.where((expense) => _isSameDay(expense.date, date)).fold(0, (total, expense) => total + expense.amount);

  String _formatDate(DateTime date) =>
      date.day.toString().padLeft(2, '0') + '/' + date.month.toString().padLeft(2, '0') + '/' + date.year.toString();

  String _formatVnd(num amount) =>
      amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

  String _formatCompactVnd(num amount) {
    if (amount >= 1000000) return (amount / 1000000).toStringAsFixed(1) + 'M';
    if (amount >= 1000) {
      final thousands = amount / 1000;
      return (thousands % 1 == 0 ? thousands.toStringAsFixed(0) : thousands.toStringAsFixed(1)) + 'k';
    }
    return amount.round().toString() + 'd';
  }

  // ================= HEADER =================

  Widget _buildHeader() {
    final user = FirebaseAuth.instance.currentUser;
    final name = user?.displayName?.trim();
    final greeting = name != null && name.isNotEmpty ? name : (user?.email?.split('@').first ?? 'Bạn');

    return Container(
      padding: const EdgeInsets.fromLTRB(17, 12, 17, 12),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFAF5),
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          const Icon(Icons.receipt_long, color: red, size: 20),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Sổ Hóa Đơn',
              style: TextStyle(fontFamily: AppFonts.body, fontSize: 19, fontWeight: FontWeight.bold, color: ink),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Chào $greeting',
                style: const TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: muted),
              ),
              Text(
                'Tháng ${DateTime.now().month}',
                style: const TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: ink,
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          InkWell(
            onTap: _openProfile,
            borderRadius: BorderRadius.circular(30),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const CircleAvatar(
                  radius: 17,
                  backgroundColor: Color(0xFFF0E8DF),
                  child: Icon(Icons.account_circle_outlined, size: 23, color: ink),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: red, shape: BoxShape.circle),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================= SUMMARY =================

  Widget _buildSummaryCard() {
    final now = DateTime.now();
    final previousMonth = DateTime(now.year, now.month - 1, 1);
    final today = DateUtils.dateOnly(now);
    final weekDates = List.generate(7, (index) => today.subtract(Duration(days: 6 - index)));
    final weeklyAmounts = weekDates.map(_amountForDay).toList();
    final peakAmount = weeklyAmounts.fold<double>(0, (peak, amount) => amount > peak ? amount : peak);
    final peakIndex = weeklyAmounts.indexOf(peakAmount);
    const weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'HÓA ĐƠN TỔNG HỢP · KỲ '
                  '${now.month}/${now.year}',
                  style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
                ),
              ),
              const Text(
                'NO. ----VN',
                style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 15),
          const Divider(color: border, height: 1),
          const SizedBox(height: 17),
          const Text(
            'Đã chi tháng này',
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 12, color: muted),
          ),
          const SizedBox(height: 4),

          Text(
            _loadingExpenses ? '...' : '${_formatVnd(_totalForMonth(now))} đ',
            style: const TextStyle(fontFamily: AppFonts.body, fontSize: 32, fontWeight: FontWeight.bold, color: red),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.trending_down, size: 15, color: ink),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Chưa có dữ liệu tháng trước',
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: ink),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _loadingBudget
                    ? 'Mục tiêu: ...'
                    : _monthlyBudget == null
                    ? 'Mục tiêu: chưa đặt'
                    : 'Mục tiêu: ${_formatVnd(_monthlyBudget!)} đ',
                style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const Divider(color: border, height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Nhịp chi 7 ngày qua',
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 12, fontWeight: FontWeight.w600, color: ink),
                ),
              ),
              Text(
                peakAmount == 0
                    ? 'Chưa có dữ liệu'
                    : 'Đỉnh: ${_formatCompactVnd(peakAmount)} (${weekdays[weekDates[peakIndex].weekday - 1]})',
                style: const TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _buildWeekChart(weeklyAmounts),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildWeekChart(List<double> amounts) {
    final today = DateTime.now();
    final peakAmount = amounts.fold<double>(0, (highest, amount) => amount > highest ? amount : highest);

    const days = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

    return SizedBox(
      height: 116,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(7, (index) {
          final date = today.subtract(Duration(days: 6 - index));

          final isToday = index == 6;
          final amount = amounts[index];
          final isPeak = peakAmount > 0 && amount == peakAmount;
          final barHeight = peakAmount == 0 ? 4.0 : (amount == 0 ? 4.0 : 8 + amount / peakAmount * 50);

          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (isPeak)
                  const Text(
                    'Đỉnh',
                    style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: red, fontWeight: FontWeight.bold),
                  )
                else if (isToday)
                  const Text(
                    'H.nay',
                    style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: red),
                  )
                else
                  const SizedBox(height: 10),
                Tooltip(
                  message: '${_formatVnd(amount)} đ',
                  child: Container(
                    width: 16,
                    height: barHeight + 4,
                    padding: const EdgeInsets.only(bottom: 2),
                    decoration: BoxDecoration(
                      color: isPeak ? const Color(0xFFFFE7E2) : Colors.transparent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: 10,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: isPeak ? red : const Color(0xFFD3D0CC),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  days[date.weekday - 1],
                  style: TextStyle(
                    fontFamily: AppFonts.mono,
                    fontSize: 9,
                    color: isToday ? red : muted,
                    fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                Text(
                  date.day.toString(),
                  style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: muted),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // ================= GỢI Ý =================

  Widget _buildSuggestionCard() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(15, 20, 15, 16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFEBD3),
            border: Border.all(color: const Color(0xFFF4CEA4)),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Transform.rotate(
                    angle: -0.1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      decoration: BoxDecoration(border: Border.all(color: const Color(0xFFB87A2A))),
                      child: const Text(
                        'GỢI Ý',
                        style: TextStyle(
                          fontFamily: AppFonts.mono,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFB87A2A),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Ghi lại các khoản chi mỗi ngày '
                      'để theo dõi ngân sách hiệu quả hơn.',
                      style: TextStyle(fontFamily: AppFonts.body, fontSize: 12, height: 1.5, color: ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '#NhậtKýChiTiêu · ExpenseSnap',
                  style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: Color(0xFFB87A2A)),
                ),
              ),
            ],
          ),
        ),

        Positioned(
          top: -7,
          left: 0,
          right: 0,
          child: Center(
            child: Transform.rotate(
              angle: -0.03,
              child: Container(width: 65, height: 15, color: const Color(0x99E7DFD1)),
            ),
          ),
        ),
      ],
    );
  }

  // ================= GIAO DỊCH GẦN ĐÂY =================

  Widget _buildRecentHeader() {
    final count = _loadingExpenses ? '...' : _expenses.length.toString() + ' m\u1ee5c';
    return Row(
      children: [
        const Text(
          'Gần đây',
          style: TextStyle(fontFamily: AppFonts.body, fontSize: 17, fontWeight: FontWeight.bold, color: ink),
        ),
        const SizedBox(width: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: const Color(0xFFECE7DF), borderRadius: BorderRadius.circular(6)),
          child: Text(
            count,
            style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: () => _onTabSelected(1),
          child: const Text(
            'Xem tất cả ›',
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: muted),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentTransactions() {
    final sortedExpenses = _expenses.toList()..sort((a, b) => b.date.compareTo(a.date));
    final recent = sortedExpenses.take(5).toList();
    if (recent.isNotEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: border),
          boxShadow: AppTheme.cardShadow,
        ),
        child: Column(
          children: [
            for (var index = 0; index < recent.length; index++) ...[
              if (index > 0) const Divider(height: 1, indent: 14, endIndent: 14),
              _recentExpenseTile(recent[index]),
            ],
          ],
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 28),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
        boxShadow: AppTheme.cardShadow,
      ),
      child: const Column(
        children: [
          Icon(Icons.receipt_long_outlined, size: 34, color: muted),
          SizedBox(height: 12),
          Text(
            'Chưa có giao dịch nào',
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 14, fontWeight: FontWeight.w600, color: ink),
          ),
          SizedBox(height: 6),
          Text(
            'Các khoản thu chi gần đây sẽ xuất hiện ở đây.',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: muted),
          ),
        ],
      ),
    );
  }

  // ================= NHẬP TAY =================

  (IconData, Color, Color) _categoryStyle(String category) {
    final label = category.toLowerCase();
    if (label.contains('mua')) {
      return (Icons.shopping_bag_outlined, const Color(0xFFFFF1F0), const Color(0xFFD65A4A));
    }
    if (label.contains('i l')) {
      return (Icons.directions_bus_outlined, const Color(0xFFF0EEEA), const Color(0xFF6E675F));
    }
    if (label.contains('kh')) {
      return (Icons.more_horiz, const Color(0xFFF0EEEA), const Color(0xFF6E675F));
    }
    if (label.contains('h')) {
      return (Icons.receipt_long_outlined, const Color(0xFFE2EEE7), const Color(0xFF386A51));
    }
    if (label.contains('tr')) {
      return (Icons.movie_outlined, const Color(0xFFFCE9E5), const Color(0xFFB84535));
    }
    if (label.startsWith('y')) {
      return (Icons.local_hospital_outlined, const Color(0xFFE5F3EC), const Color(0xFF34775A));
    }
    if (label.contains('d')) {
      return (Icons.menu_book_outlined, const Color(0xFFE9EDF7), const Color(0xFF4B628A));
    }
    if (label.contains('u')) {
      return (Icons.restaurant_outlined, const Color(0xFFFFF0DB), const Color(0xFFAE5B20));
    }
    return (Icons.more_horiz, const Color(0xFFF0EEEA), const Color(0xFF6E675F));
  }

  String _categoryLabel(String category) {
    final label = category.toLowerCase();
    if (label.contains('mua')) return 'MUA SẮM';
    if (label.contains('i l')) return 'DI CHUYỂN';
    if (label.contains('kh')) return 'KHÁC';
    if (label.contains('h')) return 'HÓA ĐƠN';
    if (label.contains('tr')) return 'GIẢI TRÍ';
    if (label.startsWith('y')) return 'Y TẾ';
    if (label.contains('d')) return 'GIÁO DỤC';
    if (label.contains('u')) return 'ĂN UỐNG';
    return category.toUpperCase();
  }

  Widget _recentExpenseTile(ExpenseEntry expense) {
    final palette = _categoryStyle(expense.categoryType);
    final category = _categoryLabel(expense.categoryType);
    final title = expense.location?.isNotEmpty == true ? expense.location! : category;
    final time = expense.createdAt ?? expense.date;
    final timeLabel = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    final payment = expense.paymentMethod?.trim();
    final subtitle = (payment?.isNotEmpty ?? false) ? payment! : expense.note.trim();
    final receiptUrl = expense.receiptImageUrl;

    return InkWell(
      onTap: () => _openExpenseReceipt(expense),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
                      color: palette.$2,
                      border: Border.all(color: palette.$3, width: 1.4),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      category,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: palette.$3,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (receiptUrl != null && receiptUrl.isNotEmpty) ...[
              SizedBox(
                width: 62,
                height: 62,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Image.network(
                    receiptUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Icon(palette.$1, color: palette.$3),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ] else
              const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle.isEmpty ? timeLabel : '$timeLabel  ·  $subtitle',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '- ${_formatVnd(expense.amount)}',
                    style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                  const TextSpan(
                    text: ' đ',
                    style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              textAlign: TextAlign.right,
              style: const TextStyle(color: red),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManualButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _openManualExpense,
        icon: const Icon(Icons.add_circle_outline, size: 16),
        label: const Text('NHẬP TAY HÓA ĐƠN KHÔNG CÓ BILL', style: TextStyle(fontFamily: AppFonts.mono, fontSize: 10)),
        style: OutlinedButton.styleFrom(
          foregroundColor: muted,
          backgroundColor: Colors.white,
          side: const BorderSide(color: border),
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        ),
      ),
    );
  }

  // ================= BOTTOM NAVIGATION =================

  Widget _buildBottomNavigation() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFFFAF5),
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _navItem(0, Icons.receipt_long_outlined),
              _navItem(1, Icons.account_balance_wallet_outlined),
              _cameraNavItem(),
              _navItem(3, Icons.bar_chart_outlined),
              _navItem(4, Icons.person_outline),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon) {
    final selected = _selectedIndex == index;

    return Expanded(
      child: InkWell(
        onTap: () => _onTabSelected(index),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: selected ? red : muted),
            const SizedBox(height: 5),
            Text(
              _titles[index],
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppFonts.body,
                fontSize: 9,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? red : muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cameraNavItem() {
    return Expanded(
      child: InkWell(
        onTap: _openReceiptCapture,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(color: red, shape: BoxShape.circle),
              child: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 23),
            ),
            const SizedBox(height: 3),
            const Text(
              'Chụp hóa đơn',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
