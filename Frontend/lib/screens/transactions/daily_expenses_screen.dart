import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/expense_service.dart';

class DailyExpensesScreen extends StatelessWidget {
  const DailyExpensesScreen({super.key, required this.date, required this.expenses, required this.onCapture});

  final DateTime date;
  final List<ExpenseEntry> expenses;
  final VoidCallback onCapture;

  static const _red = Color(0xFFBA3020);
  static const _ink = Color(0xFF302923);
  static const _muted = Color(0xFF93877E);
  static const _paper = Color(0xFFFFFDF9);
  static const _canvas = Color(0xFFF8F5EF);
  static const _border = Color(0xFFEDE6DD);

  double get _total => expenses.fold(0, (sum, expense) => sum + expense.amount);

  List<ExpenseEntry> get _withPhotos =>
      expenses.where((expense) => expense.receiptImageUrl?.trim().isNotEmpty == true).toList();

  String _formatAmount(num amount) =>
      amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

  String _formatDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  String _weekday(DateTime value) =>
      const ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'][value.weekday - 1];

  String _time(ExpenseEntry expense) {
    final value = expense.createdAt;
    if (value == null) return '--:--';
    return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [...expenses]
      ..sort((a, b) {
        final first = a.createdAt ?? a.date;
        final second = b.createdAt ?? b.date;
        return first.compareTo(second);
      });
    final photos = _withPhotos;

    return Scaffold(
      backgroundColor: _canvas,
      body: SafeArea(
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                children: [
                  _summaryCard(),
                  const SizedBox(height: 16),
                  _sectionHeader('Ảnh hóa đơn chụp', '${photos.length} ảnh'),
                  const SizedBox(height: 8),
                  if (photos.isEmpty)
                    _emptyPhotos()
                  else
                    SizedBox(
                      height: 184,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: photos.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, index) => _photoCard(photos[index]),
                      ),
                    ),
                  const SizedBox(height: 16),
                  _sectionHeader('Khoản chi trong ngày', '${expenses.length} mục'),
                  const SizedBox(height: 8),
                  if (sorted.isEmpty) _emptyExpenses() else _expenseList(sorted),
                  const SizedBox(height: 12),
                  _totalFooter(),
                ],
              ),
            ),
            _bottomAction(),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Container(
    height: 58,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: const BoxDecoration(
      color: Color(0xFFFFFAF5),
      border: Border(bottom: BorderSide(color: _border)),
    ),
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back, color: _ink, size: 20),
        ),
        const Expanded(
          child: Text(
            'Sổ Hóa Đơn',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 14, fontWeight: FontWeight.bold, color: _ink),
          ),
        ),
        const SizedBox(width: 48, child: Icon(Icons.account_circle_outlined, color: _ink, size: 21)),
      ],
    ),
  );

  Widget _summaryCard() => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
    decoration: BoxDecoration(
      color: _paper,
      border: Border.all(color: _border),
      borderRadius: BorderRadius.circular(8),
      boxShadow: AppTheme.cardShadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${_weekday(date).toUpperCase()} · ${_formatDate(date)}',
                style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted),
              ),
            ),
            const Text(
              'MÃ NGÀY',
              style: TextStyle(fontFamily: AppFonts.mono, fontSize: 7, color: _muted),
            ),
          ],
        ),
        const Divider(height: 16, color: _border),
        const Text(
          'TỔNG CHI TIÊU TRONG NGÀY',
          style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted),
        ),
        const SizedBox(height: 3),
        Text(
          '${_formatAmount(_total)} đ',
          style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 25, fontWeight: FontWeight.bold, color: _red),
        ),
        const SizedBox(height: 2),
        Text(
          '${expenses.length} khoản chi đã ghi sổ',
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _muted),
        ),
        const Divider(height: 16, color: _border),
        Row(
          children: [
            const Icon(Icons.schedule, size: 11, color: _muted),
            const SizedBox(width: 5),
            const Expanded(
              child: Text(
                'THỜI GIAN GHI NHẬN',
                style: TextStyle(fontFamily: AppFonts.mono, fontSize: 7, color: _muted),
              ),
            ),
            Text(
              expenses.isEmpty
                  ? '--:--'
                  : _time(expenses.reduce((a, b) => (a.createdAt ?? a.date).isAfter(b.createdAt ?? b.date) ? a : b)),
              style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _red),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _sectionHeader(String title, String trailing) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontFamily: AppFonts.body, fontSize: 11, fontWeight: FontWeight.bold, color: _ink),
        ),
      ),
      Text(
        trailing,
        style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted),
      ),
    ],
  );

  Widget _photoCard(ExpenseEntry expense) {
    final title = expense.location?.trim().isNotEmpty == true ? expense.location!.trim() : expense.category;
    return Container(
      width: 176,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: _paper,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(7),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.network(
                expense.receiptImageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: Color(0xFFF1ECE4),
                  child: Icon(Icons.broken_image_outlined, color: _muted),
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
              ),
              Text(
                _categoryLabel(expense.categoryType),
                style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 6, color: _red),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${_formatAmount(expense.amount)} đ · ${_time(expense)}',
            style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 7, color: _red),
          ),
        ],
      ),
    );
  }

  Widget _emptyPhotos() => Container(
    height: 90,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: _paper,
      border: Border.all(color: _border),
      borderRadius: BorderRadius.circular(7),
    ),
    child: const Text(
      'Ngày này chưa có ảnh hóa đơn đính kèm.',
      style: TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _muted),
    ),
  );

  Widget _expenseList(List<ExpenseEntry> sorted) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: _paper,
      border: Border.all(color: _border),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Column(
      children: [for (var i = 0; i < sorted.length; i++) _expenseRow(sorted[i], isLast: i == sorted.length - 1)],
    ),
  );

  Widget _expenseRow(ExpenseEntry expense, {required bool isLast}) {
    final title = expense.location?.trim().isNotEmpty == true ? expense.location!.trim() : expense.category;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: const Color(0xFFF7EBCB), borderRadius: BorderRadius.circular(4)),
                child: const Icon(Icons.receipt_long_outlined, size: 15, color: _red),
              ),
              const SizedBox(width: 8),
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
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_categoryLabel(expense.categoryType)} · ${_time(expense)}${expense.paymentMethod?.trim().isNotEmpty == true ? ' · ${expense.paymentMethod}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: AppFonts.body, fontSize: 7, color: _muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${_formatAmount(expense.amount)} đ',
                style: const TextStyle(
                  fontFamily: AppFonts.mono,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
        if (!isLast) const Divider(height: 1, color: _border),
      ],
    );
  }

  Widget _emptyExpenses() => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: _paper,
      border: Border.all(color: _border),
      borderRadius: BorderRadius.circular(7),
    ),
    child: const Center(
      child: Text(
        'Ngày này chưa có khoản chi nào.',
        style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: _muted),
      ),
    ),
  );

  Widget _totalFooter() => Row(
    children: [
      const Expanded(
        child: Text(
          'ĐÃ ĐỐI SOÁT VỚI BIÊN NHẬN',
          style: TextStyle(fontFamily: AppFonts.mono, fontSize: 7, color: _muted),
        ),
      ),
      Text(
        'TỔNG CỘNG: ${_formatAmount(_total)} đ',
        style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, fontWeight: FontWeight.bold, color: _red),
      ),
    ],
  );

  Widget _bottomAction() => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 10),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFAF5),
        border: Border(top: BorderSide(color: _border)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 44,
        child: FilledButton.icon(
          onPressed: onCapture,
          icon: const Icon(Icons.add_a_photo_outlined, size: 16),
          label: const Text('Thêm hóa đơn'),
          style: FilledButton.styleFrom(
            backgroundColor: _red,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
        ),
      ),
    ),
  );

  String _categoryLabel(String value) => value.toUpperCase();
}
