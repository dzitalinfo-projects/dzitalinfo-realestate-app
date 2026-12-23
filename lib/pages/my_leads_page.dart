import 'package:flutter/material.dart';
import '../layout/app_shell.dart';

class MyLeadsPage extends StatelessWidget {
  const MyLeadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppShell(
      title: 'My Leads',
      body: Center(child: Text('Customer Leads & Follow-ups')),
    );
  }
}
