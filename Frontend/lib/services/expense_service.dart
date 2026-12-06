import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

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

  ExpenseService({FirebaseAuth? auth, FirebaseFirestore? firestore, FirebaseStorage? storage})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance,
      _storage = storage ?? FirebaseStorage.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;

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
    String? receiptImageUrl;
    if (receiptImageBytes != null) {
      final imageRef = _storage.ref('users/' + user.uid + '/expenses/' + expenseRef.id + '/receipt');
      await imageRef.putData(receiptImageBytes, SettableMetadata(contentType: receiptImageContentType ?? 'image/jpeg'));
      receiptImageUrl = await imageRef.getDownloadURL();
    }

    await expenseRef.set({
      'amount': amount,
      'category': category,
      'category_type': normalizedCategoryType,
      'expense_date': Timestamp.fromDate(expenseDay),
      'note': note.trim(),
      'location': (location?.trim().isEmpty ?? true) ? null : location!.trim(),
      'payment_method': paymentMethod,
      'receipt_image_url': receiptImageUrl,
      'created_at': FieldValue.serverTimestamp(),
    });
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
    final imageRef = _storage.ref('users/${user.uid}/expenses/$expenseId/receipt');
    String? receiptImageUrl = previousReceiptImageUrl;

    if (receiptImageBytes != null) {
      await imageRef.putData(receiptImageBytes, SettableMetadata(contentType: receiptImageContentType ?? 'image/jpeg'));
      receiptImageUrl = await imageRef.getDownloadURL();
    } else if (removeReceiptImage) {
      receiptImageUrl = null;
    }

    await expenseRef.update({
      'amount': amount,
      'category': category.trim(),
      'category_type': categoryType,
      'expense_date': Timestamp.fromDate(expenseDay),
      'note': note.trim(),
      'location': (location?.trim().isEmpty ?? true) ? null : location!.trim(),
      'payment_method': paymentMethod,
      'receipt_image_url': receiptImageUrl,
      'updated_at': FieldValue.serverTimestamp(),
    });

    if (removeReceiptImage && receiptImageBytes == null && previousReceiptImageUrl != null) {
      try {
        await _storage.refFromURL(previousReceiptImageUrl).delete();
      } on FirebaseException {
        // The Firestore record is already updated; a missing image needs no further action.
      }
    }
  }

  Future<void> deleteExpense({required String expenseId, String? receiptImageUrl}) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Vui lòng đăng nhập để xóa khoản chi.');

    await _firestore.collection('users').doc(user.uid).collection('expenses').doc(expenseId).delete();

    if (receiptImageUrl != null && receiptImageUrl.isNotEmpty) {
      try {
        await _storage.refFromURL(receiptImageUrl).delete();
      } on FirebaseException {
        // The expense is deleted; ignore a missing or already-removed image.
      }
    }
  }

}
