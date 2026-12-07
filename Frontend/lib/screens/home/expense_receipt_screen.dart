import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/expense_service.dart';
import '../../widgets/receipt_image.dart';
import '../receipt_viewer/receipt_viewer_screen.dart';
import 'expense_detail_screen.dart';
import 'manual_expense_screen.dart';

class ExpenseReceiptScreen extends StatelessWidget {
  const ExpenseReceiptScreen({super.key, required this.expense});

  final ExpenseEntry expense;

  static const _red = Color(0xFFBA3020);
  static const _ink = Color(0xFF302923);
  static const _muted = Color(0xFF93877E);
  static const _line = Color(0xFFEDE6DD);
  static const _paper = Color(0xFFFFFDF9);

  String _formatAmount(num amount) =>
      amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _shortId(String id) => id.length > 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();

  String _captureText() {
    final date = expense.createdAt ?? expense.date;
    final time = '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return 'ĐÃ GHI NHẬN  ·  ${_formatDate(expense.date)}  $time';
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = expense.receiptImageUrl;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F1E9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFAF5),
        foregroundColor: _ink,
        centerTitle: true,
        title: Column(
          children: [
            const Text('Sổ Hóa Đơn', style: TextStyle(fontFamily: AppFonts.body, fontSize: 16, fontWeight: FontWeight.w700)),
            Text('#EXP-${_shortId(expense.id)}', style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted)),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        children: [
          _receiptHeader(imageUrl),
          const SizedBox(height: 14),
          _expenseFormCard(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final updated = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => ManualExpenseScreen(expense: expense, openCameraOnStart: true),
                    ),
                  );
                  if (updated == true && context.mounted) Navigator.of(context).pop(true);
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  foregroundColor: _ink,
                  backgroundColor: _paper,
                  side: const BorderSide(color: Color(0xFFE2DAD0)),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.camera_alt_outlined, size: 15),
                label: const Text('Chụp lại', style: TextStyle(fontFamily: AppFonts.body, fontSize: 10)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Material(
                color: _red,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 44,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check, size: 16, color: Colors.white),
                        const SizedBox(width: 5),
                        Text('Đã lưu', style: const TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: Colors.white, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: () async {
                  final updated = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => ExpenseDetailScreen(expense: expense)),
                  );
                  if (updated == true && context.mounted) Navigator.of(context).pop(true);
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  backgroundColor: const Color(0xFF302923),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.receipt_long_outlined, size: 15),
                label: const Text('Chi tiết', style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _receiptHeader(String? imageUrl) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: _line),
      boxShadow: AppTheme.cardShadow,
    ),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(width: 88, height: 88, child: _tappableReceiptImage(imageUrl)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.circle, size: 7, color: _red),
                  const SizedBox(width: 5),
                  Expanded(child: Text(_captureText(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted))),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                expense.location?.trim().isNotEmpty == true ? expense.location!.trim() : expense.category,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: AppFonts.body, fontSize: 14, fontWeight: FontWeight.w700, color: _ink),
              ),
              const SizedBox(height: 4),
              Text(expense.note.trim().isEmpty ? expense.category : expense.note.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: _muted)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE8A99C)), borderRadius: BorderRadius.circular(4)),
                child: const Text('ĐÃ GHI NHẬN', style: TextStyle(fontFamily: AppFonts.mono, fontSize: 7, color: _red, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  // EX-39: chạm ảnh nhỏ để xem toàn màn hình (dùng chung màn xem ảnh với màn chi tiết)
  Widget _tappableReceiptImage(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) return _receiptImage(imageUrl);
    return Builder(
      builder: (context) => Semantics(
        button: true,
        label: 'Xem ảnh hóa đơn toàn màn hình',
        child: GestureDetector(
          onTap: () => ReceiptViewerScreen.open(context, imageUrl),
          child: _receiptImage(imageUrl),
        ),
      ),
    );
  }

  Widget _receiptImage(String? imageUrl) {
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ReceiptImage(
        imageUrl: imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (context) => _imagePlaceholder(),
      );
    }
    return _imagePlaceholder();
  }

  Widget _imagePlaceholder() => Container(
    color: const Color(0xFFF2EDE5),
    child: const Center(child: Icon(Icons.receipt_long_outlined, size: 34, color: _muted)),
  );

  Widget _expenseFormCard() => Container(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: _line),
      boxShadow: AppTheme.cardShadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: Text('KHOẢN CHI TIÊU', style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted, letterSpacing: 0.6))),
            Text('MÃ: EXP-${_shortId(expense.id)}', style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _red)),
          ],
        ),
        const Divider(height: 17, color: _line),
        const Center(child: Text('Số tiền', style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: _muted))),
        const SizedBox(height: 2),
        Center(
          child: Text(
            '${_formatAmount(expense.amount)} đ',
            style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 34, fontWeight: FontWeight.bold, color: _red),
          ),
        ),
        const Divider(height: 20, color: _line),
        Row(
          children: [
            const Expanded(child: Text('DANH MỤC', style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted, letterSpacing: 0.5))),
            const Text('Đã chọn', style: TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _muted)),
          ],
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final category in const ['Ăn uống', 'Đi lại', 'Mua sắm', 'Hóa đơn', 'Giải trí', 'Y tế', 'Giáo dục', 'Khác'])
              _categoryChip(
                category == 'Khác' && expense.categoryType == category ? expense.category : category,
                selected: expense.categoryType == category,
                categoryType: category,
              ),
          ],
        ),
        const SizedBox(height: 14),
        const Text('GHI CHÚ HÓA ĐƠN', style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted, letterSpacing: 0.5)),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFFAF7F1), border: Border.all(color: _line), borderRadius: BorderRadius.circular(6)),
          child: Text(
            expense.note.trim().isEmpty ? 'Chưa có ghi chú' : expense.note.trim(),
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, color: expense.note.trim().isEmpty ? _muted : _ink),
          ),
        ),
        const SizedBox(height: 13),
        Row(
          children: [
            Expanded(child: _metaItem(Icons.payments_outlined, 'THANH TOÁN', expense.paymentMethod?.trim().isNotEmpty == true ? expense.paymentMethod!.trim() : 'Chưa cập nhật')),
            const SizedBox(width: 10),
            Expanded(child: _metaItem(Icons.calendar_today_outlined, 'NGÀY', _formatDate(expense.date))),
          ],
        ),
      ],
    ),
  );

  (Color, Color) _categoryStyle(String category) {
    final label = category.toLowerCase();
    if (label.contains('mua')) return (const Color(0xFFFFF1F0), const Color(0xFFD65A4A));
    if (label.contains('i l')) return (const Color(0xFFF0EEEA), const Color(0xFF6E675F));
    if (label.contains('kh')) return (const Color(0xFFF0EEEA), const Color(0xFF6E675F));
    if (label.contains('h')) return (const Color(0xFFE2EEE7), const Color(0xFF386A51));
    if (label.contains('tr')) return (const Color(0xFFFCE9E5), const Color(0xFFB84535));
    if (label.startsWith('y')) return (const Color(0xFFE5F3EC), const Color(0xFF34775A));
    if (label.contains('d')) return (const Color(0xFFE9EDF7), const Color(0xFF4B628A));
    if (label.contains('u')) return (const Color(0xFFFFF0DB), const Color(0xFFAE5B20));
    return (const Color(0xFFF0EEEA), const Color(0xFF6E675F));
  }

  Widget _categoryChip(String label, {required bool selected, required String categoryType}) {
    final palette = _categoryStyle(categoryType);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? palette.$1 : _paper,
        border: Border.all(color: palette.$2.withValues(alpha: selected ? 1 : 0.55)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) Icon(Icons.circle, size: 5, color: palette.$2),
          if (selected) const SizedBox(width: 4),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontFamily: AppFonts.body,
              fontSize: 8,
              letterSpacing: 0.35,
              color: palette.$2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaItem(IconData icon, String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 13, color: _muted),
      const SizedBox(width: 5),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 7, color: _muted)),
            const SizedBox(height: 3),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _ink)),
          ],
        ),
      ),
    ],
  );
}
