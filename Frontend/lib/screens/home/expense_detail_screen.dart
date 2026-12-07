import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/expense_service.dart';
import '../../services/receipt_service.dart';
import '../../widgets/receipt_image.dart';
import '../receipt_viewer/receipt_viewer_screen.dart';
import 'manual_expense_screen.dart';

class ExpenseDetailScreen extends StatefulWidget {
  const ExpenseDetailScreen({
    super.key,
    required this.expense,
    this.receiptService,
  });

  final ExpenseEntry expense;

  /// Dùng để tải ảnh hóa đơn (cần JWT); truyền vào khi test.
  final ReceiptService? receiptService;

  @override
  State<ExpenseDetailScreen> createState() => _ExpenseDetailScreenState();
}

class _ExpenseDetailScreenState extends State<ExpenseDetailScreen> {
  bool _deleting = false;

  ExpenseEntry get expense => widget.expense;
  ReceiptService? get receiptService => widget.receiptService;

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

  String get _shortId => widget.expense.id.length > 8
      ? widget.expense.id.substring(0, 8).toUpperCase()
      : widget.expense.id.toUpperCase();

  Future<void> _editExpense(BuildContext context) async {
    final updated = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ManualExpenseScreen(expense: widget.expense)));
    if (updated == true && context.mounted) Navigator.of(context).pop(true);
  }

  Future<void> _deleteExpense(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFFFFFDF9),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
        fontFamily: AppFonts.body,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: _ink,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: AppFonts.body,
        fontSize: 13,
        height: 1.45,
        color: _ink,
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actionsPadding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      buttonPadding: EdgeInsets.zero,
      title: const Text('Xóa khoản chi?'),
      content: const Text('Bạn có chắc muốn xóa khoản chi này không?'),
      actions: [
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: _ink,
            minimumSize: const Size(132, 44),
            maximumSize: const Size(132, 44),
            side: const BorderSide(color: Color(0xFFE8E1D8)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _red,
            minimumSize: const Size(132, 44),
            maximumSize: const Size(132, 44),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Xác nhận xóa'),
        ),
      ],
    ),
  );

  if (confirmed != true || !mounted) return;

  setState(() => _deleting = true);
  try {
    await ExpenseService().deleteExpense(widget.expense);

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(true);
    messenger.showSnackBar(
      const SnackBar(content: Text('Đã xóa khoản chi thành công.')),
    );
  } catch (_) {
    if (!mounted) return;
    setState(() => _deleting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Không thể xóa khoản chi. Vui lòng thử lại.'),
      ),
    );
  }
}

  @override
  Widget build(BuildContext context) {
    final expense = widget.expense;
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
              style: TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _muted),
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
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
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _deleting ? null : () => _deleteExpense(context),
              icon: _deleting
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.delete_outline, size: 17),
              label: Text(_deleting ? 'Đang xóa...' : 'Xóa khoản chi này'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _red,
                side: const BorderSide(color: Color(0xFFE9B9AE)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
              ),
            ),
          ],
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
                _receiptImage(context, imageUrl),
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
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _muted, letterSpacing: 1),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_formatAmount(expense.amount)} đ',
                  style: const TextStyle(
                    fontFamily: AppFonts.body,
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
                  style: const TextStyle(fontFamily: AppFonts.body, fontSize: 8, color: _muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // EX-39: chạm ảnh để xem toàn màn hình; không có ảnh thì hiện khung "Không có ảnh"
  Widget _receiptImage(BuildContext context, String? imageUrl) => ClipRRect(
    borderRadius: BorderRadius.circular(5),
    child: SizedBox(
      width: double.infinity,
      height: 205,
      child: imageUrl != null && imageUrl.isNotEmpty
          ? Semantics(
              button: true,
              label: 'Xem ảnh hóa đơn toàn màn hình',
              child: GestureDetector(
                onTap: () => ReceiptViewerScreen.open(context, imageUrl, receiptService: receiptService),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ReceiptImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      receiptService: receiptService,
                      errorBuilder: (context) => _imagePlaceholder('Không tải được ảnh hóa đơn'),
                    ),
                    const Positioned(
                      right: 8,
                      bottom: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                        child: Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(Icons.zoom_out_map, size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : _imagePlaceholder('Không có ảnh'),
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
          style: TextStyle(fontFamily: AppFonts.body, fontSize: 8, color: foreground, fontWeight: FontWeight.bold),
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

