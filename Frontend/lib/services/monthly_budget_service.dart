import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MonthlyBudgetSettings {
  const MonthlyBudgetSettings({required this.setupCompleted, required this.monthlyLimit, required this.alertPercent});

  final bool setupCompleted;
  final double? monthlyLimit;
  final int alertPercent;
}

class MonthlyBudgetService {
  MonthlyBudgetService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Vui lòng đăng nhập để thiết lập mục tiêu chi tiêu.');
    return user;
  }

  DocumentReference<Map<String, dynamic>> _document(String uid) => _firestore.collection('users').doc(uid);

  Future<MonthlyBudgetSettings> load() async {
    final user = _requireUser();
    final snapshot = await _document(user.uid).get();
    final data = snapshot.data() ?? const <String, dynamic>{};
    return MonthlyBudgetSettings(
      setupCompleted: data['budget_setup_completed'] == true,
      monthlyLimit: (data['monthly_budget'] as num?)?.toDouble(),
      alertPercent: (data['budget_alert_percent'] as num?)?.toInt() ?? 80,
    );
  }

  Future<void> save({required double? monthlyLimit, required int alertPercent}) async {
    final user = _requireUser();
    if (monthlyLimit != null && (!monthlyLimit.isFinite || monthlyLimit <= 0)) {
      throw ArgumentError('Hạn mức cần lớn hơn 0.');
    }
    if (![70, 80, 90].contains(alertPercent)) throw ArgumentError('Ngưỡng cảnh báo không hợp lệ.');

    await _document(user.uid).set({
      'monthly_budget': monthlyLimit,
      'budget_alert_percent': alertPercent,
      'budget_setup_completed': true,
      'budget_updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
