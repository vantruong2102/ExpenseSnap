import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../core/utils/receipt_image_format.dart';
import 'api_exception.dart';
import 'budget_alert_service.dart';
import 'receipt_service.dart';

class ExpenseEntry {
  const ExpenseEntry({
    required this.id,
    required this.amount,
    required this.category,
    required this.categoryType,
    required this.date,
    required this.note,
    this.receiptImageUrl,
    this.receiptImageAddedAt,
    this.createdAt,
    this.location,
    this.paymentMethod,
    this.receiptId,
  });

  final String id;
  final double amount;
  final String category;
  final String categoryType;
  final DateTime date;
  final String note;
  final String? receiptImageUrl;
  final DateTime? receiptImageAddedAt;
  final DateTime? createdAt;
  final String? location;
  final String? paymentMethod;

  /// Id hóa đơn ở receipt-service cũ (null nếu ảnh nằm trong Firebase Storage).
  final int? receiptId;

  factory ExpenseEntry.fromDocument(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final rawDate = data['expense_date'];
    final date = rawDate is Timestamp
        ? rawDate.toDate()
        : DateTime.tryParse(rawDate?.toString() ?? '') ?? DateTime.now();
    return ExpenseEntry(
      id: document.id,
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      category: data['category']?.toString() ?? '',
      categoryType: data['category_type']?.toString() ?? data['category']?.toString() ?? '',
      date: date,
      note: data['note']?.toString() ?? '',
      receiptImageUrl: data['receipt_image_url']?.toString(),
      receiptImageAddedAt: (data['receipt_image_added_at'] as Timestamp?)?.toDate(),
      createdAt: data['created_at'] is Timestamp ? (data['created_at'] as Timestamp).toDate() : null,
      location: data['location']?.toString(),
      paymentMethod: data['payment_method']?.toString(),
      receiptId: (data['receipt_id'] as num?)?.toInt(),
    );
  }
}

class ExpenseService {
  static const _supportedCategoryTypes = <String>{
    'Ăn uống',
    'Đi lại',
    'Mua sắm',
    'Hóa đơn',
    'Giải trí',
    'Y tế',
    'Giáo dục',
    'Khác',
  };

  ExpenseService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
    ReceiptService? receiptService,
    BudgetAlertService? budgetAlertService,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       // Ảnh hóa đơn lưu trong Firebase Storage; khởi tạo Storage khi cần.
       _storageProvider = storage == null ? (() => FirebaseStorage.instance) : (() => storage),
       _receiptService = receiptService ?? ReceiptService(),
       _budgetAlertService = budgetAlertService ?? BudgetAlertService();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FirebaseStorage Function() _storageProvider;
  final ReceiptService _receiptService;
  final BudgetAlertService _budgetAlertService;

  Future<List<ExpenseEntry>> listExpenses() async {
    final user = _auth.currentUser;
    if (user == null) return const [];

    final snapshot = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('expenses')
        .orderBy('expense_date', descending: true)
        .get();
    return snapshot.docs.map(ExpenseEntry.fromDocument).toList();
  }

