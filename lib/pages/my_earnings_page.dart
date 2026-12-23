import "package:flutter/material.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";

class MyEarningsPage extends StatefulWidget {
  const MyEarningsPage({super.key});

  @override
  State<MyEarningsPage> createState() => _MyEarningsPageState();
}

class _MyEarningsPageState extends State<MyEarningsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _loadEarnings();
  }

  List<dynamic> _extractList(dynamic res) {
    if (res is List) return res;
    if (res is Map) {
      if (res["data"] is List) return res["data"] as List;
      if (res["commissions"] is List) return res["commissions"] as List;
    }
    return [];
  }

  Future<void> _loadEarnings() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.get(AppConfig.myEarningsUrl);
      final list = _extractList(res)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() => _items = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    double total = 0;
    for (final item in _items) {
      total += double.tryParse((item["amount"] ?? item["commission"] ?? "0").toString()) ?? 0;
    }

    return AppShell(
      title: "My Earnings",
      body: RefreshIndicator(
        onRefresh: _loadEarnings,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A8A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Total Earnings / Incentives", style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 6),
                  Text("₹ ${total.toStringAsFixed(2)}", style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Center(child: Text("Error: $_error"))
            else if (_items.isEmpty)
              const Center(child: Text("No commission records found."))
            else
              ..._items.map((item) {
                final label = (item["description"] ?? item["property_title"] ?? "Commission").toString();
                final amt = (item["amount"] ?? item["commission"] ?? "0").toString();
                final date = (item["created_at"] ?? item["date"] ?? "").toString();
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const Icon(Icons.account_balance_wallet, color: Color(0xFF0D9488)),
                    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: date.isNotEmpty ? Text(date) : null,
                    trailing: Text("₹ $amt", style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF0D9488))),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
