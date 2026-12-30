import "dart:convert";
import "dart:io";
import "package:flutter/material.dart";
import "package:http/http.dart" as http;
import "package:image_picker/image_picker.dart";
import "package:shared_preferences/shared_preferences.dart";
import "../config/app_config.dart";
import "../layout/app_shell.dart";
import "../services/api_service.dart";
import "search_properties_page.dart";

typedef PropertyMap = Map<String, dynamic>;

const Color _navy = Color(0xFF062B55);
const Color _teal = Color(0xFF12A8B0);

String _priceText(dynamic value) {
  final n = num.tryParse("${value ?? ""}".replaceAll(",", ""));
  if (n == null) return "₹ ${value ?? "-"}";
  final s = n.round().toString();
  if (s.length <= 3) return "₹ $s";
  final head = s
      .substring(0, s.length - 3)
      .replaceAllMapped(RegExp(r"\B(?=(\d{2})+$)"), (_) => ",");
  return "₹ $head,${s.substring(s.length - 3)}";
}

class MyPropertiesPage extends StatefulWidget {
  const MyPropertiesPage({super.key});

  @override
  State<MyPropertiesPage> createState() => _MyPropertiesPageState();
}

class _MyPropertiesPageState extends State<MyPropertiesPage> {
  bool _loading = true;
  String? _error;
  String _username = "";
  String _mobile = "";
  String _role = "user";
  final List<PropertyMap> _properties = [];
    final List<PropertyMap> _all = [];
    String _query = "";
  String _category = "All";
  String _city = "All";
  String _area = "All";
  String _status = "All";
  String _bhk = "All";
  String _budget = "All";

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final prefs = await SharedPreferences.getInstance();
    _username = (prefs.getString("user_name") ?? "").trim();
    _mobile = (prefs.getString("user_mobile") ?? "").trim();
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
      final all = _extractList(res).whereType<Map>().map((e) => PropertyMap.from(e)).toList();

      final isAdmin = _role == "admin";
      final keys = {_username.toLowerCase(), _mobile.toLowerCase()}..remove("");
      final mine = isAdmin
          ? all
          : all.where((p) {
              final uploader = (p["uploaded_by"] ?? p["created_by"] ?? p["user_name"] ?? "").toString().trim().toLowerCase();
              final uploaderMob = (p["uploaded_by_mobile"] ?? "").toString().trim().toLowerCase();
              return keys.contains(uploader) || (uploaderMob.isNotEmpty && keys.contains(uploaderMob));
            }).toList();

      if (!mounted) return;
      setState(() {
        _properties
          ..clear()
          ..addAll(mine);
                  _all
          ..clear()
          ..addAll(all);
      });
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
    final areaCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final nearbyCtrl = TextEditingController();
    final sizeCtrl = TextEditingController();
    String category = "Plots";
        String bhk = "";
    String propertyStatus = "Available";
    File? pickedImage;
    bool saving = false;

    final picker = ImagePicker();