  Future<void> addExpense({
    required double amount,
    required String category,
    String? categoryType,
    required DateTime expenseDate,
    String note = '',
    String? location,
    String? paymentMethod,
    Uint8List? receiptImageBytes,
    String? receiptImageContentType,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Vui lòng đăng nhập để lưu khoản chi.');
    if (!amount.isFinite || amount <= 0) throw ArgumentError('Số tiền phải là số hợp lệ lớn hơn 0.');
    final normalizedCategoryType = categoryType ?? category;
    if (!_supportedCategoryTypes.contains(normalizedCategoryType)) {
      throw ArgumentError('Danh mục không được hỗ trợ.');
    }
    if (category.trim().isEmpty) throw ArgumentError('Vui lòng nhập hoặc chọn danh mục chi tiêu.');
    if (normalizedCategoryType != 'Khác' && category != normalizedCategoryType) {
      throw ArgumentError('Danh mục không khớp với lựa chọn được hỗ trợ.');
    }
    final expenseDay = DateTime(expenseDate.year, expenseDate.month, expenseDate.day);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final earliestAllowedDate = todayDate.subtract(const Duration(days: 30));
    if (expenseDay.isBefore(earliestAllowedDate) || expenseDay.isAfter(todayDate)) {
      throw ArgumentError('Ngày chi phải trong 30 ngày gần đây và không vượt quá hôm nay.');
    }

    await _checkMonthlyBudget(user.uid, expenseDay, amount);

    final expenseRef = _firestore.collection('users').doc(user.uid).collection('expenses').doc();
    // Tải ảnh vào Firebase Storage trước khi ghi khoản chi.
    final imageContentType = receiptImageBytes == null ? null : ReceiptImageFormat.contentTypeOf(receiptImageBytes);
    final imageRef = receiptImageBytes == null ? null : _newReceiptImageRef(user.uid, expenseRef.id);
    final receiptImageUrl = imageRef == null
        ? null
        : await _uploadReceiptImage(imageRef, receiptImageBytes!, imageContentType!);

    await _deleteStorageImageIfWriteFails(
      imageRef,
      expenseRef.set({
        'amount': amount,
        'category': category,
        'category_type': normalizedCategoryType,
        'expense_date': Timestamp.fromDate(expenseDay),
        'note': note.trim(),
        'location': (location?.trim().isEmpty ?? true) ? null : location!.trim(),
        'payment_method': paymentMethod,
        'receipt_id': null,
        'receipt_image_url': receiptImageUrl,
        if (receiptImageUrl != null) 'receipt_image_added_at': FieldValue.serverTimestamp(),
        'created_at': FieldValue.serverTimestamp(),
      }),
    );
  }

  Future<void> _checkMonthlyBudget(String userId, DateTime expenseDate, double attemptedAmount) async {
    final userRef = _firestore.collection('users').doc(userId);
    final userSnapshot = await userRef.get();
    final limit = (userSnapshot.data()?['monthly_budget'] as num?)?.toDouble();
    if (limit == null || !limit.isFinite || limit <= 0) return;

    final monthStart = DateTime(expenseDate.year, expenseDate.month);
    final nextMonth = DateTime(expenseDate.year, expenseDate.month + 1);
    final expenseSnapshot = await userRef
        .collection('expenses')
        .where('expense_date', isGreaterThanOrEqualTo: Timestamp.fromDate(monthStart))
        .where('expense_date', isLessThan: Timestamp.fromDate(nextMonth))
        .get();
    final currentTotal = expenseSnapshot.docs.fold<double>(
      0,
      (total, document) => total + ((document.data()['amount'] as num?)?.toDouble() ?? 0),
    );
    if (currentTotal + attemptedAmount <= limit) return;

    BudgetAlertResult? alertResult;
    try {
      alertResult = await _budgetAlertService.sendExceededAlert(
        monthlyLimit: limit,
        currentTotal: currentTotal,
        attemptedAmount: attemptedAmount,
        month: '${expenseDate.year.toString().padLeft(4, '0')}-${expenseDate.month.toString().padLeft(2, '0')}',
      );
    } catch (error) {
      debugPrint('Không gửi được cảnh báo vượt hạn mức: $error');
    }
    throw ExpenseBudgetExceededException(
      monthlyLimit: limit,
      currentTotal: currentTotal,
      attemptedAmount: attemptedAmount,
      emailSent: alertResult?.sent ?? false,
      emailAlreadySent: alertResult?.alreadySent ?? false,
      alertRecipient: alertResult?.recipient,
    );
  }

  Future<void> _checkMonthlyBudget(String userId, DateTime expenseDate, double attemptedAmount) async {
    final userRef = _firestore.collection('users').doc(userId);
    final userSnapshot = await userRef.get();
    final limit = (userSnapshot.data()?['monthly_budget'] as num?)?.toDouble();
    if (limit == null || !limit.isFinite || limit <= 0) return;

    final monthStart = DateTime(expenseDate.year, expenseDate.month);
    final nextMonth = DateTime(expenseDate.year, expenseDate.month + 1);
    final expenseSnapshot = await userRef
        .collection('expenses')
        .where('expense_date', isGreaterThanOrEqualTo: Timestamp.fromDate(monthStart))
        .where('expense_date', isLessThan: Timestamp.fromDate(nextMonth))
        .get();
    final currentTotal = expenseSnapshot.docs.fold<double>(
      0,
      (total, document) => total + ((document.data()['amount'] as num?)?.toDouble() ?? 0),
    );
    if (currentTotal + attemptedAmount <= limit) return;

    BudgetAlertResult? alertResult;
    try {
      alertResult = await _budgetAlertService.sendExceededAlert(
        monthlyLimit: limit,
        currentTotal: currentTotal,
        attemptedAmount: attemptedAmount,
        month: '${expenseDate.year.toString().padLeft(4, '0')}-${expenseDate.month.toString().padLeft(2, '0')}',
      );
    } catch (_) {
      // Vẫn chặn lưu khoản chi nếu email/backend đang lỗi.
    }
    throw ExpenseBudgetExceededException(
      monthlyLimit: limit,
      currentTotal: currentTotal,
      attemptedAmount: attemptedAmount,
      emailSent: alertResult?.sent ?? false,
      emailAlreadySent: alertResult?.alreadySent ?? false,
      alertRecipient: alertResult?.recipient,
    );
  }

  Future<void> updateExpense({
    required String expenseId,
    required double amount,
    required String category,
    required String categoryType,
    required DateTime expenseDate,
    String note = '',
    String? location,
    String? paymentMethod,
    String? previousReceiptImageUrl,
    bool removeReceiptImage = false,
    Uint8List? receiptImageBytes,
    String? receiptImageContentType,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Vui lòng đăng nhập để cập nhật khoản chi.');
    if (!amount.isFinite || amount <= 0) throw ArgumentError('Số tiền phải lớn hơn 0.');
    if (!_supportedCategoryTypes.contains(categoryType)) {
      throw ArgumentError('Danh mục không được hỗ trợ.');
    }
    if (category.trim().isEmpty) throw ArgumentError('Vui lòng nhập hoặc chọn danh mục chi tiêu.');
    if (categoryType != 'Khác' && category != categoryType) {
      throw ArgumentError('Danh mục không khớp với lựa chọn được hỗ trợ.');
    }

    final expenseDay = DateTime(expenseDate.year, expenseDate.month, expenseDate.day);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    if (expenseDay.isAfter(todayDate)) throw ArgumentError('Ngày chi không được ở tương lai.');

    final expenseRef = _firestore.collection('users').doc(user.uid).collection('expenses').doc(expenseId);
    // Tải ảnh mới vào Firebase Storage trước; lỗi thì khoản chi giữ nguyên.
    final imageContentType = receiptImageBytes == null ? null : ReceiptImageFormat.contentTypeOf(receiptImageBytes);
    final newImageRef = receiptImageBytes == null ? null : _newReceiptImageRef(user.uid, expenseId);
    final newImageUrl = newImageRef == null
        ? null
        : await _uploadReceiptImage(newImageRef, receiptImageBytes!, imageContentType!);
    final keepPrevious = newImageUrl == null && !removeReceiptImage;
    final receiptImageUrl = newImageUrl ?? (keepPrevious ? previousReceiptImageUrl : null);
    final receiptId = keepPrevious ? ReceiptService.receiptIdFromImageUrl(previousReceiptImageUrl) : null;

    await _deleteStorageImageIfWriteFails(
      newImageRef,
      expenseRef.update({
        'amount': amount,
        'category': category.trim(),
        'category_type': categoryType,
        'expense_date': Timestamp.fromDate(expenseDay),
        'note': note.trim(),
        'location': (location?.trim().isEmpty ?? true) ? null : location!.trim(),
        'payment_method': paymentMethod,
        'receipt_id': receiptId,
        'receipt_image_url': receiptImageUrl,
        if (!keepPrevious)
          'receipt_image_added_at': newImageUrl == null ? FieldValue.delete() : FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      }),
    );

    // Ảnh cũ bị thay hoặc bị bỏ: xóa sau khi khoản chi đã cập nhật, lỗi thì chỉ ghi log (không chặn người dùng)
    if (!keepPrevious && previousReceiptImageUrl != null && previousReceiptImageUrl.isNotEmpty) {
      await _deletePreviousImageQuietly(previousReceiptImageUrl);
    }
  }

  /// Xóa khoản chi cùng ảnh đính kèm (Firebase Storage hoặc receipt-service cũ).
  ///
  /// Xóa ảnh TRƯỚC rồi mới xóa khoản chi, để không bao giờ còn ảnh mồ côi:
  /// - Xóa ảnh lỗi (mất mạng, máy chủ lỗi): ném [ReceiptDeleteException], khoản chi giữ nguyên, gọi lại để thử lại.
  /// - Ảnh đã không còn (404): coi như đã xóa, tiếp tục xóa khoản chi.
  /// - Ảnh trong Firebase Storage: xóa trước khi xóa bản ghi khoản chi.
  /// Khoản chi không tồn tại (đã bị xóa) thì không làm gì. Chưa đăng nhập: [StateError].
  ///
  /// Giao diện xóa (nút + hộp thoại xác nhận) thuộc US-11 (EX-26); màn Giao dịch gọi hàm này khi vuốt để xóa.
  /// Dữ liệu ảnh được đọc lại từ Firestore theo [ExpenseEntry.id], không dùng bản [expense] có thể đã cũ.
  Future<void> deleteExpense(ExpenseEntry expense) async {
    final expenseId = expense.id;
    final user = _auth.currentUser;
    if (user == null) throw StateError('Vui lòng đăng nhập để xóa khoản chi.');

    final expenseRef = _firestore.collection('users').doc(user.uid).collection('expenses').doc(expenseId);
    final snapshot = await expenseRef.get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return;

    final imageUrl = data['receipt_image_url']?.toString();
    final receiptId = (data['receipt_id'] as num?)?.toInt() ?? ReceiptService.receiptIdFromImageUrl(imageUrl);
    if (receiptId != null) {
      try {
        await _receiptService.deleteReceipt(receiptId);
      } on ApiException catch (error) {
        debugPrint('Không xóa được hóa đơn #$receiptId của khoản chi $expenseId: $error');
        throw ReceiptDeleteException(error.message);
      }
    } else if (imageUrl != null && imageUrl.isNotEmpty) {
      try {
        await _storageProvider().refFromURL(imageUrl).delete();
      } on FirebaseException catch (error) {
        if (error.code != 'object-not-found') {
          throw ReceiptDeleteException(error.message ?? 'Không xóa được ảnh trong Firebase Storage.');
        }
      }
    }

    await expenseRef.delete();
  }

  /// US-17 (EX-33): dọn ảnh hóa đơn mồ côi (khoản chi đã bị xóa nhưng ảnh còn, ví dụ xóa ảnh cũ thất bại).
  ///
  /// Lấy danh sách khoản chi từ máy chủ (không dùng bộ nhớ đệm offline, tránh xóa nhầm ảnh của khoản chi
  /// chưa đồng bộ về máy) rồi gửi cho receipt-service đối chiếu. Trả về số ảnh đã xóa; lỗi được ném ra.
  Future<int> cleanupOrphanReceipts() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Vui lòng đăng nhập để dọn ảnh hóa đơn.');

    final snapshot = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('expenses')
        .get(const GetOptions(source: Source.server));
    final deleted = await _receiptService.reconcileReceipts(snapshot.docs.map((doc) => doc.id).toList());
    if (deleted > 0) debugPrint('Đã dọn $deleted ảnh hóa đơn mồ côi.');
    return deleted;
  }

  Reference _newReceiptImageRef(String userId, String expenseId) {
    final imageId = _firestore.collection('users').doc(userId).collection('expenses').doc().id;
    return _storageProvider().ref('users/$userId/expenses/$expenseId/receipt_$imageId');
  }

  Future<String> _uploadReceiptImage(Reference imageRef, Uint8List bytes, String contentType) async {
    try {
      await imageRef.putData(bytes, SettableMetadata(contentType: contentType));
      return await imageRef.getDownloadURL();
    } on FirebaseException catch (error) {
      try {
        await imageRef.delete();
      } catch (cleanupError) {
        debugPrint('Không dọn được ảnh Storage tải lên lỗi: $cleanupError');
      }
      throw ReceiptUploadException(error.message ?? 'Không tải được ảnh lên Firebase Storage.');
    }
  }

  /// Firestore ghi thất bại sau khi upload: dọn ảnh vừa tải lên để tránh file mồ côi.
  Future<void> _deleteStorageImageIfWriteFails(Reference? imageRef, Future<void> write) async {
    try {
      await write;
    } catch (_) {
      if (imageRef != null) {
        try {
          await imageRef.delete();
        } catch (error) {
          debugPrint('Không dọn được ảnh Storage sau khi lưu khoản chi lỗi: $error');
        }
      }
      rethrow;
    }
  }

  Future<void> _deletePreviousImageQuietly(String imageUrl) async {
    try {
      final receiptId = ReceiptService.receiptIdFromImageUrl(imageUrl);
      if (receiptId != null) {
        await _receiptService.deleteReceipt(receiptId);
      } else {
        // Ảnh cũ lưu ở Firebase Storage (trước EX-32)
        await _storageProvider().refFromURL(imageUrl).delete();
      }
    } catch (error) {
      debugPrint('Không xóa được ảnh hóa đơn cũ ($imageUrl): $error');
    }
  }
}

class ExpenseBudgetExceededException implements Exception {
  const ExpenseBudgetExceededException({
    required this.monthlyLimit,
    required this.currentTotal,
    required this.attemptedAmount,
    required this.emailSent,
    required this.emailAlreadySent,
    this.alertRecipient,
  });

