import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../services/monthly_budget_service.dart';
import '../home/home_screen.dart';

class MonthlyBudgetScreen extends StatefulWidget {
  const MonthlyBudgetScreen({super.key, this.budgetService});

  final MonthlyBudgetService? budgetService;

  @override
  State<MonthlyBudgetScreen> createState() => _MonthlyBudgetScreenState();
}

class _MonthlyBudgetScreenState extends State<MonthlyBudgetScreen> {
  static const _red = Color(0xFFB52B1D);
  static const _ink = Color(0xFF302923);
  static const _muted = Color(0xFF93877E);
  static const _paper = Color(0xFFFFFDF9);
  static const _canvas = Color(0xFFFFF8F3);
  static const _border = Color(0xFFEDE3DB);
  static const _presets = [3000000, 5000000, 8000000, 10000000];

  final _formKey = GlobalKey<FormState>();
  late final _amountController = TextEditingController();
  late final _budgetService = widget.budgetService ?? MonthlyBudgetService();
  double _amount = 0;
  int _alertPercent = 80;
  bool _saving = false;
  bool _dragging = false;
  double _dragOffset = 0;
  String? _error;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  String _formatVnd(num value) =>
      value.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

  void _setAmount(num value) {
    setState(() {
      _amount = value.toDouble();
      _amountController.text = _formatVnd(value);
      _error = null;
    });
  }

