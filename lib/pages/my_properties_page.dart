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
  String short(num x) => x.toStringAsFixed(2).replaceAll(RegExp(r"\.?0+$"), "");
  if (n >= 10000000) return "₹ ${short(n / 10000000)} Cr";
  if (n >= 100000) return "₹ ${short(n / 100000)} Lakh";
  return "₹ ${n.toInt()}";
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

  Widget _propertyCard(PropertyMap p) {
    final title = (p["title"] ?? p["property_name"] ?? "Property").toString();
    final place = [p["area"], p["location"]].map((x) => (x ?? "").toString()).where((x) => x.isNotEmpty).join(", ");
    final size = "${p["total_units"] ?? ""} ${p["units_of_measure"] ?? ""}".trim();
    final status = (p["status"] ?? "Active").toString();
    final pending = status.toLowerCase() == "pending";
    final rawImg = (p["image1"] ?? "").toString().replaceAll("\\", "/");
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
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    imgUrl,
                    width: 120,
                    height: 95,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(width: 120, height: 95, color: Colors.black12, child: const Icon(Icons.home)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: pending ? Colors.orange : Colors.green,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            pending ? "Pending" : "Active",
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      Text(_priceText(p["price"]), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _navy)),
                      Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                     Text("${p["category"] ?? ""}", style: const TextStyle(fontSize: 12, color: _teal, fontWeight: FontWeight.w700)),
                      if (place.isNotEmpty)
                        Row(
                          children: [
                            const Icon(Icons.location_on, size: 15, color: _teal),
                            const SizedBox(width: 4),
                            Expanded(child: Text(place, style: const TextStyle(fontSize: 12))),
                          ],
                        ),
                      if (size.isNotEmpty) Text(size, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _navy),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => PropertyDetailsPage(property: p, imageUrl: imgUrl.isEmpty ? null : imgUrl)),
                ),
                icon: const Icon(Icons.visibility),
                label: const Text("View"),
              ),
            ),
          ],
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
          padding: const EdgeInsets.all(12),
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _teal,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _openAddPropertySheet,
              icon: const Icon(Icons.add_home),
              label: const Text("Add New Property", style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Center(child: Text("Error: $_error"))
            else if (_properties.isEmpty)
              const Center(child: Text("No properties uploaded yet."))
            else
              for (final p in _properties) _propertyCard(p),
          ],
        ),
      ),
    );
  }
}
