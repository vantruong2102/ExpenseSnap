import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/receipt_image_format.dart';
import '../../services/expense_service.dart';
import '../../widgets/receipt_image.dart';

class ManualExpenseScreen extends StatefulWidget {
  const ManualExpenseScreen({
    super.key,
    this.expenseService,
    this.expense,
    this.openCameraOnStart = false,
    this.initialReceiptImageBytes,
  });

  final ExpenseService? expenseService;
  final ExpenseEntry? expense;
  final bool openCameraOnStart;

  /// Ảnh hóa đơn vừa chụp / chọn ở màn quét, đính kèm sẵn vào khoản chi mới (EX-164, EX-165).
  final Uint8List? initialReceiptImageBytes;

  @override
  State<ManualExpenseScreen> createState() => _ManualExpenseScreenState();
}

class _ManualExpenseScreenState extends State<ManualExpenseScreen> {
  static const _categories = <(String, IconData, Color, Color)>[
    ('\u0102n u\u1ed1ng', Icons.restaurant_outlined, Color(0xFFFFF0DB), Color(0xFFAE5B20)),
    ('\u0110i l\u1ea1i', Icons.directions_bus_outlined, Color(0xFFE8F3F8), Color(0xFF326B88)),
    ('Mua s\u1eafm', Icons.shopping_bag_outlined, Color(0xFFF8EAF0), Color(0xFF9C4963)),
    ('H\u00f3a \u0111\u01a1n', Icons.receipt_long_outlined, Color(0xFFF0F1DF), Color(0xFF687331)),
    ('Gi\u1ea3i tr\u00ed', Icons.movie_outlined, Color(0xFFFCE9E5), Color(0xFFB84535)),
    ('Y t\u1ebf', Icons.local_hospital_outlined, Color(0xFFE5F3EC), Color(0xFF34775A)),
    ('Gi\u00e1o d\u1ee5c', Icons.menu_book_outlined, Color(0xFFE9EDF7), Color(0xFF4B628A)),
    ('Kh\u00e1c', Icons.more_horiz, Color(0xFFEFEEEB), Color(0xFF655F58)),
  ];

  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _locationController = TextEditingController();
  final _customCategoryController = TextEditingController();
  final _imagePicker = ImagePicker();
  late Uint8List? _receiptImageBytes = widget.initialReceiptImageBytes;
  bool _removeExistingReceiptImage = false;
  late final ExpenseService _expenseService = widget.expenseService ?? ExpenseService();
  DateTime _expenseDate = DateUtils.dateOnly(DateTime.now());
  String? _selectedCategory;
  String? _selectedPaymentMethod;
  bool _saving = false;

  bool get _isEditing => widget.expense != null;

  String? get _visibleExistingImageUrl {
    if (_removeExistingReceiptImage) return null;
    final url = widget.expense?.receiptImageUrl;
    return url?.isNotEmpty == true ? url : null;
  }

