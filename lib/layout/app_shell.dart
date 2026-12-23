import 'package:flutter/material.dart';

class AppShell extends StatelessWidget {
  final String title;
  final Widget body;

  const AppShell({super.key, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.blueGrey.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () => Navigator.pushReplacementNamed(context, '/login'),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Colors.blueGrey.shade900),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.apartment, color: Colors.white, size: 42),
                  SizedBox(height: 8),
                  Text('Dzitalinfo Real Estate', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  Text('Admin / Agent Portal', style: TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),
            ListTile(leading: const Icon(Icons.dashboard), title: const Text('Dashboard'), onTap: () => Navigator.pushReplacementNamed(context, '/dashboard')),
            ListTile(leading: const Icon(Icons.admin_panel_settings), title: const Text('Master Data (Logins)'), onTap: () => Navigator.pushReplacementNamed(context, '/master-data')),
            ListTile(leading: const Icon(Icons.search), title: const Text('Search Properties'), onTap: () => Navigator.pushReplacementNamed(context, '/search-properties')),
            ListTile(leading: const Icon(Icons.home_work), title: const Text('My Properties'), onTap: () => Navigator.pushReplacementNamed(context, '/my-properties')),
            ListTile(leading: const Icon(Icons.people), title: const Text('My Leads'), onTap: () => Navigator.pushReplacementNamed(context, '/my-leads')),
            ListTile(leading: const Icon(Icons.account_balance_wallet), title: const Text('My Earnings'), onTap: () => Navigator.pushReplacementNamed(context, '/my-earnings')),
            const Divider(),
            ListTile(leading: const Icon(Icons.logout), title: const Text('Logout'), onTap: () => Navigator.pushReplacementNamed(context, '/login')),
          ],
        ),
      ),
      body: body,
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(12),
        color: Colors.blueGrey.shade900,
        child: const Text(
          '© 2026 Dzitalinfo Projects • Real Estate App',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ),
    );
  }
}
