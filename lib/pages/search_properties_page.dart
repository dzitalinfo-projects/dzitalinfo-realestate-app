import "package:flutter/material.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";

class SearchPropertiesPage extends StatefulWidget {
  const SearchPropertiesPage({super.key});

  @override
  State<SearchPropertiesPage> createState() => _SearchPropertiesPageState();
}

class _SearchPropertiesPageState extends State<SearchPropertiesPage> {
  bool _loading = true;
  String? _error;
  String _query = "";
  List<Map<String, dynamic>> _properties = [];

  @override
  void initState() {
    super.initState();
    _loadProperties();
  }

  List<dynamic> _extractList(dynamic res) {
    if (res is List) return res;
    if (res is Map) {
      if (res["data"] is List) return res["data"] as List;
      if (res["properties"] is List) return res["properties"] as List;
    }
    return [];
  }

  Future<void> _loadProperties() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.get("${AppConfig.searchPropertiesUrl}?all=1");
      final list = _extractList(res)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() => _properties = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = _properties.where((p) {
      if (q.isEmpty) return true;
      final title = (p["title"] ?? p["property_name"] ?? "").toString().toLowerCase();
      final loc = (p["location"] ?? p["area"] ?? p["city"] ?? "").toString().toLowerCase();
      final cat = (p["category"] ?? p["type"] ?? "").toString().toLowerCase();
      final price = (p["price"] ?? p["budget"] ?? "").toString().toLowerCase();
      return title.contains(q) || loc.contains(q) || cat.contains(q) || price.contains(q);
    }).toList();

    return AppShell(
      title: "Search Properties",
      body: RefreshIndicator(
        onRefresh: _loadProperties,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: "Search by location, type, or price...",
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Text("Error: $_error"))
                      : filtered.isEmpty
                          ? const Center(child: Text("No matching properties found."))
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: filtered.length,
                              itemBuilder: (_, i) {
                                final p = filtered[i];
                                final title = (p["title"] ?? p["property_name"] ?? "Property #${p["id"] ?? i + 1}").toString();
                                final location = (p["location"] ?? p["area"] ?? p["city"] ?? "-").toString();
                                final price = (p["price"] ?? p["budget"] ?? "N/A").toString();
                                final category = (p["category"] ?? p["type"] ?? "Real Estate").toString();
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                            ),
                                            Text("₹ $price", style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0D9488))),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            const Icon(Icons.location_on, size: 16, color: Colors.grey),
                                            const SizedBox(width: 4),
                                            Expanded(child: Text(location, style: const TextStyle(color: Colors.black54))),
                                            Text(category, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E3A8A))),
                                          ],
                                        ),
                                      ],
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
