import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/receipt.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/expense_service.dart';
import 'package:frontend/services/receipt_service.dart';
// ignore: depend_on_referenced_packages
import 'package:mock_exceptions/mock_exceptions.dart';

const _uid = 'firebase-uid-1';

/// receipt-service giả: ghi lại các lần tải lên / xóa, không gọi mạng.
class _FakeReceiptService extends ReceiptService {
  _FakeReceiptService({this.uploadError, this.onUpload});

  final ApiException? uploadError;
  final void Function(String? expenseId)? onUpload;
  final uploadedExpenseIds = <String?>[];
  final deletedIds = <int>[];
  int _nextId = 7;

  @override
  Future<Receipt> uploadReceiptBytes(Uint8List bytes, {String? filename, String? contentType, String? expenseId}) async {
    if (uploadError != null) throw uploadError!;
    uploadedExpenseIds.add(expenseId);
    onUpload?.call(expenseId);
    final id = _nextId++;
    return Receipt(
      id: id,
      imageUrl: 'http://127.0.0.1:8000/media/receipts/1/$id.jpg',
      imagePath: '/api/receipts/$id/image/',
      expenseId: expenseId ?? '',
      createdAt: DateTime(2026, 12, 6),
    );
  }

  @override
  Future<void> deleteReceipt(int receiptId) async => deletedIds.add(receiptId);
}

