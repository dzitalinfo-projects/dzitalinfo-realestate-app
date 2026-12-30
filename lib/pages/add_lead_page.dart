import "dart:convert";
import "dart:io";
import "package:flutter/material.dart";
import "package:http/http.dart" as http;
import "package:image_picker/image_picker.dart";
import "package:shared_preferences/shared_preferences.dart";
import "../config/app_config.dart";

class AddLeadPage extends StatefulWidget {
  final Map<String, dynamic>? lead; // null = new lead
  const AddLeadPage({super.key, this.lead});

  @override
  State<AddLeadPage> createState() => _AddLeadPageState();
}

class _AddLeadPageState extends State<AddLeadPage> {
  static const _customerLabels = {
    "customer_name": "Customer Name *",
    "mobile_number": "Mobile Number *",
    "email": "Mail ID",
    "customer_location": "Location",
    "customer_district": "District",
  };

  static const _propertyLabels = {
    "title": "Property Title *",
    "location": "City / District *",
    "area": "Area / Mandal",
    "nearby_location": "Nearby Location",
        "total_units": "Sq.ft From",
    "size_to": "Sq.ft To",
    "price": "Budget From *",
    "price_to": "Budget To *",
  };

  static const _labels = {
    ..._customerLabels,
    ..._propertyLabels,
    "description": "Description",
  };

  late final Map<String, TextEditingController> _text = {
    for (final k in _labels.keys)
      k: TextEditingController(text: "${widget.lead?[k] ?? ""}"),
  };

  late String _category = _initial("category", "Plots");
  late String _bhk = _initial("bhk", "");
  late String _status = _initial("property_status", "Available");
  File? _image;
  bool _saving = false;

  String _initial(String key, String fallback) =>
      "${widget.lead?[key] ?? fallback}";

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

    Future<void> _pickImage() async {
    final source = await _chooseSource();
    if (source == null) return;
    final x = await ImagePicker()
        .pickImage(source: source, imageQuality: 80);
    if (x != null && mounted) setState(() => _image = File(x.path));
  }

  Future<void> _save() async {
    String v(String k) => _text[k]!.text.trim();
        final required = ["customer_name", "title", "location", "price", "price_to"];
    if (required.any((k) => v(k).isEmpty) ||
        v("mobile_number").replaceAll(RegExp(r"[^0-9]"), "").length < 10) {
      _message("Fill the * fields with a valid mobile number");
      return;
    }
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = (prefs.getString("user_name") ?? "").trim();
      final req = http.MultipartRequest(
          "POST", Uri.parse(AppConfig.leadsUrl))
        ..fields.addAll({for (final k in _labels.keys) k: v(k)})
        ..fields["category"] = _category
        ..fields["bhk"] = _bhk
        ..fields["property_status"] = _status
        ..fields["uploaded_by"] =
            name.isNotEmpty ? name : (prefs.getString("user_mobile") ?? "");
      if (widget.lead != null) req.fields["id"] = "${widget.lead!["id"]}";
      if (_image != null) {
        req.files
            .add(await http.MultipartFile.fromPath("image", _image!.path));
      }
      final res = await req.send();
      final data = jsonDecode(await res.stream.bytesToString());
      if (data["status"] != true) throw Exception(data["message"]);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _message("Failed: $e");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _heading(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      child: Text(text,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
    );
  }

  Widget _input(String key) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: _text[key],
        maxLines: key == "description" ? 3 : 1,
        keyboardType: key == "email"
            ? TextInputType.emailAddress
            : key == "mobile_number"
                ? TextInputType.phone
                   : ["price", "price_to", "total_units", "size_to"].contains(key)
                    ? TextInputType.number
                    : TextInputType.text,
        decoration: InputDecoration(
            labelText: _labels[key], border: const OutlineInputBorder()),
      ),
    );
  }

  Widget _dropdown(String label, String value, List<String> options,
      ValueChanged<String> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(
            labelText: label, border: const OutlineInputBorder()),
        items: [
          for (final o in {...options, value})
            DropdownMenuItem(value: o, child: Text(o.isEmpty ? "None" : o)),
        ],
        onChanged: (v) => setState(() => onChanged(v ?? value)),
      ),
    );
  }
    Future<ImageSource?> _chooseSource() {
    return showDialog<ImageSource>(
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
  }
  @override
  Widget build(BuildContext context) {
    final oldImage = "${widget.lead?["image"] ?? ""}";
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.lead == null ? "Add Lead" : "Update Lead")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _heading("Customer Details"),
          for (final k in _customerLabels.keys) _input(k),
          _heading("Requirements"),
          for (final k in _propertyLabels.keys) _input(k),
          _dropdown(
              "Category",
              _category,
              ["Plots", "Apartments", "Villas", "Independent House", "Commercial"],
              (v) => _category = v),
          _dropdown(
              "BHK",
              _bhk,
              ["", "1 BHK", "2 BHK", "3 BHK", "4 BHK", "5+ BHK"],
              (v) => _bhk = v),
          _dropdown("Property status", _status,
              ["Available", "Booked", "Sold"], (v) => _status = v),
          _input("description"),
          OutlinedButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.photo_library),
            label: Text(_image == null && oldImage.isEmpty
                ? "Pick Property Image"
                : "Change Image"),
          ),
          if (_image != null)
            Image.file(_image!, height: 140)
          else if (oldImage.isNotEmpty)
            Image.network("${AppConfig.baseUrl}/$oldImage", height: 140),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? "Saving..." : "Save Lead"),
          ),
        ],
      ),
    );
  }
}