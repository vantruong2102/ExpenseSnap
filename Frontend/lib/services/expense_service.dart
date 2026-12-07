import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../models/receipt.dart';
import 'api_exception.dart';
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
  final DateTime? createdAt;
  final String? location;
  final String? paymentMethod;

  /// Id hóa đơn ở receipt-service (null nếu không có ảnh hoặc ảnh cũ lưu ở Firebase Storage).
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
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       // Ảnh mới lưu ở receipt-service (EX-32). Firebase Storage chỉ còn dùng để xóa ảnh cũ, nên lấy instance khi cần
       _storageProvider = storage == null ? (() => FirebaseStorage.instance) : (() => storage),
       _receiptService = receiptService ?? ReceiptService();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FirebaseStorage Function() _storageProvider;
  final ReceiptService _receiptService;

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

    final expenseRef = _firestore.collection('users').doc(user.uid).collection('expenses').doc();
    // EX-32: ảnh tải lên receipt-service trước, gắn với id khoản chi; lỗi thì chưa ghi gì vào Firestore
    final receipt = receiptImageBytes == null
        ? null
        : await _uploadReceiptImage(receiptImageBytes, receiptImageContentType, expenseRef.id);

    await _deleteReceiptIfWriteFails(receipt, expenseRef.set({
      'amount': amount,
      'category': category,
      'category_type': normalizedCategoryType,
      'expense_date': Timestamp.fromDate(expenseDay),
      'note': note.trim(),
      'location': (location?.trim().isEmpty ?? true) ? null : location!.trim(),
      'payment_method': paymentMethod,
      'receipt_id': receipt?.id,
      'receipt_image_url': receipt == null ? null : _imagePathOf(receipt),
      'created_at': FieldValue.serverTimestamp(),
    }));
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
    // EX-32: ảnh mới tải lên receipt-service trước; lỗi thì khoản chi giữ nguyên
    final newReceipt = receiptImageBytes == null
        ? null
        : await _uploadReceiptImage(receiptImageBytes, receiptImageContentType, expenseId);
    final keepPrevious = newReceipt == null && !removeReceiptImage;
    final receiptImageUrl = newReceipt != null
        ? _imagePathOf(newReceipt)
        : (keepPrevious ? previousReceiptImageUrl : null);
    final receiptId = newReceipt?.id ?? (keepPrevious ? ReceiptService.receiptIdFromImageUrl(previousReceiptImageUrl) : null);

    await _deleteReceiptIfWriteFails(newReceipt, expenseRef.update({
      'amount': amount,
      'category': category.trim(),
      'category_type': categoryType,
      'expense_date': Timestamp.fromDate(expenseDay),
      'note': note.trim(),
      'location': (location?.trim().isEmpty ?? true) ? null : location!.trim(),
      'payment_method': paymentMethod,
      'receipt_id': receiptId,
      'receipt_image_url': receiptImageUrl,
      'updated_at': FieldValue.serverTimestamp(),
    }));

    // Ảnh cũ bị thay hoặc bị bỏ: xóa sau khi khoản chi đã cập nhật, lỗi thì chỉ ghi log (không chặn người dùng)
    if (!keepPrevious && previousReceiptImageUrl != null && previousReceiptImageUrl.isNotEmpty) {
      await _deletePreviousImageQuietly(previousReceiptImageUrl);
    }
  }

  Future<void> deleteExpense(ExpenseEntry expense) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Vui lòng đăng nhập để xóa khoản chi.');

    await _firestore.collection('users').doc(user.uid).collection('expenses').doc(expense.id).delete();

    final imageUrl = expense.receiptImageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      // Ảnh ở receipt-service (EX-32) hoặc Firebase Storage cũ; lỗi chỉ ghi log vì khoản chi đã xóa
      await _deletePreviousImageQuietly(imageUrl);
    }
  }

  Future<Receipt> _uploadReceiptImage(Uint8List bytes, String? contentType, String expenseId) async {
    try {
      return await _receiptService.uploadReceiptBytes(bytes, contentType: contentType, expenseId: expenseId);
    } on ApiException catch (error) {
      throw ReceiptUploadException(error.message);
    }
  }

  String _imagePathOf(Receipt receipt) => receipt.imagePath ?? ReceiptService.imagePathFor(receipt.id);

  /// Ghi Firestore thất bại sau khi ảnh đã tải lên: xóa ảnh vừa tải để không để lại dữ liệu rác.
  Future<void> _deleteReceiptIfWriteFails(Receipt? receipt, Future<void> write) async {
    try {
      await write;
    } catch (_) {
      if (receipt != null) {
        try {
          await _receiptService.deleteReceipt(receipt.id);
        } catch (error) {
          debugPrint('Không xóa được hóa đơn #${receipt.id} sau khi lưu khoản chi lỗi: $error');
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

/// Tải ảnh hóa đơn lên thất bại (mất mạng, máy chủ lỗi...); khoản chi chưa được lưu, có thể thử lại.
class ReceiptUploadException implements Exception {
  const ReceiptUploadException(this.detail);

  final String detail;

  String get message => 'Không tải được ảnh hóa đơn. $detail';

  @override
  String toString() => message;
}
