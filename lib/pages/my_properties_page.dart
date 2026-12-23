import "package:flutter/material.dart";
import "package:shared_preferences/shared_preferences.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";

class MyPropertiesPage extends StatefulWidget {
  const MyPropertiesPage({super.key});

  @override
  State<MyPropertiesPage> createState() => _MyPropertiesPageState();
}

class _MyPropertiesPageState extends State<MyPropertiesPage> {
  bool _loading = true;
  String? _error;
  String _username = "";
  String _role = "user";
  List<Map<String, dynamic>> _properties = [];

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final prefs = await SharedPreferences.getInstance();
    _username = (prefs.getString("user_name") ?? prefs.getString("user_mobile") ?? "").trim();
    _role = (prefs.getString("user_role") ?? "user").trim().toLowerCase();
    await _loadMyProperties();
  }

  List<dynamic> _extractList(dynamic res) {
    if (res is List) return res;
    if (res is Map) {
      if (res["data"] is List) return res["data"] as List;
      if (res["properties"] is List) return res["properties"] as List;
    }
    return [];
  }

  Future<void> _loadMyProperties() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.get("${AppConfig.searchPropertiesUrl}?all=1");
      final all = _extractList(res)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      final isAdmin = _role == "admin";
      final userLower = _username.toLowerCase();
      final mine = isAdmin
          ? all
          : all.where((p) {
              final uploader = (p["uploaded_by"] ?? p["created_by"] ?? p["user_name"] ?? "").toString().trim().toLowerCase();
              return userLower.isNotEmpty && uploader == userLower;
            }).toList();

      if (!mounted) return;
      setState(() => _properties = mine);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openAddPropertySheet() {
    final titleCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final categoryCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text("Add New Property", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: "Property Title", border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: locationCtrl, decoration: const InputDecoration(labelText: "Location / Area", border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Price", border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: categoryCtrl, decoration: const InputDecoration(labelText: "Category (Plot / Flat / Villa)", border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: "Description", border: OutlineInputBorder())),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E3A8A), foregroundColor: Colors.white),
                onPressed: () async {
                  try {
                    await ApiService.post(AppConfig.addPropertyUrl, {
                      "title": titleCtrl.text.trim(),
                      "location": locationCtrl.text.trim(),
                      "price": priceCtrl.text.trim(),
                      "category": categoryCtrl.text.trim(),
                      "description": descCtrl.text.trim(),
                      "uploaded_by": _username,
                    });
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Property submitted!")));
                    _loadMyProperties();
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed: $e")));
                  }
                },
                child: const Text("Save Property"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: "My Properties",
      body: RefreshIndicator(
        onRefresh: _loadMyProperties,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _openAddPropertySheet,
              icon: const Icon(Icons.add_home),
              label: const Text("Add New Property", style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Center(child: Text("Error: $_error"))
            else if (_properties.isEmpty)
              const Center(child: Text("No properties uploaded yet."))
            else
              ..._properties.map((p) {
                final title = (p["title"] ?? p["property_name"] ?? "Property").toString();
                final loc = (p["location"] ?? p["area"] ?? "-").toString();
                final price = (p["price"] ?? "N/A").toString();
                final status = (p["status"] ?? "Active").toString();
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const Icon(Icons.home_work, color: Color(0xFF0D9488)),
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text("$loc • ₹ $price"),
                    trailing: Chip(label: Text(status, style: const TextStyle(fontSize: 11))),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