    Future<void> pickImage(StateSetter setSheetState) async {
      final source = await showDialog<ImageSource>(
        context: context,
        builder: (d) => SimpleDialog(
          title: const Text("Add Photo"),
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text("Camera"),
              onTap: () => Navigator.pop(d, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text("Gallery"),
              onTap: () => Navigator.pop(d, ImageSource.gallery),
            ),
          ],
        ),
      );
      if (source == null) return;
      final xfile = await picker.pickImage(source: source, imageQuality: 80);
      if (xfile != null) {
        setSheetState(() => pickedImage = File(xfile.path));
      }
    }

    Future<void> save(BuildContext ctx, StateSetter setSheetState) async {
      final missing = [titleCtrl, locationCtrl, areaCtrl, nearbyCtrl, sizeCtrl, priceCtrl, descCtrl].any((c) => c.text.trim().isEmpty);
      if (missing || pickedImage == null) {
        showDialog(context: ctx, builder: (_) => const AlertDialog(content: Text("All fields and image required")));
        return;
      }
      setSheetState(() => saving = true);
      try {
        final uri = Uri.parse(AppConfig.addPropertyUrl);
        final req = http.MultipartRequest("POST", uri)
          ..fields["title"] = titleCtrl.text.trim()
          ..fields["type"] = category
          ..fields["address"] = locationCtrl.text.trim()
          ..fields["location"] = areaCtrl.text.trim()
          ..fields["nearby_location"] = nearbyCtrl.text.trim()
          ..fields["size"] = sizeCtrl.text.trim()
          ..fields["price"] = priceCtrl.text.trim()
          ..fields["description"] = descCtrl.text.trim()
          ..fields["bhk"] = category == "Plots" ? "" : bhk
          ..fields["property_status"] = propertyStatus
          ..fields["uploaded_by"] = _username.isNotEmpty ? _username : _mobile;

        req.files.add(await http.MultipartFile.fromPath("image1", pickedImage!.path));

        final streamed = await req.send();
        final body = await streamed.stream.bytesToString();
        final decoded = jsonDecode(body);

        if (streamed.statusCode >= 200 && streamed.statusCode < 300 && (decoded is! Map || decoded["status"] != false)) {
          if (!ctx.mounted) return;
          Navigator.pop(ctx);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Property saved!")));
          _loadMyProperties();
        } else {
          throw Exception(decoded is Map ? (decoded["message"] ?? body) : body);
        }
      } catch (e) {
        if (!ctx.mounted) return;
        showDialog(context: ctx, builder: (_) => AlertDialog(content: Text("Failed: $e")));
      } finally {
        if (ctx.mounted) setSheetState(() => saving = false);
      }
    }

    Widget field(TextEditingController controller, String label, {TextInputType? type, int lines = 1}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: controller,
            keyboardType: type,
            maxLines: lines,
            decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          ),
        );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text("Add New Property", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _navy)),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: _navy, foregroundColor: Colors.white),
                        onPressed: saving ? null : () => save(ctx, setSheetState),
                        child: Text(saving ? "Saving..." : "Save Property"),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        field(titleCtrl, "Property Title"),
                        field(locationCtrl, "Location (City/District)"),
                        field(areaCtrl, "Area / Mandal"),
                        field(nearbyCtrl, "Nearby Location"),
                        field(sizeCtrl, "Size (sq.ft)", type: TextInputType.number),
                        field(priceCtrl, "Price", type: TextInputType.number),
                        DropdownButtonFormField<String>(
                          value: category,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: "Category", border: OutlineInputBorder()),
                          items: const ["Plots", "Apartments", "Villas", "Independent House", "Commercial"]
                              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) => setSheetState(() => category = v ?? "Plots"),
                        ),
                        const SizedBox(height: 10),
                                                for (final d in [
                          ("BHK", bhk, ["", "1 BHK", "2 BHK", "3 BHK", "4 BHK", "5+ BHK"]),
                          ("Property status", propertyStatus, ["Available", "Booked", "Sold"]),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: DropdownButtonFormField<String>(
                              value: d.$2,
                              decoration: InputDecoration(labelText: d.$1, border: const OutlineInputBorder()),
                              items: [for (final o in d.$3) DropdownMenuItem(value: o, child: Text(o.isEmpty ? "None" : o))],
                              onChanged: (v) => setSheetState(() {
                                if (d.$1 == "BHK") {
                                  bhk = v ?? "";
                                } else {
                                  propertyStatus = v ?? "Available";
                                }
                              }),
                            ),
                          ),
                        field(descCtrl, "Description", lines: 2),
                        OutlinedButton.icon(
                          onPressed: saving ? null : () => pickImage(setSheetState),
                          icon: const Icon(Icons.photo_camera),
                          label: Text(pickedImage == null ? "Pick Property Image" : "Change Image"),
                        ),
                        if (pickedImage != null) ...[
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(pickedImage!, height: 140, fit: BoxFit.cover),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
    String _field(PropertyMap p, String key, [String fallback = ""]) {
    final s = (p[key] ?? "").toString().trim();
    return s.isEmpty ? fallback : s;
  }

  String _budgetOf(PropertyMap p) {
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
    List<PropertyMap> _matchesOf(PropertyMap p) {
    String key(PropertyMap x) => [
          _field(x, "location"),
          _field(x, "area"),
          _field(x, "category"),
          _field(x, "property_status", "Available"),
          _budgetOf(x),
          _field(x, "bhk"),
        ].join("|").toLowerCase();
    final mine = key(p);
        return _properties
        .where((x) =>
            "${x["id"]}" != "${p["id"]}" &&
            
            key(x) == mine)
        .toList();
  }

  void _openMatches(List<PropertyMap> matches) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text("Matching properties (${matches.length})")),
          body: ListView(
            padding: const EdgeInsets.all(12),
            children: [for (final m in matches) _propertyCard(m, showMatches: false)],
          ),
        ),
      ),
    );
  }

   Widget _propertyCard(PropertyMap p, {bool showMatches = true}) {
    final matches = showMatches ? _matchesOf(p) : <PropertyMap>[];
    final title = _field(p, "title", _field(p, "property_name", "Property"));
    final category = _field(p, "category");
    final place = [_field(p, "area"), _field(p, "location")].where((x) => x.isNotEmpty).join(", ");
    final units = _field(p, "total_units").replaceAll(RegExp(r"\.0+$"), "");
    final size = units.isEmpty ? "" : "$units ${_field(p, "units_of_measure", "sq.ft")}";
    final bhkSize = [_field(p, "bhk"), size].where((x) => x.isNotEmpty).join(" • ");
    final rawImg = _field(p, "image1").replaceAll("\\", "/");
    final imgUrl = rawImg.isEmpty
        ? ""
        : rawImg.startsWith("http")
            ? rawImg
            : "https://kirbilifesciences.com/urban-estates-api/$rawImg";

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                                GestureDetector(
                  onTap: imgUrl.isEmpty
                      ? null
                      : () => showDialog(
                            context: context,
                            builder: (ctx) => Dialog(
                              insetPadding: const EdgeInsets.all(12),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: IconButton(
                                      icon: const Icon(Icons.close),
                                      onPressed: () => Navigator.pop(ctx),
                                    ),
                                  ),
                                  Flexible(
                                    child: InteractiveViewer(
                                      maxScale: 5,
                                      child: Image.network(imgUrl,
                                          errorBuilder: (_, __, ___) => const Padding(
                                              padding: EdgeInsets.all(32), child: Text("No Image"))),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      imgUrl,
                      width: 120,
                      height: 95,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 120,
                        height: 95,
                        color: Colors.black12,
                        alignment: Alignment.center,
                        child: const Text("No Image", style: TextStyle(fontSize: 12, color: Colors.black54)),
                      ),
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
                      Text(_priceText(p["price"]),
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _navy)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _navy),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PropertyDetailsPage(property: p, imageUrl: imgUrl.isEmpty ? null : imgUrl, showVisits: false)),
                    ),
                    icon: const Icon(Icons.visibility),
                    label: const Text("View"),
                  ),
                ),
                if (showMatches) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: matches.isEmpty ? null : () => _openMatches(matches),
                      icon: const Icon(Icons.compare_arrows),
                      label: Text("Matches (${matches.length})"),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
        final q = _query.trim().toLowerCase();
    final filtered = _properties.where((p) {
      if (_city != "All" && _field(p, "location") != _city) return false;
      if (_area != "All" && _field(p, "area") != _area) return false;
      if (_category != "All" && _field(p, "category") != _category) return false;
      if (_status != "All" && _field(p, "property_status", "Available") != _status) return false;
      if (_budget != "All" && _budgetOf(p) != _budget) return false;
      if (_bhk != "All" && _field(p, "bhk") != _bhk) return false;
      return q.isEmpty ||
          ["title", "location", "area", "nearby_location", "category"].any((k) => _field(p, k).toLowerCase().contains(q));
    }).toList();
    return AppShell(
      title: "My Properties",
      body: RefreshIndicator(
        onRefresh: _loadMyProperties,
        child: ListView(
          padding: const EdgeInsets.all(12),
                    children: [
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: "Search property, location...",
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
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Center(child: Text("Error: $_error"))
            else if (_properties.isEmpty)
              const Center(child: Text("No properties uploaded yet."))
            else if (filtered.isEmpty)
              const Center(child: Text("No matching properties found."))
            else
              for (final p in filtered) _propertyCard(p),
          ],
        ),
      ),
    );
  }
}
