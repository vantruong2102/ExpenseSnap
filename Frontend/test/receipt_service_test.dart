import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/app_user.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/auth_service.dart';
import 'package:frontend/services/receipt_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _RenewingAuthService extends AuthService {
  _RenewingAuthService({required super.session});

  int renewCount = 0;

  @override
  Future<AppUser> signInToBackend({String? fullName, bool forceRefresh = false}) async {
    renewCount++;
    AuthSession.instance.accessToken = 'fresh';
    return const AppUser(id: 1, email: 'tri@example.com', fullName: 'Tri');
  }
}

Map<String, dynamic> _receiptJson({int id = 7, String expenseId = 'exp1'}) => {
  'id': id,
  'image': 'http://127.0.0.1:8000/media/receipts/1/a.jpg',
  'image_path': '/api/receipts/$id/image/',
  'expense_id': expenseId,
  'created_at': '2026-12-06T10:00:00+07:00',
};

void main() {
  final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);
  late AuthSession session;

  setUp(() {
    session = AuthSession.instance
      ..clear()
      ..accessToken = 'token';
  });

  tearDown(() => AuthSession.instance.clear());

  group('ReceiptService.uploadReceiptBytes (EX-32)', () {
    test('sends image with expense_id and JWT, returns protected image path', () async {
      late http.Request sent;
      final client = MockClient((request) async {
        sent = request;
        return http.Response(jsonEncode(_receiptJson()), 201);
      });

      final receipt = await ReceiptService(client: client, session: session)
          .uploadReceiptBytes(bytes, contentType: 'image/jpeg', expenseId: 'exp1');

      expect(sent.method, 'POST');
      expect(sent.url.path, '/api/receipts/');
      expect(sent.headers['Authorization'], 'Bearer token');
      final body = latin1.decode(sent.bodyBytes);
      expect(body, contains('name="expense_id"'));
      expect(body, contains('exp1'));
      expect(body, contains('filename="receipt.jpg"'));
      expect(receipt.id, 7);
      expect(receipt.expenseId, 'exp1');
      expect(receipt.imagePath, '/api/receipts/7/image/');
    });

    test('network failure becomes a Vietnamese ApiException', () async {
      final client = MockClient((_) async => throw http.ClientException('offline'));

      expect(
        () => ReceiptService(client: client, session: session).uploadReceiptBytes(bytes, expenseId: 'exp1'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', ApiException.network.message)),
      );
    });

    test('server validation error is surfaced', () async {
      final client = MockClient(
        (_) async => http.Response.bytes(utf8.encode(jsonEncode({'image': ['Ảnh hóa đơn không được vượt quá 10MB.']})), 400),
      );

      expect(
        () => ReceiptService(client: client, session: session).uploadReceiptBytes(bytes),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('10MB'))),
      );
    });

    test('without a signed-in session nothing is sent', () async {
      session.clear();
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response('{}', 201);
      });

      await expectLater(
        ReceiptService(client: client, session: session).uploadReceiptBytes(bytes),
        throwsA(isA<ApiException>()),
      );
      expect(calls, 0);
    });
  });

  group('ReceiptService.deleteReceipt', () {
    test('accepts 204 and treats 404 as already deleted', () async {
      final paths = <String>[];
      var status = 204;
      final client = MockClient((request) async {
        paths.add('${request.method} ${request.url.path}');
        return http.Response('', status);
      });
      final service = ReceiptService(client: client, session: session);

      await service.deleteReceipt(7);
      status = 404;
      await service.deleteReceipt(8);

      expect(paths, ['DELETE /api/receipts/7/', 'DELETE /api/receipts/8/']);
    });

    test('server error is thrown so the caller can log it', () async {
      final client = MockClient((_) async => http.Response('', 500));

      expect(() => ReceiptService(client: client, session: session).deleteReceipt(7), throwsA(isA<ApiException>()));
    });
  });

  group('ReceiptService.downloadImage', () {
    test('renews an expired JWT and returns image bytes', () async {
      session.accessToken = 'expired';
      final seen = <String?>[];
      final client = MockClient((request) async {
        seen.add(request.headers['Authorization']);
        expect(request.url.path, '/api/receipts/7/image/');
        expect(request.headers['Accept'], 'image/*');
        if (request.headers['Authorization'] == 'Bearer expired') return http.Response('', 401);
        return http.Response.bytes(bytes, 200, headers: {'content-type': 'image/jpeg'});
      });
      final auth = _RenewingAuthService(session: session);

      final result = await ReceiptService(client: client, session: session, authService: auth)
          .downloadImage('/api/receipts/7/image/');

      expect(result, bytes);
      expect(seen, ['Bearer expired', 'Bearer fresh']);
      expect(auth.renewCount, 1);
    });

    test("another user's image (404) is an error", () async {
      final client = MockClient(
        (_) async => http.Response.bytes(utf8.encode(jsonEncode({'detail': 'Không tìm thấy.'})), 404),
      );

      expect(
        () => ReceiptService(client: client, session: session).downloadImage('/api/receipts/9/image/'),
        throwsA(isA<ApiException>()),
      );
    });
  });

  test('image path helpers', () {
    expect(ReceiptService.imagePathFor(12), '/api/receipts/12/image/');
    expect(ReceiptService.receiptIdFromImageUrl('/api/receipts/12/image/'), 12);
    expect(ReceiptService.receiptIdFromImageUrl('https://firebasestorage.googleapis.com/x'), isNull);
    expect(ReceiptService.receiptIdFromImageUrl(null), isNull);
  });

  group('ReceiptService.reconcileReceipts (EX-33)', () {
    test('gửi JSON danh sách id khoản chi còn tồn tại và trả số ảnh đã xóa', () async {
      late http.Request sent;
      final client = MockClient((request) async {
        sent = request;
        return http.Response(jsonEncode({'deleted': 3}), 200);
      });

      final deleted = await ReceiptService(client: client, session: session).reconcileReceipts(['a', 'b']);

      expect(deleted, 3);
      expect(sent.method, 'POST');
      expect(sent.url.path, '/api/receipts/reconcile/');
      expect(sent.headers['Authorization'], 'Bearer token');
      expect(sent.headers['Content-Type'], startsWith('application/json'));
      expect(jsonDecode(sent.body), {
        'expense_ids': ['a', 'b'],
      });
    });

    test('lỗi máy chủ được ném ra', () async {
      final client = MockClient((_) async => http.Response('', 500));

      expect(
        () => ReceiptService(client: client, session: session).reconcileReceipts(const []),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
