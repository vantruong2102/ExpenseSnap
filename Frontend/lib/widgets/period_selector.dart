import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/expense_period.dart';

/// Bộ chọn kỳ Ngày / Tuần / Tháng, dùng chung cho các phần thống kê (US-23, US-24, US-25).
class PeriodSelector extends StatelessWidget {
  const PeriodSelector({super.key, required this.value, required this.onChanged});

  final PeriodType value;
  final ValueChanged<PeriodType> onChanged;

  static const Color _red = Color(0xFFBA3020);
  static const Color _ink = Color(0xFF302923);
  static const Color _border = Color(0xFFDCD5CC);

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<PeriodType>(
      segments: [
        for (final type in PeriodType.values)
          ButtonSegment<PeriodType>(value: type, label: Text(type.label)),
      ],
      selected: {value},
      showSelectedIcon: false,
      onSelectionChanged: (selection) => onChanged(selection.first),
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: AppFonts.body, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.white : _ink,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? _red : const Color(0xFFFFFDF9),
        ),
        side: const WidgetStatePropertyAll(BorderSide(color: _border)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
      ),
    );
  }
}
