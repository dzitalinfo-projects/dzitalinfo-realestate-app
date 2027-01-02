import "package:flutter/material.dart";
import "package:shared_preferences/shared_preferences.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";
import "sales_page.dart";

const Color _navy = Color(0xFF062B55);
const Color _teal = Color(0xFF12A8B0);

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _loading = true;
  bool _admin = false;
  int _allProperties = 0;
  int _myProperties = 0;
  int _leads = 0;
  List _sales = [];
  List _users = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  List _list(dynamic res) => res is List ? res : (res is Map && res["data"] is List ? res["data"] as List : []);

  Future<List> _get(String url) async {
    try {
      return _list(await ApiService.get(url));
    } catch (_) {
      return [];
    }
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final admin = (prefs.getString("user_role") ?? "").trim().toLowerCase() == "admin";
    final me = {prefs.getString("user_name"), prefs.getString("user_mobile")}
        .map((x) => (x ?? "").trim().toLowerCase())
        .where((x) => x.isNotEmpty)
        .toSet();
    bool mine(dynamic v) => me.contains("${v ?? ""}".trim().toLowerCase());

    final results = await Future.wait([
      _get("${AppConfig.searchPropertiesUrl}?all=1"),
      _get(AppConfig.visitsUrl),
      if (admin) _get("https://kirbilifesciences.com/urban-estates-api/register_customers.php"),
      if (admin) _get(AppConfig.masterDataUrl),
      _get(AppConfig.leadsUrl),
    ]);
    final properties = results[0];
    final myIds = properties.where((p) => mine(p["uploaded_by"])).map((p) => "${p["id"]}").toSet();
    final byId = {for (final p in properties) "${p["id"]}": p};
    String text(dynamic v, [String d = ""]) => "${v ?? ""}".trim().isEmpty ? d : "$v".trim();
    final leads = <String>{};
    void add(dynamic name, dynamic mobile, dynamic p) {
      var d = text(mobile).replaceAll(RegExp(r"[^0-9]"), "").replaceFirst(RegExp(r"^0+"), "");
      if (d.length == 10) d = "91$d";
      leads.add([d.length >= 11 ? d : text(name, "-"), p["title"], p["category"], p["area"], p["location"]].join("|").toLowerCase());
    }
    final visited = <String>{};
    for (final v in results[1]) {
      visited.add(text(v["property_id"]));
      final p = byId[text(v["property_id"])];
      if (p == null) continue;
      if (!admin && !mine(p["uploaded_by"]) && !mine(v["user_name"]) && !mine(v["mobile_number"]) && !mine(v["uploaded_by"])) continue;
      add(v["user_name"], v["mobile_number"], p);
    }
    for (final p in properties) {
      if (visited.contains(text(p["id"])) || !text(p["remarks"]).toLowerCase().contains("by visit mobile")) continue;
      if (admin || mine(p["uploaded_by"])) add(p["uploaded_by"], p["uploaded_by_mobile"] ?? p["owner_mobile"] ?? p["mobile"], p);
    }
    for (final l in results.last) {
      if (text(l["source"]).isEmpty && (admin || mine(l["uploaded_by"]))) add(l["customer_name"], l["mobile_number"], l);
    }

    if (!mounted) return;
    setState(() {
      _admin = admin;
      _allProperties = properties.length;
      _myProperties = admin ? properties.length : myIds.length;
      _leads = leads.length;
      _sales = admin ? results[2] : [];
      _users = admin ? results[3] : [];
      _loading = false;
    });
  }

  Future<void> _go(String route) async {
    await Navigator.pushNamed(context, route);
    if (mounted) _load();
  }

  Widget _stat(IconData icon, String value, String label, VoidCallback onTap) {
    return Expanded(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
            child: Column(
              children: [
                Icon(icon, color: _navy, size: 30),
                Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _navy)),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chart() {
    const names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    final now = DateTime.now();
    final months = [for (var i = 3; i >= 0; i--) DateTime(now.year, now.month - i)];
    final counts = [
      for (final m in months)
        _sales.where((s) {
          final d = DateTime.tryParse("${s["date"]}");
          return d != null && d.year == m.year && d.month == m.month;
        }).length
    ];
    final max = counts.fold(1, (a, b) => b > a ? b : a);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 4; i++)
              Column(
                children: [
                  Text("${counts[i]}"),
                  Container(
                    width: 30,
                    height: 4 + 100 * counts[i] / max,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_teal, _navy]),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Text(names[months[i].month - 1]),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _navy)),
      );

  int _count(String role) => _users.where((u) => "${u["role"]}".toLowerCase() == role).length;

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: "URBAN ESTATE",
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _stat(Icons.search, "$_allProperties", "Search\nProperties", () => _go("/search-properties")),
                          _stat(Icons.home, "$_myProperties", "My\nProperties", () => _go("/my-properties")),
                        _stat(Icons.people, "$_leads", "My\nLeads", () => _go("/my-leads")),
                        if (_admin)
                          _stat(Icons.handshake, "${_sales.length}", "Sales",
                              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SalesPage()))),
                      ],
                    ),
                  ),
                  if (_admin) ...[
                    _heading("Sales Overview"),
                    _chart(),
                  ],
                  if (_admin) ...[
                    _heading("Logins"),
                    Row(
                      children: [
                        for (final r in ["admin", "user", "executive", "staff"])
                          _stat(Icons.person, "${_count(r)}", "${r[0].toUpperCase()}${r.substring(1)}", () => _go("/master-data")),
                      ],
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
