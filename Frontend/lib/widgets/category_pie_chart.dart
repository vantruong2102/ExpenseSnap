import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/category_breakdown.dart';
import '../core/utils/currency.dart';
import '../core/utils/expense_period.dart';

/// US-24 (EX-24): biểu đồ tròn tỷ lệ chi tiêu theo danh mục trong kỳ, kèm chú thích tên, số tiền và phần trăm.
/// Danh mục không có chi trong kỳ bị ẩn; kỳ không có dữ liệu hiển thị thông báo thay cho biểu đồ.
class CategoryPieChart extends StatefulWidget {
  const CategoryPieChart({super.key, required this.summary});

  final ExpenseSummary summary;

  static const String emptyMessage = 'Chưa có khoản chi trong kỳ này để vẽ biểu đồ.';

  @override
  State<CategoryPieChart> createState() => _CategoryPieChartState();
}

class _CategoryPieChartState extends State<CategoryPieChart> {
  static const Color ink = Color(0xFF302923);
  static const Color muted = Color(0xFF93877E);
  static const Color highlight = Color(0xFFF4EEE6);

  /// Danh mục đang được chạm (lát to hơn, dòng chú thích được tô nền).
  String? _selected;

  @override
  void didUpdateWidget(CategoryPieChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.summary.period != widget.summary.period) _selected = null;
  }

  void _toggle(String category) => setState(() => _selected = _selected == category ? null : category);

  @override
  Widget build(BuildContext context) {
    final shares = categoryBreakdown(widget.summary);
    if (shares.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          CategoryPieChart.emptyMessage,
          style: TextStyle(fontFamily: AppFonts.body, fontSize: 13, color: muted),
        ),
      );
    }

    final description = shares.map((share) => '${share.category} ${formatPercent(share.percent)}').join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Biểu đồ tròn chi tiêu theo danh mục: $description',
          excludeSemantics: true,
          child: SizedBox(
            height: 200,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  key: const ValueKey('category-pie-chart'),
                  PieChartData(
                    sections: [for (final share in shares) _section(share)],
                    sectionsSpace: shares.length > 1 ? 2 : 0,
                    centerSpaceRadius: 58,
                    startDegreeOffset: -90,
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        if (event is! FlTapUpEvent) return;
                        final index = response?.touchedSection?.touchedSectionIndex ?? -1;
                        if (index >= 0 && index < shares.length) _toggle(shares[index].category);
                      },
                    ),
                  ),
                  duration: Duration.zero,
                ),
                IgnorePointer(child: _centerLabel(shares)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (final share in shares) _legendRow(share),
      ],
    );
  }

  PieChartSectionData _section(CategoryShare share) {
    final selected = share.category == _selected;
    return PieChartSectionData(
      value: share.amount,
      color: share.color,
      radius: selected ? 40 : 32,
      showTitle: false,
    );
  }

  Widget _centerLabel(List<CategoryShare> shares) {
    final selected = _selected == null ? null : shares.where((share) => share.category == _selected).firstOrNull;
    return SizedBox(
      width: 108,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            selected?.category ?? 'Tổng chi',
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: muted),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              selected == null ? formatVnd(widget.summary.total) : formatPercent(selected.percent),
              style: const TextStyle(fontFamily: AppFonts.body, fontSize: 15, fontWeight: FontWeight.bold, color: ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendRow(CategoryShare share) {
    final selected = share.category == _selected;
    return InkWell(
      key: ValueKey('category-legend-${share.category}'),
      onTap: () => _toggle(share.category),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? highlight : null,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Container(
              key: ValueKey('category-color-${share.category}'),
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: share.color, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                share.category,
                style: TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  color: ink,
                ),
              ),
            ),
            Text(
              formatVnd(share.amount),
              style: const TextStyle(fontFamily: AppFonts.body, fontSize: 13, color: ink),
            ),
            SizedBox(
              width: 58,
              child: Text(
                formatPercent(share.percent),
                textAlign: TextAlign.right,
                style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 12, color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
