import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/auth_service.dart';
import 'device_control_page.dart';
import 'device_detail_page.dart';

class CategoryDetailPage extends StatefulWidget {
  final String category;
  final String? title;

  const CategoryDetailPage({super.key, required this.category, this.title});

  @override
  State<CategoryDetailPage> createState() => _CategoryDetailPageState();
}

class _CategoryDetailPageState extends State<CategoryDetailPage> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _data;
  final AuthService _authService = AuthService();

  static const _bg = Color(0xFFF8FAFC);
  static const _primary = Color(0xFF1F6FEB);
  static const _textStrong = Color(0xFF1E293B);
  static const _textMuted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _shadow = Color(0x0F0F172A);
  static const _bgAsset = 'assets/images/bg_default.jpg';

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final uri = Uri.parse('${AuthService.baseUrl}/api/${widget.category}');
      debugPrint('[CategoryDetail] Fetching: $uri');
      final response = await http.get(
        uri,
        headers: {'Accept': 'application/json'},
      );

      debugPrint('[CategoryDetail] Status: ${response.statusCode}');
      debugPrint('[CategoryDetail] Body: ${response.body}');

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        debugPrint('[CategoryDetail] Decoded type: ${decoded.runtimeType}');
        debugPrint(
          '[CategoryDetail] Decoded keys: ${decoded is Map ? (decoded as Map).keys.toList() : "not a map"}',
        );

        // Handle if API returns a bare list of endpoints
        if (decoded is List) {
          debugPrint('[CategoryDetail] Response is a List -> wrapping into {"endpoints": [...]}.');
          if (!mounted) return;
          setState(() {
            _data = {'endpoints': decoded};
            _isLoading = false;
          });
          return;
        }

        // Accept Map with flexible typing and convert to Map<String,dynamic>
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          debugPrint('[CategoryDetail] Has "endpoints": ${map.containsKey("endpoints")}');
          debugPrint('[CategoryDetail] Has "slugs": ${map.containsKey("slugs")}');
          debugPrint('[CategoryDetail] Has "category": ${map.containsKey("category")}');
          if (!mounted) return;
          setState(() {
            _data = map;
            _isLoading = false;
          });
          return;
        }

        throw const FormatException('Invalid category response shape');
      }

      throw Exception('HTTP ${response.statusCode}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appBarTitle = widget.title?.isNotEmpty == true
        ? widget.title!
        : widget.category;

    return Scaffold(
      appBar: AppBar(
        title: Text(appBarTitle),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
      ),
      backgroundColor: _bg,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Gagal load: $_error',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFEF4444),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _fetch,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              )
            : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    final data = _data ?? const <String, dynamic>{};

    // Support both 'name' and 'category' keys from the API
    final name = (data['name'] ?? data['category'] ?? '-').toString();
    final description = (data['description'] ?? '-').toString();

    // Support various shapes for endpoints/slugs coming from API
    final rawItems = data['slugs'] ?? data['endpoints'] ?? data['items'] ?? data['data'];
    final items = <Map<String, dynamic>>[];

    if (rawItems is List) {
      for (final item in rawItems) {
        if (item is Map) {
          items.add(Map<String, dynamic>.from(item));
        } else {
          // item is primitive (string), convert to minimal map
          items.add({'name': item.toString()});
        }
      }
    } else if (rawItems is Map) {
      // Some APIs return a map of slug->object
      for (final entry in rawItems.entries) {
        final key = entry.key.toString();
        final value = entry.value;
        if (value is Map) {
          final m = Map<String, dynamic>.from(value);
          if (!m.containsKey('slug')) m['slug'] = key;
          items.add(m);
        } else {
          items.add({'slug': key, 'description': value.toString()});
        }
      }
    }

    final totalItems = (data['totalSlugs'] ?? items.length).toString();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border, width: 1),
            boxShadow: const [
              BoxShadow(color: _shadow, blurRadius: 12, offset: Offset(0, 4)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    _bgAsset,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [_bg.withAlpha(242), _bg.withAlpha(230)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _primary.withAlpha(18),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: _primary.withAlpha(51),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              widget.category.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                color: _primary,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Refresh',
                            onPressed: _fetch,
                            icon: const Icon(Icons.refresh, color: _primary),
                          ),
                        ],
                      ),
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: _textStrong,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        description,
                        style: const TextStyle(
                          fontSize: 14,
                          color: _textMuted,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Daftar Menu Kontrol',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: _textStrong,
          ),
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Tidak ada endpoint.',
                style: TextStyle(
                  fontSize: 13,
                  color: _textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
        else
          ...items.asMap().entries.map((e) => _buildEndpointCard(e.key, e.value)),
      ],
    );
  }

  Widget _buildStatChip({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border, width: 1),
      ),
    );
  }

  String? _deviceImagePath(String name) {
    final key = name.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '-');

    const imageMap = <String, String>{
      'led': 'assets/images/icons/led-ilustrasi.png',
      'servo': 'assets/images/icons/servo.png',
      'buzzer': 'assets/images/icons/buzzer.png',
      'relay': 'assets/images/icons/relay.png',
      'rgb-led': 'assets/images/icons/rgb-led.png',
      'motor-dc': 'assets/images/icons/motor-dc.png',
      'lcd': 'assets/images/icons/lcd.png',
    };

    if (imageMap.containsKey(key)) return imageMap[key];

    for (final entry in imageMap.entries) {
      if (key.contains(entry.key) || entry.key.contains(key)) {
        return entry.value;
      }
    }

    return null;
  }

  IconData _deviceFallbackIcon(String name) {
    final key = name.toLowerCase();

    if (key.contains('led') || key.contains('light')) return Icons.lightbulb_outline;
    if (key.contains('servo') || key.contains('motor')) return Icons.rotate_right;
    if (key.contains('buzzer') || key.contains('buzz')) return Icons.volume_up_outlined;
    if (key.contains('relay')) return Icons.power_settings_new;
    if (key.contains('rgb')) return Icons.color_lens_outlined;
    if (key.contains('lcd') || key.contains('display')) return Icons.tv_outlined;
    if (key.contains('sensor') || key.contains('temp')) return Icons.thermostat;
    if (key.contains('humi')) return Icons.water_drop_outlined;
    if (key.contains('soil')) return Icons.grass;
    if (key.contains('rain')) return Icons.thunderstorm_outlined;

    return Icons.memory;
  }

  Widget _buildDeviceAvatar(String name, int index) {
    final imagePath = _deviceImagePath(name);
    final fallbackIcon = _deviceFallbackIcon(name);
    const size = 56.0;
    const palette = <Color>[
      Color(0xFF1F6FEB),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFFEF4444),
      Color(0xFF8B5CF6),
      Color(0xFF06B6D4),
    ];
    final accent = palette[index % palette.length];

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withAlpha(22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withAlpha(60), width: 1),
      ),
      child: imagePath == null
          ? Icon(fallbackIcon, size: 28, color: accent)
          : ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Image.asset(
                imagePath,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) {
                  return Icon(fallbackIcon, size: 28, color: accent);
                },
              ),
            ),
    );
  }

  Widget _buildEndpointCard(int index, Map<String, dynamic> item) {
    // Support multiple key names from the API response:
    // 'device' (control), 'sensor' (monitoring), 'name', 'slug'
    final itemName =
        (item['device'] ??
                item['sensor'] ??
                item['name'] ??
                item['slug'] ??
                '-')
            .toString();
    final itemDesc = (item['description'] ?? '-').toString();
    final itemPath = (item['path'] ?? item['endpoint'] ?? '-').toString();

    final rawMethods = item['methods'];
    final methods = <String>[];
    if (rawMethods is List) {
      for (final m in rawMethods) {
        methods.add(m.toString());
      }
    }

    // Build devicePath from the endpoint path, e.g. "/api/control/servo/:userId" -> "control/servo"
    String devicePath = itemPath
        .replaceAll(RegExp(r'^/api/'), '')
        .replaceAll(RegExp(r'/:userId.*$'), '')
        .replaceAll(RegExp(r'/\{userId\}.*$'), '');


        final isControl = devicePath.toLowerCase().startsWith('control/');

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: devicePath.isNotEmpty && devicePath != '-'
                ? () async {
                    final user = await _authService.getUserData();
                    final userId = user?.id ?? '';
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => isControl
                            ? DeviceControlPage(
                                devicePath: devicePath,
                                userId: userId,
                                title: itemName,
                              )
                            : DeviceDetailPage(
                                devicePath: devicePath,
                                userId: userId,
                                title: itemName,
                              ),
                      ),
                    );
                  }
                : null,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(color: _shadow, blurRadius: 12, offset: Offset(0, 4)),
                ],
                border: Border.all(color: _border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _buildDeviceAvatar(itemName, index),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          itemName.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: _textStrong,
                          ),
                        ),
                      ),
                      if (methods.isNotEmpty)
                        ...methods.map(
                          (m) => Container(
                            margin: const EdgeInsets.only(left: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: m == 'GET'
                                  ? const Color(0xFF10B981).withAlpha(25)
                                  : m == 'POST'
                                      ? const Color(0xFF3B82F6).withAlpha(25)
                                      : m == 'DELETE'
                                          ? const Color(0xFFEF4444).withAlpha(25)
                                          : _primary.withAlpha(18),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: m == 'GET'
                                    ? const Color(0xFF10B981).withAlpha(60)
                                    : m == 'POST'
                                        ? const Color(0xFF3B82F6).withAlpha(60)
                                        : m == 'DELETE'
                                            ? const Color(0xFFEF4444)
                                                .withAlpha(60)
                                            : _primary.withAlpha(51),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              m,
                              style: TextStyle(
                                fontSize: 10,
                                color: m == 'GET'
                                    ? const Color(0xFF10B981)
                                    : m == 'POST'
                                        ? const Color(0xFF3B82F6)
                                        : m == 'DELETE'
                                            ? const Color(0xFFEF4444)
                                            : _primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    itemDesc,
                    style: const TextStyle(
                      fontSize: 13,
                      color: _textMuted,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  if (itemPath != '-') ...[
                    const SizedBox(height: 8),
                    Text(
                      itemPath,
                      style: const TextStyle(
                        fontSize: 11,
                        color: _primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
  }
}