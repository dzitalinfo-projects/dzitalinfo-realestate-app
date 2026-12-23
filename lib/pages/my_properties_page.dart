import 'package:flutter/material.dart';
import '../layout/app_shell.dart';

class MyPropertiesPage extends StatelessWidget {
  const MyPropertiesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppShell(
      title: 'My Properties',
      body: Center(child: Text('Your Listed Properties')),
    );
  }
}
