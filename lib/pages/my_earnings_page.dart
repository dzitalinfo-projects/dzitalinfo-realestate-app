import 'package:flutter/material.dart';
import '../layout/app_shell.dart';

class MyEarningsPage extends StatelessWidget {
  const MyEarningsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppShell(
      title: 'My Earnings',
      body: Center(child: Text('Commissions & Payout Summary')),
    );
  }
}
