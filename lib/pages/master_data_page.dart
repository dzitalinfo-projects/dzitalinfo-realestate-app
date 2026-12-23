import 'package:flutter/material.dart';
import '../layout/app_shell.dart';

class MasterDataPage extends StatelessWidget {
  const MasterDataPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppShell(
      title: 'Master Data (Logins)',
      body: Center(child: Text('Manage User Logins, Roles & Master Data')),
    );
  }
}
