import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../core/constants/api_constants.dart';
import '../core/utils/receipt_image_format.dart';
import '../models/receipt.dart';
import 'api_exception.dart';
import 'auth_service.dart';

class ReceiptService {
  ReceiptService({
    http.Client? client,
    AuthSession? session,
    this.authService,
    FirebaseAuth? firebaseAuth,
    FirebaseStorage? firebaseStorage,
  })
    : _client = client ?? http.Client(),
      _session = session ?? AuthSession.instance,
      _authProvider = firebaseAuth == null ? (() => FirebaseAuth.instance) : (() => firebaseAuth),
      _storageProvider = firebaseStorage == null ? (() => FirebaseStorage.instance) : (() => firebaseStorage);

  final http.Client _client;
  final AuthSession _session;
  final FirebaseAuth Function() _authProvider;
  final FirebaseStorage Function() _storageProvider;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  /// Dùng để lấy lại JWT khi hết hạn; mặc định tạo AuthService dùng chung client và session.
  final AuthService? authService;

  static final RegExp _receiptImagePath = RegExp(r'^/api/receipts/(\d+)/image/$');

  /// Đường dẫn ảnh có kiểm tra quyền của một hóa đơn, tương đối với gateway.
  static String imagePathFor(int receiptId) => '${ApiConstants.receipts}$receiptId/image/';

  /// Id hóa đơn trong đường dẫn `/api/receipts/{id}/image/`; null nếu là URL khác (ví dụ ảnh Firebase cũ).
  static int? receiptIdFromImageUrl(String? imageUrl) {
    if (imageUrl == null) return null;
    final match = _receiptImagePath.firstMatch(imageUrl);
    return match == null ? null : int.parse(match.group(1)!);
  }

  /// Receipts of the signed-in user, newest first.
  Future<List<Receipt>> listReceipts() async {
    final response = await _sendAuthorized(
      (token) => _client.get(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.receipts}'),
        headers: {'Authorization': 'Bearer $token'},
      ),
    );

