import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, required this.onBack, required this.onProfile});

  final VoidCallback onBack;
  final VoidCallback onProfile;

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
  static const List<String> categories = ['Ăn uống', 'Di chuyển', 'Mua sắm', 'Hóa đơn', 'Giải trí', 'Khác'];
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
  DateTime _selectedMonth = DateTime.now();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final hasFilters = _selectedCategories.isNotEmpty || _query.trim().isNotEmpty;
    final month = '${_selectedMonth.month.toString().padLeft(2, '0')}/${_selectedMonth.year}';

    return SafeArea(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _buildHeader(),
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
                        hasFilters ? 'Đang áp dụng bộ lọc' : 'Tổng: -- đ',
                        style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _emptyState(hasFilters),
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

  Widget _buildHeader() => Container(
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
                style: TextStyle(fontFamily: AppFonts.body, fontSize: 14, fontWeight: FontWeight.bold, color: ink),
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
    child: Row(children: [_segment('Danh sách', true), _segment('Lịch', false)]),
  );

  String _categoryLabel(String category) => category == 'Di chuyển' ? 'ĐI CHUYỂN' : category.toUpperCase();

  Widget _segment(String label, bool selected) => Expanded(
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
