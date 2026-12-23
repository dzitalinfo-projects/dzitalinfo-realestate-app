import 'package:flutter/material.dart';
import '../layout/app_shell.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppShell(
      title: 'Dashboard',
      body: Center(
        child: Text('Dashboard Overview (Properties, Leads & Earnings)', style: TextStyle(fontSize: 16)),
      ),
    );
  }
}
