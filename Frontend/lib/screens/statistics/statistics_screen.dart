import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency.dart';
import '../../core/utils/expense_period.dart';
import '../../services/expense_service.dart';
import '../../widgets/category_pie_chart.dart';
import '../../widgets/period_selector.dart';

/// Màn Thống kê (tab "Thống kê").
///
/// US-23 (EX-23): tổng chi tiêu theo kỳ Ngày / Tuần / Tháng hiện tại (giờ Việt Nam, tuần bắt đầu thứ Hai).
/// Các biểu đồ US-24 (biểu đồ tròn theo danh mục) và US-25 (biểu đồ cột theo ngày) được thêm vào
/// [_StatisticsScreenState._buildChartSections], dùng chung kỳ đang chọn và [ExpenseSummary].
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({
    super.key,
    this.expenseService,
    this.clock,
    this.onBack,
    this.initialPeriodType = PeriodType.month,
  });

  /// Mặc định tạo [ExpenseService] mới (đọc khoản chi của người đang đăng nhập).
  final ExpenseService? expenseService;

  /// Lấy thời điểm hiện tại; truyền vào khi test.
  final DateTime Function()? clock;

  /// Nút quay lại ở đầu màn (ẩn nếu null).
  final VoidCallback? onBack;

  final PeriodType initialPeriodType;

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  static const Color red = Color(0xFFBA3020);
  static const Color ink = Color(0xFF302923);
  static const Color muted = Color(0xFF93877E);
  static const Color paper = Color(0xFFFFFDF9);
  static const Color border = Color(0xFFEDE6DD);

  late final ExpenseService _expenseService = widget.expenseService ?? ExpenseService();
  late PeriodType _periodType = widget.initialPeriodType;
  List<ExpenseEntry> _expenses = const [];
  bool _loading = true;
  bool _loadFailed = false;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Tải lại (nút "Thử lại", kéo xuống để làm mới).
  Future<void> _reload() {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    return _load();
  }

  Future<void> _load() async {
    try {
      final expenses = await _expenseService.listExpenses();
      if (!mounted) return;
      setState(() {
        _expenses = expenses;
        _loading = false;
      });
    } catch (error) {
      debugPrint('StatisticsScreen: load expenses failed: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final period = ExpensePeriod.current(_periodType, _now());
    final summary = summarize(_expenses, period);

    return SafeArea(
      child: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              color: red,
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: [
                  PeriodSelector(value: _periodType, onChanged: (type) => setState(() => _periodType = type)),
                  const SizedBox(height: 14),
                  _buildTotalCard(summary),
                  if (!_loading && !_loadFailed) ..._buildChartSections(summary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Chỗ ghép các biểu đồ dùng chung kỳ đang chọn. Mỗi biểu đồ nhận [summary]
  /// (`summary.period`, `summary.expenses` đã lọc theo kỳ và bỏ trùng, `summary.total`) và tự xử lý khi không có dữ liệu.
  List<Widget> _buildChartSections(ExpenseSummary summary) {
    return [
      // US-24 (EX-24): biểu đồ tròn tỷ lệ chi theo danh mục
      const SizedBox(height: 18),
      _section(title: 'Theo danh mục', child: CategoryPieChart(summary: summary)),
      // US-25: biểu đồ cột chi tiêu theo ngày (dùng summary.period.days), ví dụ:
      //   const SizedBox(height: 18),
      //   _section(title: 'Theo ngày', child: DailyBarChart(summary: summary)),
    ];
  }

  // ================= HEADER =================

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 17, 8),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFAF5),
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          if (widget.onBack != null)
            IconButton(
              onPressed: widget.onBack,
              tooltip: 'Quay lại',
              icon: const Icon(Icons.arrow_back, color: ink, size: 20),
            )
          else
            const SizedBox(width: 9),
          const Icon(Icons.bar_chart, color: red, size: 20),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Thống kê',
              style: TextStyle(fontFamily: AppFonts.body, fontSize: 19, fontWeight: FontWeight.bold, color: ink),
            ),
          ),
        ],
      ),
    );
  }

  // ================= TỔNG CHI THEO KỲ =================

  Widget _buildTotalCard(ExpenseSummary summary) {
    final period = summary.period;
    return _section(
      title: '${period.type.currentLabel} · ${period.rangeLabel}',
      child: _buildTotalContent(summary),
    );
  }

  Widget _buildTotalContent(ExpenseSummary summary) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(child: CircularProgressIndicator(color: red)),
      );
    }
    if (_loadFailed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Không tải được dữ liệu chi tiêu.',
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 14, color: ink),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _reload,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Thử lại'),
            style: OutlinedButton.styleFrom(foregroundColor: red, side: const BorderSide(color: red)),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formatVnd(summary.total),
          key: const ValueKey('statistics-total'),
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 28, fontWeight: FontWeight.bold, color: ink),
        ),
        const SizedBox(height: 4),
        Text(
          summary.isEmpty ? 'Chưa có khoản chi trong kỳ này' : '${summary.count} khoản chi',
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 13, color: muted),
        ),
      ],
    );
  }

  /// Khung thẻ dùng chung cho các phần của màn Thống kê (tổng chi, biểu đồ).
  Widget _section({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(), style: AppTheme.monoLabel.copyWith(color: muted, fontSize: 10)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
