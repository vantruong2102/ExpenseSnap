import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../login/login_screen.dart';

/// First launch introduction, styled to match the supplied ExpenseSnap mockup.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  static const _red = Color(0xFFD94332);
  static const _ink = Color(0xFF302923);
  static const _muted = Color(0xFF93877E);
  static const _canvas = Color(0xFFF4F0E8);
  final ValueNotifier<double> _dragOffset = ValueNotifier(0);
  late final AnimationController _snapController;
  Animation<double>? _snapAnimation;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(() {
        final animation = _snapAnimation;
        if (animation != null) _dragOffset.value = animation.value;
      });
  }

  @override
  void dispose() {
    _snapController.dispose();
    _dragOffset.dispose();
    super.dispose();
  }

  Future<void> _persistOnboardingSeen() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('onboarding_seen_v1', true);
    } catch (_) {
      // Showing the login screen should not wait for local preference storage.
    }
  }

  void _continue(BuildContext context) {
    unawaited(_persistOnboardingSeen());
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, _, _) => const LoginScreen(),
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.12, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: FadeTransition(opacity: animation, child: child),
        ),
      ),
    );
  }

  void _dragUpdate(DragUpdateDetails details) {
    final width = MediaQuery.sizeOf(context).width;
    _snapController.stop();
    _dragOffset.value = (_dragOffset.value + details.delta.dx).clamp(-width, 0);
  }

  void _dragEnd(DragEndDetails details) {
    final width = MediaQuery.sizeOf(context).width;
    final goNext = _dragOffset.value < -width * 0.22 || (details.primaryVelocity ?? 0) < -500;
    if (goNext) {
      _dragOffset.value = -width;
    } else {
      _snapAnimation = Tween<double>(begin: _dragOffset.value, end: 0).animate(
        CurvedAnimation(parent: _snapController, curve: Curves.easeOutCubic),
      );
      _snapController.forward(from: 0);
    }
    if (goNext) _continue(context);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _canvas,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const LoginScreen(),
          ValueListenableBuilder<double>(
            valueListenable: _dragOffset,
            child: GestureDetector(
              onHorizontalDragUpdate: _dragUpdate,
              onHorizontalDragEnd: _dragEnd,
              child: Scaffold(
          backgroundColor: _canvas,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight - 24),
                    child: Column(
                      children: [
                        _topBar(),
                        const SizedBox(height: 14),
                        const _ReceiptIllustration(),
                        const SizedBox(height: 14),
                        const Text(
                          'Chụp hóa đơn, nhớ chi tiêu\nbằng hình ảnh',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16, height: 1.2, fontWeight: FontWeight.w800, color: _ink),
                        ),
                        const SizedBox(height: 7),
                        const Text(
                          'Lưu giữ mọi khoản khác chi tiêu sinh viên & người đi làm qua từng bức ảnh hóa đơn mộc mạc.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 10, height: 1.4, color: _muted),
                        ),
                        const SizedBox(height: 22),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _PageDot(active: true),
                            SizedBox(width: 7),
                            _PageDot(),
                            SizedBox(width: 7),
                            _PageDot(),
                          ],
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton(
                            onPressed: () => _continue(context),
                            style: FilledButton.styleFrom(
                              backgroundColor: _red,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                              elevation: 2,
                            ),
                            child: const Text('Tiếp tục  →', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(height: 11),
                        const Text(
                          'EXPENSESNAP · VÍ TIỀN MINH BẠCH',
                          style: TextStyle(
                            fontFamily: 'SpaceMono',
                            fontSize: 8,
                            letterSpacing: 1,
                            color: Color(0xFFB1A89F),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
              ),
            ),
            builder: (context, offset, child) => Transform.translate(
              offset: Offset(offset, 0),
              child: child,
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        Container(
          width: 28,
          height: 30,
          decoration: BoxDecoration(color: _red, borderRadius: BorderRadius.circular(4)),
          child: const Icon(Icons.receipt_long_outlined, color: Colors.white, size: 18),
        ),
        const SizedBox(width: 8),
        const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Expense',
                style: TextStyle(color: _ink),
              ),
              TextSpan(
                text: 'Snap',
                style: TextStyle(color: _red),
              ),
            ],
          ),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: -0.4),
        ),
      ],
    );
  }
}

class _PageDot extends StatelessWidget {
  const _PageDot({this.active = false});

  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    width: active ? 17 : 7,
    height: 7,
    decoration: BoxDecoration(
      color: active ? const Color(0xFFD94332) : const Color(0xFFC9C1B8),
      borderRadius: BorderRadius.circular(8),
    ),
  );
}

class _ReceiptIllustration extends StatefulWidget {
  const _ReceiptIllustration();

  @override
  State<_ReceiptIllustration> createState() => _ReceiptIllustrationState();
}