void main() {
  final imageBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);
  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;

  CollectionReference<Map<String, dynamic>> expenses() =>
      firestore.collection('users').doc(_uid).collection('expenses');

  ExpenseService serviceWith(_FakeReceiptService receipts) =>
      ExpenseService(auth: auth, firestore: firestore, receiptService: receipts);

  Future<void> addLunch(ExpenseService service, {Uint8List? image}) => service.addExpense(
    amount: 45000,
    category: 'Ăn uống',
    expenseDate: DateTime.now(),
    note: 'Cơm trưa',
    receiptImageBytes: image,
    receiptImageContentType: image == null ? null : 'image/jpeg',
  );

  setUp(() {
    firestore = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: _uid, email: 'tri@example.com'));
  });

  group('addExpense với ảnh hóa đơn (EX-32)', () {
    test('tải ảnh lên receipt-service và lưu receipt_id, receipt_image_url vào khoản chi', () async {
      final receipts = _FakeReceiptService();

      await addLunch(serviceWith(receipts), image: imageBytes);

      final docs = (await expenses().get()).docs;
      expect(docs, hasLength(1));
      // Ảnh được gắn đúng với id document khoản chi
      expect(receipts.uploadedExpenseIds, [docs.single.id]);
      expect(docs.single.data()['receipt_id'], 7);
      expect(docs.single.data()['receipt_image_url'], '/api/receipts/7/image/');

      final entry = (await serviceWith(receipts).listExpenses()).single;
      expect(entry.receiptId, 7);
      expect(entry.receiptImageUrl, '/api/receipts/7/image/');
    });

    test('khoản chi không có ảnh thì không gọi receipt-service', () async {
      final receipts = _FakeReceiptService();

      await addLunch(serviceWith(receipts));

      final data = (await expenses().get()).docs.single.data();
      expect(receipts.uploadedExpenseIds, isEmpty);
      expect(data['receipt_id'], isNull);
      expect(data['receipt_image_url'], isNull);
    });

    test('tải ảnh thất bại: báo lỗi tiếng Việt, không lưu khoản chi, thử lại được', () async {
      final failing = _FakeReceiptService(uploadError: ApiException.network);

      await expectLater(
        addLunch(serviceWith(failing), image: imageBytes),
        throwsA(isA<ReceiptUploadException>().having((e) => e.message, 'message', startsWith('Không tải được ảnh'))),
      );
      expect((await expenses().get()).docs, isEmpty);

      // Thử lại khi mạng ổn định
      await addLunch(serviceWith(_FakeReceiptService()), image: imageBytes);
      expect((await expenses().get()).docs, hasLength(1));
    });

    test('ghi Firestore thất bại sau khi đã tải ảnh: xóa ảnh vừa tải, không để dữ liệu rác', () async {
      late _FakeReceiptService receipts;
      receipts = _FakeReceiptService(
        onUpload: (expenseId) => whenCalling(Invocation.method(#set, null))
            .on(expenses().doc(expenseId))
            .thenThrow(FirebaseException(plugin: 'cloud_firestore', code: 'unavailable')),
      );

      await expectLater(addLunch(serviceWith(receipts), image: imageBytes), throwsA(isA<FirebaseException>()));

      expect(receipts.deletedIds, [7]);
      expect((await expenses().get()).docs, isEmpty);
    });

    test('ảnh chỉ thuộc về người đang đăng nhập: chưa đăng nhập thì không tải ảnh', () async {
      auth = MockFirebaseAuth(signedIn: false);
      final receipts = _FakeReceiptService();

      await expectLater(addLunch(serviceWith(receipts), image: imageBytes), throwsA(isA<StateError>()));
      expect(receipts.uploadedExpenseIds, isEmpty);
    });
  });

  group('updateExpense với ảnh hóa đơn (EX-32)', () {
    Future<String> seedWithReceipt(_FakeReceiptService receipts) async {
      await addLunch(serviceWith(receipts), image: imageBytes);
      return (await expenses().get()).docs.single.id;
    }

    Future<void> update(
      ExpenseService service,
      String id, {
      Uint8List? image,
      bool remove = false,
      String? previous = '/api/receipts/7/image/',
    }) => service.updateExpense(
      expenseId: id,
      amount: 50000,
      category: 'Ăn uống',
      categoryType: 'Ăn uống',
      expenseDate: DateTime.now(),
      previousReceiptImageUrl: previous,
      removeReceiptImage: remove,
      receiptImageBytes: image,
      receiptImageContentType: image == null ? null : 'image/jpeg',
    );

    test('thay ảnh: lưu ảnh mới rồi xóa ảnh cũ', () async {
      final receipts = _FakeReceiptService();
      final id = await seedWithReceipt(receipts);

      await update(serviceWith(receipts), id, image: imageBytes);

      final data = (await expenses().doc(id).get()).data()!;
      expect(receipts.uploadedExpenseIds, [id, id]);
      expect(data['receipt_id'], 8);
      expect(data['receipt_image_url'], '/api/receipts/8/image/');
      expect(receipts.deletedIds, [7]);
    });

    test('giữ ảnh cũ khi chỉ sửa thông tin khác', () async {
      final receipts = _FakeReceiptService();
      final id = await seedWithReceipt(receipts);

      await update(serviceWith(receipts), id);

      final data = (await expenses().doc(id).get()).data()!;
      expect(data['amount'], 50000);
      expect(data['receipt_id'], 7);
      expect(data['receipt_image_url'], '/api/receipts/7/image/');
      expect(receipts.deletedIds, isEmpty);
    });

    test('bỏ ảnh: xóa liên kết trong khoản chi và xóa hóa đơn', () async {
      final receipts = _FakeReceiptService();
      final id = await seedWithReceipt(receipts);

      await update(serviceWith(receipts), id, remove: true);

      final data = (await expenses().doc(id).get()).data()!;
      expect(data['receipt_id'], isNull);
      expect(data['receipt_image_url'], isNull);
      expect(receipts.deletedIds, [7]);
    });

    test('tải ảnh mới thất bại: khoản chi giữ nguyên ảnh cũ', () async {
      final id = await seedWithReceipt(_FakeReceiptService());

      await expectLater(
        update(serviceWith(_FakeReceiptService(uploadError: ApiException.network)), id, image: imageBytes),
        throwsA(isA<ReceiptUploadException>()),
      );

      final data = (await expenses().doc(id).get()).data()!;
      expect(data['amount'], 45000);
      expect(data['receipt_id'], 7);
    });
  });
}
