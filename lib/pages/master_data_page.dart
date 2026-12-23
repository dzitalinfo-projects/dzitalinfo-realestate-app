import "package:flutter/material.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";

class MasterDataPage extends StatefulWidget {
  const MasterDataPage({super.key});

  @override
  State<MasterDataPage> createState() => _MasterDataPageState();
}

class _MasterDataPageState extends State<MasterDataPage> {
  bool _loading = true;
  String? _error;
  String _search = "";
  String _roleFilter = "all";
  List<Map<String, dynamic>> _users = [];

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  List<dynamic> _extractList(dynamic res) {
    if (res is List) return res;
    if (res is Map) {
      if (res["data"] is List) return res["data"] as List;
      if (res["users"] is List) return res["users"] as List;
    }
    return [];
  }

  Future<void> _loadUsers() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.get(AppConfig.masterDataUrl);
      final list = _extractList(res)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() => _users = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _roleColor(String role) {
    switch (role.toLowerCase()) {
      case "admin":
        return const Color(0xFFDC2626);
      case "executive":
        return const Color(0xFF7C3AED);
      case "staff":
        return const Color(0xFFD97706);
      default:
        return const Color(0xFF2563EB);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roles = ["all", "admin", "executive", "staff", "user"];
    final q = _search.trim().toLowerCase();
    final filtered = _users.where((u) {
      final r = (u["role"] ?? "user").toString().trim().toLowerCase();
      final roleOk = _roleFilter == "all" || r == _roleFilter;
      if (!roleOk) return false;
      if (q.isEmpty) return true;
      final name = (u["username"] ?? u["name"] ?? "").toString().toLowerCase();
      final mobile = (u["mobile"] ?? u["phone"] ?? "").toString().toLowerCase();
      final email = (u["email"] ?? "").toString().toLowerCase();
      return name.contains(q) || mobile.contains(q) || email.contains(q);
    }).toList();

    return AppShell(
      title: "Master Data (Logins)",
      body: RefreshIndicator(
        onRefresh: _loadUsers,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _search = v),
                decoration: const InputDecoration(
                  hintText: "Search by name, mobile, or email...",
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: roles.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final r = roles[i];
                  final selected = _roleFilter == r;
                  return ChoiceChip(
                    label: Text(r[0].toUpperCase() + r.substring(1)),
                    selected: selected,
                    onSelected: (_) => setState(() => _roleFilter = r),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Text("Error: $_error"))
                      : filtered.isEmpty
                          ? const Center(child: Text("No users found."))
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: filtered.length,
                              itemBuilder: (_, i) {
                                final u = filtered[i];
                                final name = (u["username"] ?? u["name"] ?? "User").toString();
                                final mobile = (u["mobile"] ?? u["phone"] ?? "-").toString();
                                final email = (u["email"] ?? "-").toString();
                                final role = (u["role"] ?? "user").toString();
                                final color = _roleColor(role);
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: color.withValues(alpha: 0.15),
                                      child: Icon(Icons.person, color: color),
                                    ),
                                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    subtitle: Text("Mobile: $mobile\nEmail: $email"),
                                    isThreeLine: true,
                                    trailing: Chip(
                                      label: Text(role.toUpperCase(), style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
                                      backgroundColor: color.withValues(alpha: 0.1),
                                      side: BorderSide.none,
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
