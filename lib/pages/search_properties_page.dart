import 'package:flutter/material.dart';
import '../layout/app_shell.dart';

class SearchPropertiesPage extends StatelessWidget {
  const SearchPropertiesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppShell(
      title: 'Search Properties',
      body: Padding(
        padding: EdgeInsets.all(16),
        child: TextField(
          decoration: InputDecoration(
            labelText: 'Search by location, type, or price...',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
        ),
      ),
    );
  }
}
