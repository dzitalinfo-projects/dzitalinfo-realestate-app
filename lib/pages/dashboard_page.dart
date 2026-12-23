import "package:flutter/material.dart";
import "package:shared_preferences/shared_preferences.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";

class _StatCardItem {
  final String label;
  final int value;
  final Color color;
  final String route;

  const _StatCardItem({
    required this.label,
    required this.value,
    required this.color,
    required this.route,
  });
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _onDuty = true;
  bool _loading = true;
  String _username = "dzitalinfo";
  String _role = "admin";

  int _admins = 0;
  int _users = 0;
  int _executives = 0;
  int _staff = 0;
  int _properties = 0;
  int _searchProperties = 0;
  int _leads = 0;

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMobile = prefs.getString("user_mobile") ?? "";
    final savedName = prefs.getString("user_name") ?? "";
    final savedRole = prefs.getString("user_role") ?? "admin";
    if (!mounted) return;
    setState(() {
      _username = savedName.isNotEmpty
          ? savedName
          : (savedMobile.isNotEmpty ? savedMobile : "dzitalinfo");
      _role = savedRole.trim().toLowerCase();
    });
    await _loadCounts();
  }

  List<dynamic> _extractArray(dynamic res) {
    if (res is List) return res;
    if (res is Map) {
      if (res["data"] is List) return res["data"] as List;
      if (res["users"] is List) return res["users"] as List;
      if (res["properties"] is List) return res["properties"] as List;
      if (res["visits"] is List) return res["visits"] as List;
    }
    return [];
  }

  String _uploaderOf(dynamic item) {
    if (item is! Map) return "";
    final raw = item["uploaded_by"] ?? item["created_by"] ?? item["user_name"] ?? "";
    return raw.toString().trim().toLowerCase();
  }

  Future<void> _loadCounts() async {
    if (mounted) {
      setState(() => _loading = true);
    }
    final isAdmin = _role == "admin";
    final usernameLower = _username.trim().toLowerCase();

    try {
      final futures = <Future<dynamic>>[
        ApiService.get("${AppConfig.searchPropertiesUrl}?all=1").catchError((_) => []),
        ApiService.get(AppConfig.visitsUrl).catchError((_) => []),
        if (isAdmin) ApiService.get(AppConfig.masterDataUrl).catchError((_) => []),
      ];

      final results = await Future.wait(futures);
      final allProperties = _extractArray(results[0]);
      final allVisits = _extractArray(results[1]);
      final allUsers = isAdmin && results.length > 2 ? _extractArray(results[2]) : [];

      final propertyMap = <String, dynamic>{};
      for (final p in allProperties) {
        if (p is Map && p["id"] != null) {
          propertyMap[p["id"].toString()] = p;
        }
      }

      final visibleProperties = isAdmin
          ? allProperties
          : allProperties.where((p) => usernameLower.isNotEmpty && _uploaderOf(p) == usernameLower).toList();

      final visibleLeads = isAdmin
          ? allVisits
          : allVisits.where((v) {
              if (v is! Map) return false;
              final prop = propertyMap[v["property_id"]?.toString()];
              if (prop == null) return false;
              return usernameLower.isNotEmpty && _uploaderOf(prop) == usernameLower;
            }).toList();

      int admins = 0;
      int users = 0;
      int executives = 0;
      int staff = 0;

      if (isAdmin) {
        for (final u in allUsers) {
          final r = (u is Map ? (u["role"] ?? "") : "").toString().trim().toLowerCase();
          if (r == "admin") {
            admins += 1;
          } else if (r == "executive") {
            executives += 1;
          } else if (r == "staff") {
            staff += 1;
          } else {
            users += 1;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _admins = admins;
        _users = users;
        _executives = executives;
        _staff = staff;
        _properties = visibleProperties.length;
        _searchProperties = allProperties.length;
        _leads = visibleLeads.length;
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _role == "admin";
    final roleLabel = _role.isNotEmpty
        ? _role[0].toUpperCase() + _role.substring(1)
        : "User";

    final propertyCards = <_StatCardItem>[
      _StatCardItem(
        label: "Search Properties",
        value: _searchProperties,
        color: const Color(0xFF0EA5E9),
        route: "/search-properties",
      ),
      _StatCardItem(
        label: "My Properties",
        value: _properties,
        color: const Color(0xFF0D9488),
        route: "/my-properties",
      ),
      _StatCardItem(
        label: "My Leads",
        value: _leads,
        color: const Color(0xFF1E3A8A),
        route: "/my-leads",
      ),
    ];

    final cards = isAdmin
        ? <_StatCardItem>[
            _StatCardItem(label: "Admins", value: _admins, color: const Color(0xFFDC2626), route: "/master-data"),
            _StatCardItem(label: "Users", value: _users, color: const Color(0xFF2563EB), route: "/master-data"),
            _StatCardItem(label: "Executives", value: _executives, color: const Color(0xFF7C3AED), route: "/master-data"),
            _StatCardItem(label: "Staff", value: _staff, color: const Color(0xFFD97706), route: "/master-data"),
            ...propertyCards,
          ]
        : propertyCards;

    return AppShell(
      title: isAdmin ? "Admin Dashboard" : "$roleLabel Dashboard",
      body: RefreshIndicator(
        onRefresh: _loadCounts,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Status Card (Username + Role + Online/Offline Switch)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 2)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _username,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _onDuty ? "● $roleLabel • Online / On Field" : "○ $roleLabel • Offline",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _onDuty ? const Color(0xFF0D9488) : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  Switch(
                    value: _onDuty,
                    activeColor: const Color(0xFF0D9488),
                    onChanged: (val) => setState(() => _onDuty = val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Stats Grid
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cards.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.5,
                ),
                itemBuilder: (context, index) {
                  final stat = cards[index];
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pushReplacementNamed(context, stat.route),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            stat.value.toString(),
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: stat.color,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            stat.label,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 20),

            // Action Button
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pushReplacementNamed(context, "/my-properties"),
              icon: const Icon(Icons.location_on),
              label: const Text(
                "Start Field Property Verification",
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
