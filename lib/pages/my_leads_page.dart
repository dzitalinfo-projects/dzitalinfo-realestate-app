import "package:flutter/material.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:url_launcher/url_launcher.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";
import "add_lead_page.dart";
import "search_properties_page.dart";

const Color _navy = Color(0xFF062B55);
const Color _teal = Color(0xFF12A8B0);
const Color _green = Color(0xFF16A34A);

String _toPhone(String raw) {
  var digits = raw.replaceAll(RegExp(r"[^0-9]"), "").replaceFirst(RegExp(r"^0+"), "");
  if (digits.length == 10) digits = "91$digits";
  return digits.length >= 11 ? digits : "";
}

Future<void> _openCall(String phone) async {
  final p = _toPhone(phone);
  if (p.isEmpty) return;
  await launchUrl(Uri.parse("tel:+$p"), mode: LaunchMode.externalApplication);
}

Future<void> _openWhatsApp(String phone) async {
  final p = _toPhone(phone);
  if (p.isEmpty) return;
  await launchUrl(Uri.parse("https://wa.me/$p"), mode: LaunchMode.externalApplication);
}

Widget _roundButton(IconData icon, VoidCallback onTap) {
  return InkWell(
    onTap: onTap,
    customBorder: const CircleBorder(),
    child: CircleAvatar(radius: 18, backgroundColor: _green, child: Icon(icon, size: 18, color: Colors.white)),
  );
}
String _rupees(dynamic value) {
  final text = "${value ?? ""}".trim();
  if (text.isEmpty) return "";
  final n = num.tryParse(text.replaceAll(",", ""));
  if (n == null) return "₹ $text";
  final s = n.round().toString();
  if (s.length <= 3) return "₹ $s";
  final head = s.substring(0, s.length - 3).replaceAllMapped(RegExp(r"\B(?=(\d{2})+$)"), (_) => ",");
  return "₹ $head,${s.substring(s.length - 3)}";
}

String _sqft(Map<String, dynamic> p) {
  final sizes = [p["total_units"], p["size_to"]]
      .map((v) => "${v ?? ""}".trim().replaceAll(RegExp(r"\.0+$"), ""))
      .where((v) => v.isNotEmpty)
      .join(" - ");
  return sizes.isEmpty ? "" : "$sizes sq.ft";
}
class MyLeadsPage extends StatefulWidget {
  const MyLeadsPage({super.key});

  @override
  State<MyLeadsPage> createState() => _MyLeadsPageState();
}

class _MyLeadsPageState extends State<MyLeadsPage> {
  bool _loading = true;
  String? _error;
  String _search = "";
  Set<String> _me = {};
  bool _isAdmin = false;
  bool _canAdd = false;

