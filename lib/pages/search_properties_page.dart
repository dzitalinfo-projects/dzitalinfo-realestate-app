import "dart:convert";
import "package:flutter/material.dart";
import "package:http/http.dart" as http;
import "package:shared_preferences/shared_preferences.dart";
import "package:url_launcher/url_launcher.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";
import "../widgets/visit_buttons.dart";

const Color _navy = Color(0xFF062B55);
const Color _teal = Color(0xFF12A8B0);


String _price(dynamic value) {
  final n = num.tryParse("${value ?? ""}".replaceAll(",", ""));
  if (n == null) return "₹ ${value ?? "-"}";
  final s = n.round().toString();
  if (s.length <= 3) return "₹ $s";
  final head = s
      .substring(0, s.length - 3)
      .replaceAllMapped(RegExp(r"\B(?=(\d{2})+$)"), (_) => ",");
  return "₹ $head,${s.substring(s.length - 3)}";
}

Widget _row(IconData icon, String text) {
  if (text.trim().isEmpty) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Icon(icon, size: 16, color: _teal),
        const SizedBox(width: 6),
        Expanded(child: Text(text.trim(), style: const TextStyle(fontSize: 13))),
      ],
    ),
  );
}

void _showImage(BuildContext context, String url) {
  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
          ),
          Flexible(child: InteractiveViewer(maxScale: 5, child: Image.network(url))),
        ],
      ),
    ),
  );
}

class SearchPropertiesPage extends StatefulWidget {
  const SearchPropertiesPage({super.key});

  @override
  State<SearchPropertiesPage> createState() => _SearchPropertiesPageState();
}

