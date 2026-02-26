import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'loading_screen.dart';
import 'results_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const Color bg = Color(0xFFF3E2CF);
  static const Color title = Color(0xFFC0573E);
  static const Color btn = Color(0xFFC57C63);
  static const Color sub = Color(0xFF6A4A40);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _selectedBytes;

  static const _consentKey = 'photo_consent_v1';

  Future<bool> _ensurePhotoConsent() async {
    final prefs = await SharedPreferences.getInstance();
    final alreadyAccepted = prefs.getBool(_consentKey) ?? false;
    if (alreadyAccepted) return true;

    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text("Photo access"),
          content: const Text(
            "To match your vibe, the app needs access to a photo you choose.\n\n"
            "What happens:\n"
            "• You select a photo (or take one)\n"
            "• The image is used to generate music suggestions\n\n"
            "We do not store your photo on this device beyond this session unless you choose to save results.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Not now"),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("I agree"),
            ),
          ],
        );
      },
    );

    if (accepted == true) {
      await prefs.setBool(_consentKey, true);
      return true;
    }
    return false;
  }

  Future<bool> _requestPermissionFor(ImageSource source) async {
    if (kIsWeb) return true;

    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();
      return status.isGranted;
    }

    final photos = await Permission.photos.request();
    if (photos.isGranted) return true;

    final storage = await Permission.storage.request();
    return storage.isGranted;
  }

  Future<ImageSource?> _chooseSourceSheet() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: const Color(0xFFF7EBDC),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(CupertinoIcons.camera),
                  title: const Text("Take a photo"),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(CupertinoIcons.photo),
                  title: const Text("Choose from gallery"),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _onUploadPhotoTap() async {
    try {
      final consentOk = await _ensurePhotoConsent();
      if (!consentOk) return;

      final source = await _chooseSourceSheet();
      if (source == null) return;

      final permOk = await _requestPermissionFor(source);
      if (!permOk) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Permission denied. Please allow access in settings."),
          ),
        );
        return;
      }

      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1200,
      );

      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      setState(() => _selectedBytes = bytes);

      _showPreviewSheet(bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Image picker error: $e")),
      );
    }
  }

  Uri _backendUrl() {
    return kIsWeb
        ? Uri.parse("http://localhost:8000/recommend")
        : Uri.parse("http://10.0.2.2:8000/recommend");
  }

  // Unified backend call: supports either image OR text
  Future<Map<String, dynamic>> _callBackend({Uint8List? imageBytes, String? text}) async {
    final response = await http.post(
      _backendUrl(),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "image_base64": imageBytes != null ? base64Encode(imageBytes) : null,
        "text": text,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("Backend error ${response.statusCode}: ${response.body}");
    }

    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) {
      throw Exception("Unexpected backend response format");
    }
    return data;
  }

  void _navigateToResultsFromData(Map<String, dynamic> data) {
    final vibe = (data["vibe"] is Map)
        ? Map<String, dynamic>.from(data["vibe"])
        : <String, dynamic>{};

    final topMatches = (data["top_matches"] as List?) ?? const [];
    final igPicks = (data["ig_picks"] as List?) ?? const [];

    final notes = (data["notes"] is Map)
        ? Map<String, dynamic>.from(data["notes"])
        : null;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ResultsScreen(
          vibe: vibe,
          topMatches: topMatches,
          igPicks: igPicks,
          notes: notes,
        ),
      ),
    );
  }

  Future<void> _startLoadingAndFetch({Uint8List? imageBytes, String? text}) async {
    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const LoadingScreen(statusText: "Matching your vibe..."),
      ),
    );

    try {
      final data = await _callBackend(imageBytes: imageBytes, text: text);
      if (!mounted) return;
      _navigateToResultsFromData(data);
    } catch (e) {
      if (!mounted) return;

      // Close loading screen
      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Request failed: $e")),
      );
    }
  }

  void _showPreviewSheet(Uint8List bytes) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7EBDC),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.memory(
                    bytes,
                    height: 220,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _onUploadPhotoTap();
                        },
                        child: const Text("Choose another"),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.pop(context);

                          final img = _selectedBytes;
                          if (img == null) return;

                          await _startLoadingAndFetch(imageBytes: img);
                        },
                        child: const Text("Use this photo"),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _onDescribeVibeTap() async {
    final controller = TextEditingController();

    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7EBDC),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Describe your vibe",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 4,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: "Example: rainy night, neon city, dreamy but energetic",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, null),
                        child: const Text("Cancel"),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                        child: const Text("Generate"),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (text == null || text.isEmpty) return;

    await _startLoadingAndFetch(text: text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HomeScreen.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 12),
                  const Text(
                    "Find your vibe\nmatches",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 36,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      color: HomeScreen.title,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    "Get songs that fit your mood or aesthetic",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: HomeScreen.sub,
                    ),
                  ),
                  const SizedBox(height: 34),
                  _BigActionButton(
                    label: "Upload a Photo",
                    icon: CupertinoIcons.camera,
                    background: HomeScreen.btn,
                    catAssetPath: "assets/images/seated_cat.png",
                    onTap: _onUploadPhotoTap,
                  ),
                  const SizedBox(height: 22),
                  const _OrDivider(),
                  const SizedBox(height: 22),
                  _BigActionButton(
                    label: "Describe your vibe",
                    icon: CupertinoIcons.chat_bubble_text_fill,
                    background: HomeScreen.btn,
                    catAssetPath: "assets/images/seated_cat.png",
                    onTap: _onDescribeVibeTap,
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BigActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color background;
  final String catAssetPath;
  final VoidCallback onTap;

  const _BigActionButton({
    required this.label,
    required this.icon,
    required this.background,
    required this.catAssetPath,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final isTight = c.maxWidth < 320;
        final catSize = isTight ? 44.0 : 70.0;
        final iconSize = isTight ? 24.0 : 28.0;

        return SizedBox(
          width: double.infinity,
          height: 84,
          child: Material(
            color: background,
            borderRadius: BorderRadius.circular(26),
            child: InkWell(
              borderRadius: BorderRadius.circular(26),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    Icon(icon, size: iconSize, color: Colors.white),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (!isTight)
                      Image.asset(
                        catAssetPath,
                        width: catSize,
                        height: catSize,
                        fit: BoxFit.contain,
                      )
                    else
                      SizedBox(width: catSize, height: catSize),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        Expanded(child: Divider(thickness: 1, color: Color(0xFFE6CBB7))),
        SizedBox(width: 12),
        Text(
          "OR",
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: Color(0xFFC57C63),
            letterSpacing: 1.2,
          ),
        ),
        SizedBox(width: 12),
        Expanded(child: Divider(thickness: 1, color: Color(0xFFE6CBB7))),
      ],
    );
  }
}