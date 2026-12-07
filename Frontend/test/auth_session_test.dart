import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/app_user.dart';
import 'package:frontend/services/auth_service.dart';

class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth({this.currentUser});

  @override
  final User? currentUser;

  int signOutCalls = 0;

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  // US-05 và US-06: kiểm tra trạng thái phiên đăng nhập, đăng xuất và khôi phục phiên.
  group('AuthSession', () {
    final session = AuthSession.instance;

    tearDown(() => session.clear());

    // US-06: xác nhận trạng thái đăng nhập dựa trên access token.
    test('isSignedIn reflects whether an access token exists', () {
      session.clear();
      expect(session.isSignedIn, isFalse);

      session.accessToken = 'access-token';
      expect(session.isSignedIn, isTrue);
    });

    // US-05: xác nhận clear() xóa user cùng access token và refresh token.
    test('clear removes user and both tokens on logout', () {
      session
        ..user = const AppUser(id: 7, email: 'tri@example.com', fullName: 'Tri')
        ..accessToken = 'access-token'
        ..refreshToken = 'refresh-token';

      session.clear();

      expect(session.user, isNull);
      expect(session.accessToken, isNull);
      expect(session.refreshToken, isNull);
      expect(session.isSignedIn, isFalse);
    });
    // US-05: xác nhận signOut() xóa phiên và gọi Firebase sign out.
    test('AuthService.signOut clears session and signs out Firebase', () async {
      final firebaseAuth = _FakeFirebaseAuth();
      session
        ..user = const AppUser(id: 7, email: 'tri@example.com', fullName: 'Tri')
        ..accessToken = 'access-token'
        ..refreshToken = 'refresh-token';

      await AuthService(firebaseAuth: firebaseAuth, session: session).signOut();

      expect(firebaseAuth.signOutCalls, 1);
      expect(session.isSignedIn, isFalse);
      expect(session.user, isNull);
      expect(session.refreshToken, isNull);
    });

    // US-06: xác nhận xóa phiên cũ khi Firebase không còn user.
    test('restoreSession clears stale backend session when Firebase user is absent', () async {
      final firebaseAuth = _FakeFirebaseAuth();
      session
        ..user = const AppUser(id: 7, email: 'tri@example.com', fullName: 'Tri')
        ..accessToken = 'stale-access-token'
        ..refreshToken = 'stale-refresh-token';

      final restored = await AuthService(firebaseAuth: firebaseAuth, session: session).restoreSession();

      expect(restored, isFalse);
      expect(session.isSignedIn, isFalse);
      expect(session.user, isNull);
      expect(session.refreshToken, isNull);
    });
  });
}