    if (response.statusCode != 200) throw ApiException.fromResponse(response);
    final body = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    final receipts = body.map((item) => Receipt.fromJson(item as Map<String, dynamic>)).toList();
    return Future.wait(receipts.map(_withFirebaseImage));
  }

  Future<Receipt> uploadReceipt(XFile image) async {
    // readAsBytes works on mobile, desktop and web alike
    final bytes = await image.readAsBytes();
    ReceiptImageFormat.contentTypeOf(bytes);
    return uploadReceiptBytes(bytes, filename: image.name);
  }

  /// Tải ảnh lên receipt-service. [expenseId] gắn ảnh với khoản chi (id document Firestore).
  Future<Receipt> uploadReceiptBytes(Uint8List bytes, {String? filename, String? contentType, String? expenseId}) async {
    final detectedContentType = ReceiptImageFormat.contentTypeOf(bytes);
    final extension = detectedContentType == 'image/png' ? 'png' : 'jpg';
    var baseName = filename ?? 'receipt';
    final extensionIndex = baseName.lastIndexOf('.');
    if (extensionIndex > 0) baseName = baseName.substring(0, extensionIndex);
    final name = (baseName.isEmpty ? 'receipt' : baseName) + '.' + extension;
    final response = await _sendAuthorized((token) async {
      // MultipartRequest chỉ gửi được một lần, nên tạo mới cho mỗi lần thử
      final request = http.MultipartRequest('POST', Uri.parse('${ApiConstants.baseUrl}${ApiConstants.receipts}'))
        ..headers['Authorization'] = 'Bearer $token'
        ..files.add(http.MultipartFile.fromBytes('image', bytes, filename: name));
      if (expenseId != null && expenseId.isNotEmpty) request.fields['expense_id'] = expenseId;
      return http.Response.fromStream(await _client.send(request));
    });

    if (response.statusCode != 201) throw ApiException.fromResponse(response);
    final receipt = Receipt.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
    return _uploadFirebaseCopy(receipt, bytes, detectedContentType);
  }

  /// Xóa hóa đơn (bản ghi và file ảnh). Hóa đơn không còn tồn tại (404) coi như đã xóa.
  Future<void> deleteReceipt(int receiptId) async {
    if (_firebaseReady) {
      final user = _authProvider().currentUser;
      if (user == null) throw const ApiException('Vui lòng đăng nhập lại để xóa hóa đơn.');
      for (final extension in const ['jpg', 'png']) {
        try {
          await _storageProvider().ref(_firebaseReceiptPath(user.uid, receiptId, extension)).delete();
        } on FirebaseException catch (error) {
          if (error.code != 'object-not-found' && error.code != 'storage/object-not-found') rethrow;
        }
      }
    }
    final response = await _sendAuthorized(
      (token) => _client.delete(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.receipts}$receiptId/'),
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    if (response.statusCode != 204 && response.statusCode != 404) throw ApiException.fromResponse(response);
  }

  Future<Receipt> _uploadFirebaseCopy(Receipt receipt, Uint8List bytes, String contentType) async {
    if (!_firebaseReady) return receipt;
    final user = _authProvider().currentUser;
    if (user == null) {
      await _deleteReceiptRecord(receipt.id);
      throw const ApiException('Vui lòng đăng nhập Firebase để lưu ảnh hóa đơn.');
    }

    final extension = contentType == 'image/png' ? 'png' : 'jpg';
    final ref = _storageProvider().ref(_firebaseReceiptPath(user.uid, receipt.id, extension));
    try {
      await ref.putData(bytes, SettableMetadata(contentType: contentType));
      return receipt.copyWith(imageUrl: await ref.getDownloadURL());
    } on FirebaseException catch (error) {
      try {
        await ref.delete();
      } on FirebaseException {
        // Ignore cleanup failures; report the original upload error.
      }
      await _deleteReceiptRecord(receipt.id);
      throw ApiException(error.message ?? 'Không thể lưu ảnh hóa đơn vào Firebase Storage.');
    }
  }

  Future<Receipt> _withFirebaseImage(Receipt receipt) async {
    if (!_firebaseReady) return receipt;
    final user = _authProvider().currentUser;
    if (user == null) return receipt;
    final extension = _extensionFromUrl(receipt.imageUrl);
    try {
      final url = await _storageProvider()
          .ref(_firebaseReceiptPath(user.uid, receipt.id, extension))
          .getDownloadURL();
      return receipt.copyWith(imageUrl: url);
    } on FirebaseException catch (error) {
      if (error.code == 'object-not-found' || error.code == 'storage/object-not-found') return receipt;
      rethrow;
    }
  }

  Future<void> _deleteReceiptRecord(int receiptId) async {
    final response = await _sendAuthorized(
      (token) => _client.delete(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.receipts}$receiptId/'),
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    if (response.statusCode != 204 && response.statusCode != 404) throw ApiException.fromResponse(response);
  }

  static String _firebaseReceiptPath(String uid, int id, String extension) =>
      'users/$uid/receipts/receipt_$id.$extension';

  static String _extensionFromUrl(String url) => Uri.tryParse(url)?.path.toLowerCase().endsWith('.png') == true
      ? 'png'
      : 'jpg';

  /// US-17 (EX-33): dọn ảnh mồ côi. Gửi id các khoản chi còn tồn tại; receipt-service xóa ảnh (bản ghi + file)
  /// gắn với khoản chi không còn trong danh sách và đã tải lên quá 10 phút. Trả về số ảnh đã xóa.
  Future<int> reconcileReceipts(List<String> existingExpenseIds) async {
    final response = await _sendAuthorized(
      (token) => _client.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.receipts}reconcile/'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({'expense_ids': existingExpenseIds}),
      ),
    );
    if (response.statusCode != 200) throw ApiException.fromResponse(response);
    final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return body['deleted'] as int;
  }

  /// Tải nội dung ảnh hóa đơn qua đường dẫn có kiểm tra quyền (tự lấy JWT mới khi hết hạn).
  Future<Uint8List> downloadImage(String imagePath) async {
    final response = await _sendAuthorized(
      (token) => _client.get(
        Uri.parse('${ApiConstants.baseUrl}$imagePath'),
        headers: {'Authorization': 'Bearer $token', 'Accept': 'image/*'},
      ),
    );
    if (response.statusCode != 200) throw ApiException.fromResponse(response);
    return response.bodyBytes;
  }

  /// Gửi request kèm JWT. Nếu JWT hết hạn (401) thì lấy JWT mới từ phiên Firebase và thử lại một lần.
  Future<http.Response> _sendAuthorized(Future<http.Response> Function(String token) send) async {
    final token = _session.accessToken;
    if (token == null) {
      throw const ApiException('Phiên đăng nhập đã hết. Vui lòng đăng nhập lại.');
    }

    var response = await _withTimeout(send(token));
    if (response.statusCode == 401) {
      final renewer = authService ?? AuthService(client: _client, session: _session);
      await renewer.signInToBackend(forceRefresh: true);
      response = await _withTimeout(send(_session.accessToken!));
    }
    return response;
  }

  Future<http.Response> _withTimeout(Future<http.Response> request) async {
    try {
      return await request.timeout(ApiConstants.timeout);
    } on TimeoutException {
      throw ApiException.network;
    } on http.ClientException {
      throw ApiException.network;
    }
  }
}