class _ReceiptIllustrationState extends State<_ReceiptIllustration> with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2100),
  )..repeat(reverse: true);

  static const _red = Color(0xFFD94332);
  static const _muted = Color(0xFF93877E);

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 0.96,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF8F5EF),
                border: Border.all(color: const Color(0xFFECE5DC)),
                boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 9, offset: Offset(0, 4))],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 55,
                height: 13,
                decoration: BoxDecoration(color: const Color(0xBDE9E1D3), borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 40, 8, 0),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFEFB),
                  border: Border.all(color: const Color(0xFFE6DED4)),
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 6, offset: Offset(0, 3))],
                ),
                child: Stack(
                  children: [
                    const Positioned(
                      left: 15,
                      top: 15,
                      child: Row(
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 11, color: _muted),
                          SizedBox(width: 5),
                          Text(
                            'EXPENSESNAP V1.0',
                            style: TextStyle(fontFamily: 'SpaceMono', fontSize: 8, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 14,
                      top: 12,
                      child: Transform.rotate(
                        angle: -0.06,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(border: Border.all(color: _red)),
                          child: const Text(
                            'GHI CHÉP',
                            style: TextStyle(fontFamily: 'SpaceMono', fontSize: 8, color: _red),
                          ),
                        ),
                      ),
                    ),
                    const Positioned(left: 15, right: 15, top: 39, child: Divider(color: Color(0xFFE7E0D8), height: 1)),
                    Center(
                      child: AnimatedBuilder(
                        animation: _motion,
                        builder: (context, child) =>
                            Transform.translate(offset: Offset(0, -3 + _motion.value * 6), child: child),
                        child: SizedBox(
                          width: 106,
                          height: 142,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Transform.rotate(
                                angle: 0.09,
                                child: Container(
                                  width: 91,
                                  height: 127,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8F5EF),
                                    border: Border.all(color: const Color(0xFFD9D1C6)),
                                  ),
                                  child: const Align(
                                    alignment: Alignment.topRight,
                                    child: Padding(
                                      padding: EdgeInsets.only(top: 5, right: 4),
                                      child: Icon(Icons.auto_awesome, size: 9, color: Color(0xFFC99C4A)),
                                    ),
                                  ),
                                ),
                              ),
                              _phone(),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 15,
                      right: 15,
                      bottom: 33,
                      child: Divider(color: Color(0xFFE7E0D8), height: 1),
                    ),
                    const Positioned(
                      left: 15,
                      bottom: 14,
                      child: Text(
                        'THỜI GIAN: HÔM NAY',
                        style: TextStyle(fontFamily: 'SpaceMono', fontSize: 7, color: _muted),
                      ),
                    ),
                    const Positioned(
                      right: 15,
                      bottom: 14,
                      child: Text(
                        'CHẾ ĐỘ: TỰ ĐỘNG',
                        style: TextStyle(fontFamily: 'SpaceMono', fontSize: 7, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _phone() {
    return Transform.rotate(
      angle: -0.07,
      child: Container(
        width: 86,
        height: 125,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: const Color(0xFF282724),
          borderRadius: BorderRadius.circular(13),
          boxShadow: const [BoxShadow(color: Color(0x2A000000), blurRadius: 8, offset: Offset(3, 5))],
        ),
        child: Container(
          decoration: BoxDecoration(color: const Color(0xFFFFFDF9), borderRadius: BorderRadius.circular(9)),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Positioned(top: 7, child: Icon(Icons.circle, size: 4, color: Color(0xFF6E6962))),
              Container(
                width: 65,
                height: 84,
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F0E9),
                  border: Border.all(color: const Color(0xFFD9D1C6)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _ScanCornersPainter())),
                    const Positioned(
                      top: 17,
                      left: 0,
                      right: 0,
                      child: Icon(Icons.receipt_long_outlined, size: 20, color: Color(0xFFC5BBAF)),
                    ),
                    AnimatedBuilder(
                      animation: _motion,
                      builder: (context, _) => Positioned(
                        top: 29 + _motion.value * 20,
                        left: 2,
                        right: 2,
                        child: Container(height: 1.5, color: _red),
                      ),
                    ),
                    const Positioned(
                      top: 53,
                      child: Text(
                        'ĐANG QUÉT...',
                        style: TextStyle(fontFamily: 'SpaceMono', fontSize: 6, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
              const Positioned(bottom: 7, child: Icon(Icons.circle, size: 8, color: _red)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanCornersPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD94332)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const len = 8.0;
    for (final x in [0.0, size.width]) {
      for (final y in [0.0, size.height]) {
        final dx = x == 0 ? 1.0 : -1.0;
        final dy = y == 0 ? 1.0 : -1.0;
        canvas.drawLine(Offset(x, y + dy * len), Offset(x, y), paint);
        canvas.drawLine(Offset(x, y), Offset(x + dx * len, y), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