class _SearchPropertiesPageState extends State<SearchPropertiesPage> {
  bool _loading = true;
  String? _error;
  String _query = "";
  String _category = "All";
  String _city = "All";
  String _area = "All";
  String _status = "All";
  String _bhk = "All";
  String _budget = "All";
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
      final list = _extractList(res).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (!mounted) return;
      setState(() => _properties = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _buildImageUrl(Map<String, dynamic> p) {
    var img = (p["image1"] ?? "").toString().trim();
    if (img.isEmpty && p["images"] is List && (p["images"] as List).isNotEmpty) {
      img = (p["images"] as List).first.toString().trim();
    }
    if (img.isEmpty) return null;
    return img.startsWith("http") ? img : "${AppConfig.baseUrl}/$img";
  }
    String _field(Map<String, dynamic> p, String key, [String fallback = ""]) {
    final s = (p[key] ?? "").toString().trim();
    return s.isEmpty ? fallback : s;
  }

    String _budgetOf(Map<String, dynamic> p) {
    final n = num.tryParse("${p["price"]}".replaceAll(",", ""));
    if (n == null) return "";
    if (n < 2500000) return "Below 25 L";
    if (n < 5000000) return "25 L - 50 L";
    if (n < 10000000) return "50 L - 1 Cr";
    return "Above 1 Cr";
  }

  void _openFilters() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (_, setSheet) {
          void update(VoidCallback change) {
            setState(change);
            setSheet(() {});
          }

          Widget box(String label, String value, Iterable<String> options, ValueChanged<String> onChanged) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InputDecorator(
                decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    isDense: true,
                    value: value,
                    items: [
                      for (final o in <String>{"All", ...options.where((o) => o.isNotEmpty), value})
                        DropdownMenuItem(value: o, child: Text(o)),
                    ],
                    onChanged: (v) => update(() => onChanged(v ?? "All")),
                  ),
                ),
              ),
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  box("City", _city, _properties.map((p) => _field(p, "location")), (v) {
                    _city = v;
                    _area = "All";
                  }),
                  box(
                    "Location",
                    _area,
                    _properties.where((p) => _city == "All" || _field(p, "location") == _city).map((p) => _field(p, "area")),
                    (v) => _area = v,
                  ),
                  box("Property type", _category, _properties.map((p) => _field(p, "category")), (v) => _category = v),
                  box("Property status", _status, ["Available", "Booked", "Sold"], (v) => _status = v),
                  box("Budget", _budget, ["Below 25 L", "25 L - 50 L", "50 L - 1 Cr", "Above 1 Cr"], (v) => _budget = v),
                  box("BHK", _bhk, ["1 BHK", "2 BHK", "3 BHK", "4 BHK", "5+ BHK"], (v) => _bhk = v),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () => update(() {
                          _city = _area = _category = _status = _budget = _bhk = "All";
                        }),
                        child: const Text("Clear all"),
                      ),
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
  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final categories = [
      "All",
      ...{for (final p in _properties) (p["category"] ?? "").toString().trim()}.where((c) => c.isNotEmpty),
    ];
    final filtered = _properties.where((p) {
            if (_city != "All" && _field(p, "location") != _city) return false;
      if (_area != "All" && _field(p, "area") != _area) return false;
      if (_status != "All" && _field(p, "property_status", "Available") != _status) return false;
      if (_bhk != "All" && _field(p, "bhk") != _bhk) return false;
      if (_category != "All" && (p["category"] ?? "").toString().trim() != _category) return false;
           if (_budget != "All" && _budgetOf(p) != _budget) return false;
      return q.isEmpty ||
          ["title", "location", "area", "nearby_location", "category"].any((k) => (p[k] ?? "").toString().toLowerCase().contains(q));
    }).toList();

    return AppShell(
      title: "Search Properties",
      body: RefreshIndicator(
        onRefresh: _loadProperties,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: "Search location...",
                prefixIcon: const Icon(Icons.search),
                                suffixIcon: IconButton(
                  icon: Icon(
                    Icons.tune,
                    color: [_city, _area, _category, _status, _budget, _bhk].any((v) => v != "All") ? _teal : _navy,
                  ),
                  onPressed: _openFilters,
                ),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
                        const SizedBox(height: 12),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_error != null)
              Text("Error: $_error")
            else if (filtered.isEmpty)
              const Center(child: Text("No matching properties found."))
            else
              for (final p in filtered) _propertyCard(p),
          ],
        ),
      ),
    );
  }

  Widget _propertyCard(Map<String, dynamic> p) {
    final imageUrl = _buildImageUrl(p);
    final title = _field(p, "title", "Property");
    final category = _field(p, "category");
    final place = [_field(p, "area"), _field(p, "location")].where((x) => x.isNotEmpty).join(", ");
    final units = _field(p, "total_units").replaceAll(RegExp(r"\.0+$"), "");
    final size = units.isEmpty ? "" : "$units ${_field(p, "units_of_measure", "sq.ft")}";
    final bhkSize = [_field(p, "bhk"), size].where((x) => x.isNotEmpty).join(" • ");

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PropertyDetailsPage(property: p, imageUrl: imageUrl)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              GestureDetector(
                onTap: imageUrl == null ? null : () => _showImage(context, imageUrl),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    imageUrl ?? "",
                    width: 120,
                    height: 95,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(width: 120, height: 95, color: Colors.black12, child: const Icon(Icons.home)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(category.isEmpty ? title : "$title ($category)",
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _navy)),
                    if (place.isNotEmpty) Text(place, style: const TextStyle(fontSize: 12)),
                    if (bhkSize.isNotEmpty) Text(bhkSize, style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(_price(p["price"]),
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _navy)),
                        ),
                        const CircleAvatar(
                          radius: 12,
                          backgroundColor: _navy,
                          child: Icon(Icons.arrow_forward, size: 15, color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PropertyDetailsPage extends StatelessWidget {
    final Map<String, dynamic> property;
  final String? imageUrl;
  final bool showVisits;
  const PropertyDetailsPage({super.key, required this.property, this.imageUrl, this.showVisits = true});

  String _text(String key) => (property[key] ?? "").toString().trim();

  Future<void> _contact(BuildContext context, bool whatsapp) async {
    const base = "https://kirbilifesciences.com/urban-estates-api";
    try {
      var number = "";
      for (final key in ["uploaded_by_mobile", "owner_mobile", "uploaded_by"]) {
        if (RegExp(r"^\d{10,}$").hasMatch(_text(key))) {
          number = _text(key);
          break;
        }
      }
      if (number.isEmpty) {
        final res = await http.get(Uri.parse("$base/users.php"));
        final body = jsonDecode(res.body);
        for (final u in (body is List ? body : body["data"] ?? [])) {
          if ("${u["username"]}".toLowerCase() == _text("uploaded_by").toLowerCase()) {
            number = "${u["mobile"] ?? ""}";
          }
        }
      }
      if (number.length < 10) throw "Owner mobile number not available";
      number = number.substring(number.length - 10);

      final prefs = await SharedPreferences.getInstance();
      final mobile = prefs.getString("user_mobile") ?? "";
      final now = DateTime.now();
      await http.post(
        Uri.parse("$base/visits.php"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "action": "schedule_visit",
          "property_id": int.tryParse(_text("id")) ?? 0,
          "user_name": prefs.getString("user_name") ?? mobile,
          "mobile_number": mobile,
          "visit_date": now.toString().substring(0, 10),
          "visit_time": now.toString().substring(11, 16),
          "details": "by visit mobile",
          "uploaded_by": _text("uploaded_by"),
        }),
      );
      await launchUrl(
        Uri.parse(whatsapp ? "https://wa.me/91$number" : "tel:$number"),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      if (context.mounted) {
        showDialog(context: context, builder: (_) => AlertDialog(content: Text("$e")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    const heading = TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _navy);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text("Property Details"), backgroundColor: _navy, foregroundColor: Colors.white),
      body: ListView(
        children: [
          if (url != null)
            GestureDetector(
              onTap: () => _showImage(context, url),
              child: Image.network(
                url,
                height: 240,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_price(property["price"]), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: _navy)),
                Text(_text("title"), style: heading),
                                _row(Icons.category, "Category: ${_text("category")}"),
                _row(Icons.location_city, "City: ${_text("location")}"),
                _row(Icons.location_on, "Area: ${_text("area")}"),
                _row(Icons.near_me, "Nearby: ${_text("nearby_location")}"),
                _row(Icons.bed, "BHK: ${_text("bhk")}"),
                                FutureBuilder<dynamic>(
                  future: ApiService.get(AppConfig.leadsUrl),
                  builder: (_, snapshot) {
                    final res = snapshot.data;
                    final list = res is List ? res : (res is Map ? res["data"] : null);
                    var lead = {};
                    for (final l in (list is List ? list : [])) {
                      if (l is Map && "${l["property_id"]}" == _text("id") && "${l["source"] ?? ""}".isEmpty) {
                        lead = l;
                      }
                    }
                    String clean(dynamic v) => "${v ?? ""}".trim().replaceAll(RegExp(r"\.0+$"), "");
                    final sizes = [_text("total_units"), lead["size_to"] ?? _text("size_to")].map(clean).where((v) => v.isNotEmpty).join(" - ");
                    final budget = [_text("price"), lead["price_to"] ?? _text("price_to")].map(clean).where((v) => v.isNotEmpty).map(_price).join(" - ");
                    return Column(
                      children: [
                        _row(Icons.square_foot, "Sq.ft: $sizes"),
                        _row(Icons.currency_rupee, "Budget: $budget"),
                      ],
                    );
                  },
                ),
                _row(Icons.info_outline, "Status: ${_text("property_status")}"),
                _row(Icons.description,
                    "Description: ${_text("description").isNotEmpty ? _text("description") : _text("fullDesc")}"),
                const SizedBox(height: 10),
                const Text("Owner Details", style: heading),
                _row(Icons.person, _text("uploaded_by")),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _navy),
                        onPressed: () => _contact(context, false),
                        icon: const Icon(Icons.call),
                        label: const Text("Call"),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.green),
                        onPressed: () => _contact(context, true),
                        icon: const Icon(Icons.chat),
                        label: const Text("WhatsApp"),
                      ),
                    ),
                  ],
                ),
                                if (showVisits) VisitButtons(property: property),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