  List<Map<String, dynamic>> _properties = [];
  List<Map<String, dynamic>> _visits = [];
  List<Map<String, dynamic>> _leads = [];
  List<Map<String, dynamic>> _allRows = [];
  final Map<String, String> _filters = {};

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final prefs = await SharedPreferences.getInstance();
    _me = [prefs.getString("user_name"), prefs.getString("user_mobile")]
        .map((x) => (x ?? "").trim().toLowerCase())
        .where((x) => x.isNotEmpty)
        .toSet();
    final role = (prefs.getString("user_role") ?? "").trim().toLowerCase();
    _isAdmin = role == "admin";
    _canAdd = _isAdmin || role.contains("executive");
    await _fetchData();
  }

  List<Map<String, dynamic>> _extractList(dynamic res) {
    dynamic list = res;
    if (res is Map) list = res["data"] ?? res["visits"] ?? res["properties"];
    if (list is! List) return [];
    return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  String _safeText(dynamic value, [String fallback = ""]) {
    final s = (value ?? "").toString().trim();
    return s.isEmpty ? fallback : s;
  }

  bool _mine(dynamic value) => _me.contains(_safeText(value).toLowerCase());

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiService.get("${AppConfig.searchPropertiesUrl}?all=1"),
        ApiService.get(AppConfig.visitsUrl).catchError((_) => []),
        ApiService.get(AppConfig.leadsUrl).catchError((_) => []),
      ]);
      if (!mounted) return;
      setState(() {
        _properties = _extractList(results[0]);
        _visits = _extractList(results[1]);
        _leads = _extractList(results[2]);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> _buildRows() {
    final propMap = <String, Map<String, dynamic>>{};
    for (final p in _properties) {
      propMap[_safeText(p["id"])] = p;
    }

    final rows = <Map<String, dynamic>>[];
    final visitedIds = <String>{};

    for (final v in _visits) {
      final pid = _safeText(v["property_id"]);
      visitedIds.add(pid);
      final p = propMap[pid];
      if (p == null) continue;
      if (!_isAdmin && !_mine(p["uploaded_by"]) && !_mine(v["user_name"]) && !_mine(v["mobile_number"]) && !_mine(v["uploaded_by"])) continue;

      final details = _safeText(v["details"]);
      final remarks = details.toLowerCase().contains("by visit mobile")
          ? "by visit mobile"
          : (details.isNotEmpty ? "$details - by schedule visit" : "by schedule visit");
      final dt = [_safeText(v["visit_date"]), _safeText(v["visit_time"])].where((s) => s.isNotEmpty).join(" ");

      rows.add({
        "property": p,
        "user_name": _safeText(v["user_name"], "-"),
        "mobile": _safeText(v["mobile_number"], "Not available"),
        "visit_dt": dt.isEmpty ? "Not scheduled" : dt,
        "remarks": remarks,
      });
    }

    for (final p in _properties) {
      if (visitedIds.contains(_safeText(p["id"]))) continue;
      if (!_safeText(p["remarks"]).toLowerCase().contains("by visit mobile")) continue;
      if (!_isAdmin && !_mine(p["uploaded_by"])) continue;
      rows.add({
        "property": p,
        "user_name": _safeText(p["uploaded_by"], "-"),
        "mobile": _safeText(p["uploaded_by_mobile"] ?? p["owner_mobile"] ?? p["mobile"], "Not available"),
        "visit_dt": "Not scheduled",
        "remarks": _safeText(p["remarks"]),
      });
    }

    for (final l in _leads) {
            if (_safeText(l["source"]).isNotEmpty) continue;
      if (!_isAdmin && !_mine(l["uploaded_by"])) continue;
      rows.add({
        "lead": l,
        "property": l,
        "user_name": _safeText(l["customer_name"], "-"),
        "mobile": _safeText(l["mobile_number"]),
        "visit_dt": "Not scheduled",
        "remarks": "added lead",
      });
    }

    final unique = <String, Map<String, dynamic>>{};
    for (final r in rows) {
      final p = r["property"] as Map<String, dynamic>;
      final phone = _toPhone("${r["mobile"]}");
      final key = [phone.isEmpty ? r["user_name"] : phone, p["title"], p["category"], p["area"], p["location"]].join("|").toLowerCase();
      if (r["lead"] != null || !unique.containsKey(key)) unique[key] = r;
    }
    rows
      ..clear()
      ..addAll(unique.values);
    _allRows = rows;
    final q = _search.trim().toLowerCase();
    return rows.where((r) {
      if (_filters.entries.any((f) => _value(r, f.key) != f.value)) return false;
      final p = r["property"] as Map<String, dynamic>;
      final text = "${r["user_name"]} ${r["mobile"]} ${p["email"] ?? ""} ${r["visit_dt"]} ${r["remarks"]} ${p["title"]} ${p["location"]} ${p["area"]}";
      return text.toLowerCase().contains(q);
    }).toList();
  }

  String _value(Map<String, dynamic> r, String key) {
    final p = r["property"] as Map<String, dynamic>;
    switch (key) {
      case "City": return _safeText(p["location"]);
      case "Location": return _safeText(p["area"]);
      case "Property type": return _safeText(p["category"]);
      case "Source":
        if (r["lead"] != null) return "added lead";
        return "${r["remarks"]}".toLowerCase().contains("by visit mobile") ? "by visit mobile" : "by schedule visit";
      case "Property status": return _safeText(p["property_status"]);
      case "BHK": return _safeText(p["bhk"]);
    }
    // Budget
    final s = _safeText(p["price"]).toLowerCase().replaceAll(",", "");
    var n = double.tryParse(RegExp(r"\d+(\.\d+)?").firstMatch(s)?.group(0) ?? "");
    if (n == null) return "";
    if (s.contains("cr")) {
      n *= 10000000;
    } else if (s.contains("l")) {
      n *= 100000;
    }
    if (n < 2500000) return "Below 25 L";
    if (n < 5000000) return "25 L - 50 L";
    if (n < 10000000) return "50 L - 1 Cr";
    return "Above 1 Cr";
  }

  Future<void> _openLeadForm([Map<String, dynamic>? lead]) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => AddLeadPage(lead: lead)));
    if (saved == true) _fetchData();
  }

  void _openFilters() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (_, setSheet) {
          void update(VoidCallback change) {
            setState(change);
            setSheet(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (final key in ["City", "Location", "Property type", "Source", "Property status", "Budget", "BHK"])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InputDecorator(
                        decoration: InputDecoration(labelText: key, border: const OutlineInputBorder()),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            isExpanded: true,
                            isDense: true,
                            value: _filters[key],
                            items: [
                              const DropdownMenuItem<String?>(value: null, child: Text("All")),
                              for (final o in <String>{
                                ..._allRows
                                    .where((r) => key != "Location" || _filters["City"] == null || _value(r, "City") == _filters["City"])
                                    .map((r) => _value(r, key))
                                    .where((x) => x.isNotEmpty),
                                if (_filters[key] != null) _filters[key]!,
                              })
                                DropdownMenuItem<String?>(value: o, child: Text(o)),
                            ],
                            onChanged: (v) => update(() {
                              v == null ? _filters.remove(key) : _filters[key] = v;
                              if (key == "City") _filters.remove("Location");
                            }),
                          ),
                        ),
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(onPressed: () => update(_filters.clear), child: const Text("Clear all")),
                      FilledButton(onPressed: () => Navigator.pop(sheetContext), child: const Text("Done")),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
     List<Map<String, dynamic>> _matchesFor(Map<String, dynamic> r) {
    final p = r["property"] as Map<String, dynamic>;
    num? number(dynamic v) => num.tryParse(_safeText(v).replaceAll(",", ""));
    bool within(dynamic v, num? from, num? to) {
      if (to == null) return true;
      final n = number(v);
      return n != null && (from == null || n >= from) && n <= to;
    }

    final priceTo = number(p["price_to"]);
    final keys = ["City", "Location", "Property type", "Property status", "BHK", if (priceTo == null) "Budget"];
    String keyOf(Map<String, dynamic> row) => keys.map((k) {
          final v = _value(row, k);
          return k == "Property status" && v.isEmpty ? "Available" : v;
        }).join("|").toLowerCase();

    final ownId = _safeText(r["lead"] != null ? p["property_id"] : p["id"]);
    final mine = keyOf(r);
    final otherLeadIds = _leads
        .where((l) => _safeText(l["source"]).isEmpty && !_isAdmin && !_mine(l["uploaded_by"]))
        .map((l) => _safeText(l["property_id"]))
        .toSet();
    return _properties
        .where((x) =>
            _safeText(x["id"]) != ownId &&
            !otherLeadIds.contains(_safeText(x["id"])) &&
            keyOf({"property": x}) == mine &&
            within(x["price"], number(p["price"]), priceTo) &&
            within(x["total_units"], number(p["total_units"]), number(p["size_to"])))
        .toList();
  }
  void _openMatches(List<Map<String, dynamic>> matches) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text("Matching properties (${matches.length})")),
          body: ListView(
            padding: const EdgeInsets.all(12),
            children: [for (final m in matches) _matchTile(m)],
          ),
        ),
      ),
    );
  }

  Widget _matchTile(Map<String, dynamic> m) {
    final raw = _safeText(m["image1"]).replaceAll("\\", "/");
    final url = raw.isEmpty || raw.startsWith("http") ? raw : "${AppConfig.baseUrl}/$raw";
    return Card(
      child: ListTile(
        leading: url.isEmpty
            ? const Icon(Icons.home, size: 40)
            : Image.network(url, width: 56, height: 56, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.home, size: 40)),
        title: Text(_safeText(m["title"], "Property")),
        subtitle: Text("₹ ${_safeText(m["price"], "-")}\n${_safeText(m["category"])} • ${_safeText(m["area"])}, ${_safeText(m["location"])}"),
        isThreeLine: true,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PropertyDetailsPage(property: m, imageUrl: url.isEmpty ? null : url)),
        ),
      ),
    );
  }

  Widget _leadCard(Map<String, dynamic> r) {
    final p = r["property"] as Map<String, dynamic>;
    final name = r["user_name"].toString();
    final mobile = r["mobile"].toString();
    
    final hasPhone = _toPhone(mobile).isNotEmpty;
        final matches = _matchesFor(r);
            final custPlace = [p["customer_location"], p["customer_district"]].map((v) => _safeText(v)).where((v) => v.isNotEmpty).join(", ");
    final place = [p["area"], p["location"]].map((v) => _safeText(v)).where((v) => v.isNotEmpty).join(", ");
    final bhkSize = [_safeText(p["bhk"]), _sqft(p)].where((v) => v.isNotEmpty).join(" • ");
    final money = [_rupees(p["price"]), _rupees(p["price_to"])].where((v) => v.isNotEmpty).join(" - ");

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LeadDetailsPage(lead: r))),
        leading: CircleAvatar(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          child: Text(name.isEmpty ? "?" : name[0].toUpperCase()),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800, color: _navy)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
                        if (custPlace.isNotEmpty) Text(custPlace),
            const SizedBox(height: 4),
            const Text("Requirements:", style: TextStyle(fontSize: 12, color: _teal, fontWeight: FontWeight.w700)),
            Text("${_safeText(p["title"], "Property")} (${_safeText(p["category"], "-")})",
                style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black87)),
            if (place.isNotEmpty) Text(place),
            if (bhkSize.isNotEmpty) Text(bhkSize),
            if (money.isNotEmpty) Text(money, style: const TextStyle(fontWeight: FontWeight.w800, color: _navy)),
            Text("${r["remarks"]}", maxLines: 2, overflow: TextOverflow.ellipsis),
                        TextButton.icon(
              onPressed: matches.isEmpty ? null : () => _openMatches(matches),
              icon: const Icon(Icons.compare_arrows, size: 18),
              label: Text("${matches.length} Matches"),
            ),
          ],
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasPhone) ...[
              _roundButton(Icons.call, () => _openCall(mobile)),
              const SizedBox(width: 8),
              _roundButton(Icons.chat, () => _openWhatsApp(mobile)),
            ],
            if (_canAdd && r["lead"] != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit, color: _navy),
                onPressed: () => _openLeadForm(r["lead"] as Map<String, dynamic>),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _buildRows();

    return AppShell(
      title: "My Leads (${rows.length})",
      body: Column(
        children: [
          if (_canAdd)
            TextButton.icon(
              onPressed: () => _openLeadForm(),
              icon: const Icon(Icons.person_add),
              label: const Text("Add Lead"),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: "Search name, mobile, property...",
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: Icon(Icons.tune, color: _filters.isEmpty ? _navy : _teal),
                  onPressed: _openFilters,
                ),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text("Error: $_error", textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
                            const SizedBox(height: 10),
                            ElevatedButton(onPressed: _fetchData, child: const Text("Retry")),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchData,
                        child: rows.isEmpty
                            ? ListView(children: const [SizedBox(height: 80), Center(child: Text("No matching leads."))])
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                itemCount: rows.length,
                                itemBuilder: (_, i) => _leadCard(rows[i]),
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}

class LeadDetailsPage extends StatelessWidget {
  final Map<String, dynamic> lead;
  const LeadDetailsPage({super.key, required this.lead});

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, color: _navy))),
          Expanded(child: Text(value.isEmpty ? "-" : value)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = lead["property"] as Map<String, dynamic>;
    final name = lead["user_name"].toString();
    final mobile = lead["mobile"].toString();
        final raw = "${p["image"] ?? p["image1"] ?? ""}".trim().replaceAll("\\", "/");
    final imgUrl = raw.isEmpty || raw.startsWith("http") ? raw : "${AppConfig.baseUrl}/$raw";
    const noImage = SizedBox(height: 120, child: Center(child: Text("No Image")));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text("Lead Details"), backgroundColor: _navy, foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: _teal,
                foregroundColor: Colors.white,
                child: Text(name.isEmpty ? "?" : name[0].toUpperCase(), style: const TextStyle(fontSize: 26)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: _navy)),
                    Text(mobile),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 28),
                    if (imgUrl.isEmpty)
            noImage
          else
            GestureDetector(
              onTap: () => showDialog(
                context: context,
                builder: (ctx) => Dialog(
                  insetPadding: const EdgeInsets.all(12),
                  child: InteractiveViewer(
                    maxScale: 5,
                    child: Image.network(imgUrl, errorBuilder: (_, __, ___) => noImage),
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(imgUrl,
                    height: 200, width: double.infinity, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => noImage),
              ),
            ),
          const SizedBox(height: 12),
                    _line("Property", "${p["title"] ?? ""}"),
          _line("Category", "${p["category"] ?? ""}"),
          _line("City", "${p["location"] ?? ""}"),
          _line("Area", "${p["area"] ?? ""}"),
          _line("Nearby", "${p["nearby_location"] ?? ""}"),
          _line("BHK", "${p["bhk"] ?? ""}"),
          _line("Sq.ft", _sqft(p)),
          _line("Budget", [_rupees(p["price"]), _rupees(p["price_to"])].where((v) => v.isNotEmpty).join(" - ")),
          _line("Status", "${p["property_status"] ?? ""}"),
          _line("Description", "${p["description"] ?? p["fullDesc"] ?? ""}"),
          if (lead["lead"] != null) ...[
            _line("Mail ID", "${p["email"] ?? ""}"),
            _line("Cust. location", "${p["customer_location"] ?? ""}"),
            _line("Cust. district", "${p["customer_district"] ?? ""}"),
          ],
          _line("Visit date", "${lead["visit_dt"]}"),
          _line("Remarks", "${lead["remarks"]}"),
          const SizedBox(height: 16),
          if (_toPhone(mobile).isNotEmpty)
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _navy),
                    onPressed: () => _openCall(mobile),
                    icon: const Icon(Icons.call),
                    label: const Text("Call"),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _green),
                    onPressed: () => _openWhatsApp(mobile),
                    icon: const Icon(Icons.chat),
                    label: const Text("WhatsApp"),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}