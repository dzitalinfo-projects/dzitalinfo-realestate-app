import "package:flutter/material.dart";
import "package:shared_preferences/shared_preferences.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _name = "dzitalinfo";
  String _mobile = "-";
  String _role = "user";

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _name = prefs.getString("user_name") ?? "dzitalinfo";
      _mobile = prefs.getString("user_mobile") ?? "-";
      _role = prefs.getString("user_role") ?? "user";
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: "My Profile",
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const CircleAvatar(
              radius: 42,
              backgroundColor: Color(0xFF1E3A8A),
              child: Icon(Icons.person, size: 46, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Text(_name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(_role.toUpperCase(), style: const TextStyle(color: Color(0xFF0D9488), fontWeight: FontWeight.w700)),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                leading: const Icon(Icons.phone),
                title: const Text("Mobile Number"),
                subtitle: Text(_mobile),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () async {
                  await ApiService.clearSession();
                  if (!context.mounted) return;
                  Navigator.pushReplacementNamed(context, "/login");
                },
                icon: const Icon(Icons.logout),
                label: const Text("Logout"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
