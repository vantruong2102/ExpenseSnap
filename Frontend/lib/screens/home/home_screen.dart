import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/theme/app_theme.dart';
import '../../services/expense_service.dart';
import '../receipt_capture/receipt_capture_screen.dart';
import 'expense_receipt_screen.dart';
import 'manual_expense_screen.dart';
import '../profile/profile_screen.dart';
import '../statistics/statistics_screen.dart';
import '../transactions/transactions_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  final _expenseService = ExpenseService();
  List<ExpenseEntry> _expenses = [];
  bool _loadingExpenses = true;
  bool _expenseLoadFailed = false;

  static const Color red = Color(0xFFBA3020);
  static const Color ink = Color(0xFF302923);
  static const Color muted = Color(0xFF93877E);
  static const Color paper = Color(0xFFFFFDF9);
  static const Color canvas = Color(0xFFF8F5EF);
  static const Color border = Color(0xFFEDE6DD);

  final List<String> _titles = const ['Trang chủ', 'Giao dịch', 'Chụp hóa đơn', 'Thống kê', 'Cá nhân'];

  // Mở chức năng chụp hóa đơn
  void _openReceiptCapture() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiptCaptureScreen()));
  }

  Future<void> _openManualExpense() async {
    final added = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const ManualExpenseScreen()));
    if (added == true && mounted) {
      await _loadExpenses();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('\u0110\u00e3 th\u00eam kho\u1ea3n chi th\u00e0nh c\u00f4ng.')));
    }
  }

  Future<void> _openProfile() async {
    final selectedIndex = await Navigator.of(context)
        .push<int>(MaterialPageRoute(builder: (_) => const ProfileScreen()));
    if (selectedIndex != null && mounted) {
      setState(() => _selectedIndex = selectedIndex);
    }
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
    final peakAmount = weeklyAmounts.fold<double>(0, (highest, amount) => amount > highest ? amount : highest);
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
                  'H\u00d3A \u0110\u01a0N T\u1ed4NG H\u1ee2P \u00b7 K\u1ef2 ' +
                      now.month.toString() +
                      '/' +
                      now.year.toString(),
                  style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
                ),
              ),
              Text(
                'NO. ' + _expenses.length.toString().padLeft(4, '0') + 'VN',
                style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 15),
          const Divider(color: border, height: 1),
          const SizedBox(height: 17),
          const Text(
            '\u0110\u00e3 chi th\u00e1ng n\u00e0y',
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 12, color: muted),
          ),
          const SizedBox(height: 4),
          Text(
            _loadingExpenses
                ? '...'
                : _expenseLoadFailed
                ? '\u2014'
                : _formatVnd(_totalForMonth(now)) + ' \u20ab',
            style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 35, fontWeight: FontWeight.bold, color: red),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.trending_down, size: 15, color: ink),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  _expenseLoadFailed
                      ? 'Kh\u00f4ng t\u1ea3i \u0111\u01b0\u1ee3c d\u1eef li\u1ec7u'
                      : 'Th\u00e1ng tr\u01b0\u1edbc: ' + _formatVnd(_totalForMonth(previousMonth)) + ' \u20ab',
                  style: const TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: ink),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'M\u1ee5c ti\u00eau: ch\u01b0a \u0111\u1eb7t',
                style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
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
                  'Nh\u1ecbp chi 7 ng\u00e0y qua',
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 12, fontWeight: FontWeight.w600, color: ink),
                ),
              ),
              Text(
                _loadingExpenses
                    ? '...'
                    : _expenseLoadFailed
                    ? '\u2014'
                    : peakAmount <= 0
                    ? '\u0110\u1ec9nh: 0'
                    : '\u0110\u1ec9nh: ' +
                          _formatCompactVnd(peakAmount) +
                          ' (' +
                          weekdays[weekDates[peakIndex].weekday - 1] +
                          ')',
                style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _buildWeekChart(),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildWeekChart() {
    final today = DateUtils.dateOnly(DateTime.now());
    const weekdayLabels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    final dates = List.generate(7, (index) => today.subtract(Duration(days: 6 - index)));
    final amounts = dates.map(_amountForDay).toList();
    final maximum = amounts.fold<double>(0, (value, amount) => amount > value ? amount : value);
    final peakIndex = amounts.indexOf(maximum);

    return SizedBox(
      height: 116,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(7, (index) {
          final date = dates[index];
          final amount = amounts[index];
          final isToday = _isSameDay(date, today);
          final isPeak = amount > 0 && index == peakIndex;
          final barHeight = maximum == 0 ? 4.0 : (amount / maximum * 42).clamp(4.0, 42.0).toDouble();
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SizedBox(
                  height: 60,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (isPeak) ...[
                        Text(
                          _formatCompactVnd(amount),
                          style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 7, color: red),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Container(
                        width: 12,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: amount > 0 ? (isToday ? red : const Color(0xFFD47A69)) : const Color(0xFFD3D0CC),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  weekdayLabels[date.weekday - 1],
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
          'G\u1ea7n \u0111\u00e2y',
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
          'Xem t\u1ea5t c\u1ea3 \u203a',
          style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: muted),
        ),
      ),
      ],
    );
  }

  Widget _buildRecentTransactions() {
    final sortedExpenses = _expenses.toList()..sort((a, b) => b.date.compareTo(a.date));
    final recent = sortedExpenses.take(5).toList();
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: recent.isEmpty ? 28 : 8),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
        boxShadow: AppTheme.cardShadow,
      ),
      child: _loadingExpenses
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: red)),
            )
          : _expenseLoadFailed
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: Text('Kh\u00f4ng t\u1ea3i \u0111\u01b0\u1ee3c giao d\u1ecbch.')),
            )
          : recent.isEmpty
          ? const Column(
              children: [
                Icon(Icons.receipt_long_outlined, size: 34, color: muted),
                SizedBox(height: 12),
                Text(
                  'Ch\u01b0a c\u00f3 giao d\u1ecbch n\u00e0o',
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 14, fontWeight: FontWeight.w600, color: ink),
                ),
                SizedBox(height: 6),
                Text(
                  'C\u00e1c kho\u1ea3n thu chi g\u1ea7n \u0111\u00e2y s\u1ebd hi\u1ec7n \u1edf \u0111\u00e2y.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: muted),
                ),
              ],
            )
          : Column(
              children: [
                for (var index = 0; index < recent.length; index++) ...[
                  _buildExpenseRow(recent[index]),
                  if (index < recent.length - 1) const Divider(height: 1, color: border),
                ],
              ],
            ),
    );
  }

  (IconData, Color, Color) _categoryStyle(String category) => switch (category) {
    '\u0102n u\u1ed1ng' => (Icons.restaurant_outlined, const Color(0xFFFFF0DB), const Color(0xFFAE5B20)),
    '\u0110i l\u1ea1i' => (Icons.directions_bus_outlined, const Color(0xFFE8F3F8), const Color(0xFF326B88)),
    'Mua s\u1eafm' => (Icons.shopping_bag_outlined, const Color(0xFFF8EAF0), const Color(0xFF9C4963)),
    'H\u00f3a \u0111\u01a1n' => (Icons.receipt_long_outlined, const Color(0xFFF0F1DF), const Color(0xFF687331)),
    'Gi\u1ea3i tr\u00ed' => (Icons.movie_outlined, const Color(0xFFFCE9E5), const Color(0xFFB84535)),
    'Y t\u1ebf' => (Icons.local_hospital_outlined, const Color(0xFFE5F3EC), const Color(0xFF34775A)),
    'Gi\u00e1o d\u1ee5c' => (Icons.menu_book_outlined, const Color(0xFFE9EDF7), const Color(0xFF4B628A)),
    'Kh\u00e1c' => (Icons.more_horiz, const Color(0xFFEFEEEB), const Color(0xFF655F58)),
    _ => (Icons.more_horiz, const Color(0xFFEFEEEB), const Color(0xFF655F58)),
  };

  Widget _buildExpenseRow(ExpenseEntry expense) {
    final categoryStyle = _categoryStyle(expense.categoryType);
    final subtitle = expense.note.trim().isEmpty
        ? _formatDate(expense.date)
        : _formatDate(expense.date) + ' \u00b7 ' + expense.note.trim();
    return Material(
      color: paper,
      child: ListTile(
        onTap: () async {
          final updated = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => ExpenseReceiptScreen(expense: expense)),
          );
          if (updated == true && mounted) await _loadExpenses();
        },
        contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        leading: CircleAvatar(
          radius: 19,
          backgroundColor: categoryStyle.$2,
          child: Icon(categoryStyle.$1, size: 19, color: categoryStyle.$3),
        ),
        title: Text(
          expense.category,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 13, fontWeight: FontWeight.w600, color: ink),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: muted),
        ),
        trailing: Text(
          '- ' + _formatVnd(expense.amount) + ' \u0111',
          style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 11, fontWeight: FontWeight.bold, color: red),
        ),
      ),
    );
  }

  // ================= NHẬP TAY =================

  Widget _buildManualButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _openManualExpense,
        icon: const Icon(Icons.add_circle_outline, size: 16),
        label: const Text('NHẬP TAY KHOẢN CHI', style: TextStyle(fontFamily: AppFonts.mono, fontSize: 10)),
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