  final double monthlyLimit;
  final double currentTotal;
  final double attemptedAmount;
  final bool emailSent;
  final bool emailAlreadySent;
  final String? alertRecipient;

  String get message {
    final monthTotal = currentTotal + attemptedAmount;
    return 'Không thể lưu khoản chi: tổng chi tháng sẽ là ${_formatVnd(monthTotal)}, '
        'vượt hạn mức ${_formatVnd(monthlyLimit)}.';
  }

  static String _formatVnd(double amount) =>
      '${amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')} đ';
}

/// Tải ảnh hóa đơn lên thất bại (mất mạng, máy chủ lỗi...); khoản chi chưa được lưu, có thể thử lại.
class ReceiptUploadException implements Exception {
  const ReceiptUploadException(this.detail);

  final String detail;

  String get message => 'Không tải được ảnh hóa đơn. $detail';

  @override
  String toString() => message;
}

/// Xóa ảnh hóa đơn thất bại nên khoản chi CHƯA bị xóa (không để lại ảnh mồ côi); có thể thử lại.
class ReceiptDeleteException implements Exception {
  const ReceiptDeleteException(this.detail);

  final String detail;

  String get message => 'Không xóa được ảnh hóa đơn nên chưa xóa khoản chi. $detail';

  @override
  String toString() => message;
}
