import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constants/api_constants.dart';
import 'api_exception.dart';
import 'auth_service.dart';

class BudgetAlertResult {
  const BudgetAlertResult({required this.sent, required this.alreadySent, this.recipient});

  final bool sent;
  final bool alreadySent;
  final String? recipient;
}

class BudgetAlertService {
  BudgetAlertService({http.Client? client, AuthSession? session, AuthService? authService})
    : _client = client ?? http.Client(),
      _session = session ?? AuthSession.instance,
      _authService = authService;

  final http.Client _client;
  final AuthSession _session;
  final AuthService? _authService;

  Future<BudgetAlertResult> sendExceededAlert({
    required double monthlyLimit,
    required double currentTotal,
    required double attemptedAmount,
    required String month,
  }) async {
    final token = _session.accessToken;
    if (token == null) throw const ApiException('Phiên đăng nhập đã hết hạn.');

    Future<http.Response> send(String accessToken) => _client
        .post(
          Uri.parse('${ApiConstants.baseUrl}${ApiConstants.monthlyBudgetExceededAlert}'),
          headers: {'Authorization': 'Bearer $accessToken', 'Content-Type': 'application/json'},
          body: jsonEncode({
            'monthly_limit': monthlyLimit,
            'current_total': currentTotal,
            'attempted_amount': attemptedAmount,
            'month': month,
          }),
        )
        .timeout(ApiConstants.timeout);

    try {
      var response = await send(token);
      if (response.statusCode == 401) {
        final authService = _authService ?? AuthService(client: _client, session: _session);
        await authService.signInToBackend(forceRefresh: true);
        response = await send(_session.accessToken!);
      }
      if (response.statusCode != 200) throw ApiException.fromResponse(response);
      final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return BudgetAlertResult(
        sent: body['sent'] == true,
        alreadySent: body['already_sent'] == true,
        recipient: body['recipient'] as String?,
      );
    } on TimeoutException {
      throw ApiException.network;
    } on http.ClientException {
      throw ApiException.network;
    }
  }
}
