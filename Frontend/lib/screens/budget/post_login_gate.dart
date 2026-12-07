import 'package:flutter/material.dart';

import '../../services/monthly_budget_service.dart';
import '../home/home_screen.dart';
import 'monthly_budget_screen.dart';

class PostLoginGate extends StatefulWidget {
  const PostLoginGate({super.key});

  @override
  State<PostLoginGate> createState() => _PostLoginGateState();
}

class _PostLoginGateState extends State<PostLoginGate> {
  final _service = MonthlyBudgetService();
  late Future<MonthlyBudgetSettings> _settings = _service.load();

  void _retry() => setState(() => _settings = _service.load());

  @override
  Widget build(BuildContext context) => FutureBuilder<MonthlyBudgetSettings>(
    future: _settings,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Không tải được thiết lập hạn mức.'),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _retry, child: const Text('Thử lại')),
                ],
              ),
            ),
          ),
        );
      }
      return snapshot.data!.setupCompleted ? const HomeScreen() : const MonthlyBudgetScreen();
    },
  );
}