  Future<void> _finish({required bool skip}) async {
    if (_saving) return;
    final value = _amountController.text.replaceAll('.', '').trim();
    final amount = double.tryParse(value);
    if (!skip && (amount == null || !amount.isFinite || amount <= 0)) {
      setState(() => _error = 'Vui lòng nhập hạn mức lớn hơn 0.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _budgetService.save(monthlyLimit: skip ? null : amount, alertPercent: _alertPercent);
      if (!mounted) return;
      Navigator.of(context)
          .pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const HomeScreen()), (_) => false);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Không lưu được hạn mức. Vui lòng thử lại.';
          _dragOffset = 0;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _handleSwipeUpdate(DragUpdateDetails details) {
    final width = MediaQuery.sizeOf(context).width;
    setState(() {
      _dragging = true;
      _dragOffset = (_dragOffset + details.delta.dx).clamp(-width, 0);
    });
  }

  void _handleSwipeEnd(DragEndDetails details) {
    final width = MediaQuery.sizeOf(context).width;
    final shouldAdvance = _dragOffset < -width * 0.22 || (details.primaryVelocity ?? 0) < -500;
    final hasAmount = double.tryParse(_amountController.text.replaceAll('.', '').trim()) != null && _amount > 0;
    setState(() {
      _dragging = false;
      _dragOffset = shouldAdvance && hasAmount ? -width : 0;
    });
    if (shouldAdvance) _finish(skip: false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _canvas,
    body: GestureDetector(
      onHorizontalDragUpdate: _handleSwipeUpdate,
      onHorizontalDragEnd: _handleSwipeEnd,
      child: AnimatedContainer(
        duration: _dragging ? Duration.zero : const Duration(milliseconds: 230),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(_dragOffset, 0, 0),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _topBar(),
                    const SizedBox(height: 12),
                    _formCard(),
                    const SizedBox(height: 9),
                    _periodNote(),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 46,
                      child: FilledButton(
                        onPressed: _saving ? null : () => _finish(skip: false),
                        style: FilledButton.styleFrom(
                          backgroundColor: _red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          elevation: 2,
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Bắt đầu  →', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ),
                    ),
                    TextButton(
                      onPressed: _saving ? null : () => _finish(skip: true),
                      child: const Text(
                        'Để sau',
                        style: TextStyle(fontFamily: AppFonts.mono, fontSize: 10, color: _muted),
                      ),
                    ),
                    const Divider(height: 8, color: _border),
                    const Center(
                      child: Text(
                        'SỔ HÓA ĐƠN · QUẢN LÝ NGÂN SÁCH CÁ NHÂN',
                        style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, letterSpacing: 0.7, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _topBar() => const Row(
    children: [
      Icon(Icons.circle, size: 7, color: _red),
      SizedBox(width: 6),
      Expanded(
        child: Text(
          'EXPENSESNAP · BƯỚC THIẾT LẬP 03/03',
          style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _muted),
        ),
      ),
      Text(
        '#REG-2024',
        style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _muted),
      ),
    ],
  );

  Widget _formCard() => Container(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
    decoration: BoxDecoration(
      color: _paper,
      border: Border.all(color: _border),
      borderRadius: BorderRadius.circular(7),
      boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 6, offset: Offset(0, 2))],
    ),
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  border: Border.all(color: _red),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: const Text(
                  'BƯỚC CUỐI',
                  style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _red),
                ),
              ),
              const Spacer(),
              const Text(
                'BỔ SUNG THÔNG TIN',
                style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _muted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Mỗi tháng bạn muốn chi tiêu\ntối đa bao nhiêu?',
            style: TextStyle(
              fontFamily: AppFonts.body,
              fontSize: 20,
              height: 1.25,
              fontWeight: FontWeight.bold,
              color: _ink,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Đặt hạn mức giúp bạn kiểm soát dòng tiền và nhận cảnh báo trước khi bị chi.',
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 11, height: 1.45, color: _muted),
          ),
          const SizedBox(height: 15),
          const Text(
            'HẠN MỨC DỰ KIẾN (VND)',
            style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _muted),
          ),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            inputFormatters: [_VndInputFormatter()],
            onChanged: (value) {
              setState(() {
                _amount = double.tryParse(value.replaceAll('.', '')) ?? 0;
                _error = null;
              });
            },
            style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 29, fontWeight: FontWeight.bold, color: _ink),
            decoration: const InputDecoration(
              suffixText: 'đ',
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 5),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFD8D0C8))),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: _red, width: 1.4)),
            ),
          ),
          const SizedBox(height: 9),
          const Text(
            'Gợi ý nhanh theo mức thu nhập:',
            style: TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _muted),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              for (var i = 0; i < _presets.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(child: _presetButton(_presets[i])),
              ],
            ],
          ),
          const SizedBox(height: 5),
          const Row(
            children: [
              Icon(Icons.info_outline, size: 10, color: _muted),
              SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Bạn có thể thay đổi bất cứ lúc nào trong Cá nhân.',
                  style: TextStyle(fontFamily: AppFonts.body, fontSize: 9, color: _muted),
                ),
              ),
            ],
          ),
          const Divider(height: 18, color: _border),
          const Text(
            'CẢNH BÁO KHI ĐÃ CHI',
            style: TextStyle(fontFamily: AppFonts.mono, fontSize: 10, fontWeight: FontWeight.bold, color: _ink),
          ),
          const SizedBox(height: 4),
          const Text(
            'Nhận thông báo khi chi tiêu chạm ngưỡng:',
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: _muted),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              for (final percent in const [70, 80, 90]) ...[
                if (percent > 70) const SizedBox(width: 6),
                Expanded(child: _thresholdButton(percent)),
              ],
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 9, color: _red),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _presetButton(int amount) {
    final selected = _amount == amount;
    return InkWell(
      onTap: _saving ? null : () => _setAmount(amount),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF5F1) : const Color(0xFFF8F3EE),
          border: Border.all(color: selected ? _red : _border),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(
          _formatVnd(amount),
          style: TextStyle(
            fontFamily: AppFonts.mono,
            fontSize: 8,
            fontWeight: FontWeight.bold,
            color: selected ? _red : _ink,
          ),
        ),
      ),
    );
  }

  Widget _thresholdButton(int percent) {
    final selected = _alertPercent == percent;
    final thresholdAmount = _amount * percent / 100;
    return InkWell(
      onTap: _saving ? null : () => setState(() => _alertPercent = percent),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF7EC) : _paper,
          border: Border.all(
            color: selected ? const Color(0xFFB77918) : const Color(0xFFD9CFC5),
            width: selected ? 1.2 : 0.8,
          ),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Column(
          children: [
            Text(
              '$percent%',
              style: TextStyle(
                fontFamily: AppFonts.mono,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: selected ? const Color(0xFF9A6213) : _ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _amount <= 0 ? '—' : '${_formatVnd(thresholdAmount)} đ',
              style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _periodNote() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
    decoration: BoxDecoration(
      color: const Color(0xFFF7F1EB),
      border: Border.all(color: _border),
      borderRadius: BorderRadius.circular(5),
    ),
    child: const Row(
      children: [
        Icon(Icons.calendar_today_outlined, size: 11, color: _muted),
        SizedBox(width: 6),
        Expanded(
          child: Text(
            'Kỳ tính: 01 hàng tháng',
            style: TextStyle(fontFamily: AppFonts.body, fontSize: 10, color: _muted),
          ),
        ),
        Text(
          'TỰ ĐỘNG LÀM MỚI',
          style: TextStyle(fontFamily: AppFonts.mono, fontSize: 8, color: _muted),
        ),
      ],
    ),
  );
}

class _VndInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final formatted = digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