  @override
  void initState() {
    super.initState();
    final expense = widget.expense;
    if (widget.openCameraOnStart && expense != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickReceiptImage(ImageSource.camera);
      });
    }
    if (expense == null) return;
    _amountController.text = expense.amount.round().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    _noteController.text = expense.note;
    _locationController.text = expense.location ?? '';
    _selectedCategory = expense.categoryType;
    _selectedPaymentMethod = expense.paymentMethod;
    _expenseDate = DateUtils.dateOnly(expense.date);
    if (expense.categoryType == 'Khác') _customCategoryController.text = expense.category;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _locationController.dispose();
    _customCategoryController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) =>
      date.day.toString().padLeft(2, '0') + '/' + date.month.toString().padLeft(2, '0') + '/' + date.year.toString();

  Future<DateTime?> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: _isEditing ? DateTime(1900) : today.subtract(const Duration(days: 30)),
      lastDate: today,
      helpText: 'Chọn ngày chi',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    return selected;
  }

  bool _isValidDate(DateTime? date) {
    if (date == null) return false;
    final normalized = DateUtils.dateOnly(date);
    final today = DateUtils.dateOnly(DateTime.now());
    final earliestAllowed = today.subtract(const Duration(days: 30));
    return normalized == date && !normalized.isAfter(today) && (_isEditing || !normalized.isBefore(earliestAllowed));
  }

  void _removeReceiptImage() {
    setState(() {
      if (_receiptImageBytes != null) {
        _receiptImageBytes = null;
      } else {
        _removeExistingReceiptImage = true;
      }
    });
  }

  Future<void> _pickReceiptImage(ImageSource source) async {
    try {
      final image = await _imagePicker.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
      if (image == null) return;
      final bytes = await image.readAsBytes();
      ReceiptImageFormat.contentTypeOf(bytes);
      if (!mounted) return;
      setState(() => _receiptImageBytes = bytes);
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message.toString())),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể mở ảnh. Vui lòng thử lại.')),
        );
      }
    }
  }

  Future<void> _save() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (_selectedCategory == null) setState(() {});
    if (!isValid || _selectedCategory == null) return;

    setState(() => _saving = true);
    try {
      final amount = double.parse(_amountController.text.replaceAll('.', '').trim());
      final category = _selectedCategory == 'Kh\u00e1c' ? _customCategoryController.text.trim() : _selectedCategory!;
      if (_isEditing) {
        final expense = widget.expense!;
        await _expenseService.updateExpense(
          expenseId: expense.id,
          amount: amount,
          category: category,
          categoryType: _selectedCategory!,
          expenseDate: _expenseDate,
          note: _noteController.text,
          location: _locationController.text,
          paymentMethod: _selectedPaymentMethod,
          previousReceiptImageUrl: expense.receiptImageUrl,
          removeReceiptImage: _removeExistingReceiptImage,
          receiptImageBytes: _receiptImageBytes,
        );
      } else {
        await _expenseService.addExpense(
          amount: amount,
          category: category,
          categoryType: _selectedCategory!,
          expenseDate: _expenseDate,
          note: _noteController.text,
          location: _locationController.text,
          paymentMethod: _selectedPaymentMethod,
          receiptImageBytes: _receiptImageBytes,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      final isInputError =
          error is ArgumentError || error is StateError || error is ExpenseBudgetExceededException;
      final message = error is ExpenseBudgetExceededException
          ? error.message
          : isInputError
          ? error.toString().replaceFirst('Invalid argument(s): ', '')
          : error is ReceiptUploadException
          ? error.message
          : 'Không thể lưu khoản chi. Vui lòng kiểm tra kết nối và thử lại.';
      // EX-32: lỗi mạng/tải ảnh thì giữ nguyên dữ liệu đã nhập và cho phép thử lại
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          action: isInputError ? null : SnackBarAction(label: 'Thử lại', onPressed: _save),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _amountController.clear();
    _noteController.clear();
    _locationController.clear();
    _customCategoryController.clear();
    _receiptImageBytes = widget.initialReceiptImageBytes;
    _removeExistingReceiptImage = false;
    final expense = widget.expense;
    setState(() {
      _selectedCategory = expense?.categoryType;
      _selectedPaymentMethod = expense?.paymentMethod;
      _expenseDate = expense == null ? DateUtils.dateOnly(DateTime.now()) : DateUtils.dateOnly(expense.date);
      if (expense != null) {
        _amountController.text = expense.amount.round().toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
        _noteController.text = expense.note;
        _locationController.text = expense.location ?? '';
        if (expense.categoryType == 'Kh\u00e1c') _customCategoryController.text = expense.category;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(_isEditing ? 'Chỉnh sửa khoản chi' : 'Thêm khoản chi'),
        leading: IconButton(
          tooltip: 'Quay lại',
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _resetForm,
            child: Text(_isEditing ? 'HOÀN TÁC' : 'LÀM LẠI', style: AppTheme.monoLabel),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _paperCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(child: Text('PHIẾU THU-CHI · MỚI', style: AppTheme.monoLabel)),
                        Text(
                          _isEditing ? 'CHỈNH SỬA' : 'MỚI',
                          style: AppTheme.monoLabel.copyWith(color: AppColors.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _sectionLabel('SỐ TIỀN GIAO DỊCH'),
                    TextFormField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [ThousandsSeparatorInputFormatter()],
                      style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 24, fontWeight: FontWeight.bold),
                      decoration: const InputDecoration(hintText: '0', suffixText: '₫', errorMaxLines: 2),
                      validator: (value) {
                        final raw = (value ?? '').replaceAll('.', '').trim();
                        final amount = double.tryParse(raw);
                        if (raw.isEmpty) return 'Vui lòng nhập số tiền.';
                        if (!RegExp(r'^\d+$').hasMatch(raw) || amount == null || !amount.isFinite) {
                          return 'Số tiền phải là số hợp lệ.';
                        }
                        if (amount <= 0) return 'Số tiền phải lớn hơn 0.';
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(child: _sectionLabel('CHỌN DANH MỤC CHI TIÊU')),
                        Text('8 DANH MỤC', style: AppTheme.monoLabel.copyWith(fontSize: 9)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FormField<String>(
                      validator: (_) {
                        final selected = _selectedCategory;
                        final isSupported = _categories.any((category) => category.$1 == selected);
                        if (selected == null || selected.trim().isEmpty) return 'Vui lòng chọn danh mục.';
                        if (!isSupported) return 'Danh mục không được hỗ trợ.';
                        if (selected == 'Khác' && _customCategoryController.text.trim().isEmpty) {
                          return 'Vui lòng nhập tên danh mục.';
                        }
                        return null;
                      },
                      builder: (field) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _categories.length,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 0.95,
                            ),
                            itemBuilder: (context, index) {
                              final category = _categories[index];
                              final selected = _selectedCategory == category.$1;
                              return InkWell(
                                onTap: _saving
                                    ? null
                                    : () {
                                        setState(() => _selectedCategory = category.$1);
                                        field.didChange(category.$1);
                                      },
                                borderRadius: BorderRadius.circular(6),
                                child: Transform.rotate(
                                  angle: const [-0.035, 0.025, -0.02, 0.03, 0.025, -0.025, 0.02, -0.03][index],
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: category.$3,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: selected ? category.$4 : category.$4.withOpacity(0.35),
                                        width: selected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(category.$2, size: 18, color: category.$4),
                                        const SizedBox(height: 4),
                                        Text(
                                          category.$1,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          style: TextStyle(
                                            fontFamily: AppFonts.body,
                                            fontSize: 9,
                                            color: category.$4,
                                            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          if (_selectedCategory == 'Kh\u00e1c') ...[
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _customCategoryController,
                              maxLength: 40,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                hintText: 'Nh\u1eadp danh m\u1ee5c chi ti\u00eau b\u1ea1n mu\u1ed1n...',
                                prefixIcon: Icon(Icons.edit_outlined),
                              ),
                              validator: (value) {
                                if (_selectedCategory == 'Kh\u00e1c' && (value == null || value.trim().isEmpty)) {
                                  return 'Vui l\u00f2ng nh\u1eadp t\u00ean danh m\u1ee5c.';
                                }
                                return null;
                              },
                            ),
                          ],
                          if (field.hasError) ...[
                            const SizedBox(height: 6),
                            Text(
                              field.errorText!,
                              style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    _sectionLabel('NGÀY GHI SỔ'),
                    FormField<DateTime>(
                      initialValue: _expenseDate,
                      validator: (value) =>
                          _isValidDate(value) ? null : 'Ngày chi phải trong 30 ngày gần đây và không vượt quá hôm nay.',
                      builder: (field) => InkWell(
                        onTap: _saving
                            ? null
                            : () async {
                                final selected = await _pickDate();
                                if (selected == null || !mounted) return;
                                setState(() => _expenseDate = selected);
                                field.didChange(selected);
                              },
                        child: InputDecorator(
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(vertical: 14),
                            errorText: field.errorText,
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.textSecondary),
                              const SizedBox(width: 12),
                              Text(
                                _formatDate(field.value ?? _expenseDate),
                                style: const TextStyle(fontFamily: AppFonts.body),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    _sectionLabel('ĐỊA ĐIỂM / MÓN ĂN · KHÔNG BẮT BUỘC'),
                    TextFormField(
                      controller: _locationController,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        hintText: 'Ví dụ: Cơm Tấm Ba Ghiền',
                        prefixIcon: Icon(Icons.storefront_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _sectionLabel('PHƯƠNG THỨC THANH TOÁN · KHÔNG BẮT BUỘC'),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedPaymentMethod,
                      decoration: const InputDecoration(
                        hintText: 'Chọn phương thức thanh toán',
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Tiền mặt', child: Text('Tiền mặt')),
                        DropdownMenuItem(value: 'Chuyển khoản', child: Text('Chuyển khoản')),
                        DropdownMenuItem(value: 'Ví điện tử', child: Text('Ví điện tử')),
                        DropdownMenuItem(value: 'Thẻ ngân hàng', child: Text('Thẻ ngân hàng')),
                        DropdownMenuItem(value: 'Khác', child: Text('Khác')),
                      ],
                      onChanged: _saving ? null : (value) => setState(() => _selectedPaymentMethod = value),
                    ),
                    const SizedBox(height: 22),
                    _sectionLabel('GHI CHÚ GIAO DỊCH · KHÔNG BẮT BUỘC'),
                    TextFormField(
                      controller: _noteController,
                      maxLength: 500,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(hintText: 'Nhập ghi chú mô tả khoản chi...'),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(child: _sectionLabel('\u1ea2NH CH\u1ee8NG T\u1eea / H\u00d3A \u0110\u01a0N')),
                        Text(
                          _receiptImageBytes == null && _visibleExistingImageUrl == null
                              ? '0 T\u1ec6P'
                              : '1 T\u1ec6P \u0110\u00cdNH K\u00c8M',
                          style: AppTheme.monoLabel.copyWith(fontSize: 9),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildAttachmentTile(
                            label: 'Ch\u1ecdn t\u1eeb th\u01b0 vi\u1ec7n',
                            icon: Icons.photo_library_outlined,
                            onTap: () => _pickReceiptImage(ImageSource.gallery),
                            imageBytes: _receiptImageBytes,
                            imageUrl: _visibleExistingImageUrl,
                            onRemove: _receiptImageBytes != null || _visibleExistingImageUrl != null
                                ? _removeReceiptImage
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildAttachmentTile(
                            label: 'Ch\u1ee5p th\u00eam \u1ea3nh',
                            icon: Icons.add_a_photo_outlined,
                            onTap: () => _pickReceiptImage(ImageSource.camera),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  _saving
                      ? 'Đang lưu...'
                      : _isEditing
                      ? 'Cập nhật khoản chi'
                      : 'Lưu khoản chi',
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(false),
                  child: const Text('HỦY VÀ QUAY VỀ TRANG CHỦ', style: AppTheme.monoLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttachmentTile({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    Uint8List? imageBytes,
    String? imageUrl,
    VoidCallback? onRemove,
  }) => SizedBox(
    height: 128,
    child: InkWell(
      onTap: _saving ? null : onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF7),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: imageBytes == null && (imageUrl == null || imageUrl.isEmpty)
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: AppColors.primary, size: 24),
                  const SizedBox(height: 8),
                  Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11)),
                  const SizedBox(height: 4),
                  Text('JPG, PNG', style: AppTheme.monoLabel.copyWith(fontSize: 8)),
                ],
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  if (imageBytes != null)
                    Image.memory(imageBytes, fit: BoxFit.cover)
                  else
                    ReceiptImage(imageUrl: imageUrl!),
                  if (onRemove != null)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: Colors.black54,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'X\u00f3a \u1ea3nh',
                          visualDensity: VisualDensity.compact,
                          onPressed: onRemove,
                          icon: const Icon(Icons.close, color: Colors.white, size: 18),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    ),
  );

  Widget _paperCard({required Widget child}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.paper,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.cardBorder),
      boxShadow: AppTheme.cardShadow,
    ),
    child: child,
  );

  Widget _sectionLabel(String text) => Text(text, style: AppTheme.monoLabel.copyWith(fontSize: 9, letterSpacing: 0.6));
}

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const TextEditingValue();

    final formatted = digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    final cursor = newValue.selection.extentOffset.clamp(0, newValue.text.length);
    final digitsBeforeCursor = newValue.text.substring(0, cursor).replaceAll(RegExp(r'\D'), '').length;
    var formattedCursor = 0;
    var countedDigits = 0;
    while (formattedCursor < formatted.length && countedDigits < digitsBeforeCursor) {
      if (RegExp(r'\d').hasMatch(formatted[formattedCursor])) countedDigits++;
      formattedCursor++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formattedCursor),
    );
  }
}
