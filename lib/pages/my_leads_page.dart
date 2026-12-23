import "package:flutter/material.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";

class MyLeadsPage extends StatefulWidget {
  const MyLeadsPage({super.key});

  @override
  State<MyLeadsPage> createState() => _MyLeadsPageState();
}

class _MyLeadsPageState extends State<MyLeadsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _leads = [];

  @override
  void initState() {
    super.initState();
    _loadLeads();
  }

  List<dynamic> _extractList(dynamic res) {
    if (res is List) return res;
    if (res is Map) {
      if (res["data"] is List) return res["data"] as List;
      if (res["visits"] is List) return res["visits"] as List;
    }
    return [];
  }

  Future<void> _loadLeads() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.get(AppConfig.visitsUrl);
      final list = _extractList(res)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() => _leads = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: "My Leads",
      body: RefreshIndicator(
        onRefresh: _loadLeads,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text("Error: $_error"))
                : _leads.isEmpty
                    ? const Center(child: Text("No leads or site visits found."))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _leads.length,
                        itemBuilder: (_, i) {
                          final lead = _leads[i];
                          final name = (lead["customer_name"] ?? lead["name"] ?? "Lead #${lead["id"] ?? i + 1}").toString();
                          final phone = (lead["mobile"] ?? lead["phone"] ?? "-").toString();
                          final propId = (lead["property_id"] ?? "-").toString();
                          final status = (lead["status"] ?? "New").toString();
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFE0E7FF),
                                child: Icon(Icons.person_pin, color: Color(0xFF1E3A8A)),
                              ),
                              title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text("Phone: $phone • Property ID: $propId"),
                              trailing: Chip(label: Text(status, style: const TextStyle(fontSize: 11))),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
