import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../widgets/device_controls.dart';

class DeviceControlPage extends StatefulWidget {
  /// e.g. "control/servo" — will fetch /api/control/servo
  final String devicePath;
  final String? userId;
  final String? title;

  const DeviceControlPage({
    super.key,
    required this.devicePath,
    this.userId,
    this.title,
  });

  @override
  State<DeviceControlPage> createState() => _DeviceControlPageState();
}

class _DeviceControlPageState extends State<DeviceControlPage> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _deviceInfo;
  String? _userId;

  bool _isSending = false;
  String? _sendResult;
  bool _sendSuccess = false;

  Map<String, dynamic>? _currentState;
  bool _isLoadingState = false;

  final Map<String, TextEditingController> _controllers = {};

  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  static const _bg = Color(0xFFF8FAFC);
  static const _primary = Color(0xFF1F6FEB);
  static const _textStrong = Color(0xFF1E293B);
  static const _textMuted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _shadow = Color(0x0F0F172A);
  static const _success = Color(0xFF10B981);
  static const _error_ = Color(0xFFEF4444);

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnim = CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut);
    _loadAll();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await _loadUserId();
    await _fetchDeviceInfo();
    if (_userId != null && _userId!.isNotEmpty) {
      _fetchCurrentState();
    }
  }

  Future<void> _loadUserId() async {
    if ((widget.userId ?? '').trim().isNotEmpty) {
      if (mounted) {
        setState(() => _userId = widget.userId!.trim());
      }
      return;
    }

    final user = await AuthService().getUserData();
    if (user != null && mounted) {
      setState(() => _userId = user.id);
    }
  }

  Future<void> _fetchDeviceInfo() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final uri = Uri.parse('${AuthService.baseUrl}/api/${widget.devicePath}');
      final res = await http.get(uri, headers: {'Accept': 'application/json'});
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          if (!mounted) return;
          _initControllers(decoded);
          setState(() {
            _deviceInfo = decoded;
            _isLoading = false;
          });
          return;
        }
      }
      throw Exception('HTTP ${res.statusCode}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _initControllers(Map<String, dynamic> info) {
    _controllers.clear();
    final usage = info['usage'];
    if (usage is Map && usage['post'] is Map) {
      final body = usage['post']['body'];
      if (body is Map) {
        for (final key in body.keys) {
          _controllers[key.toString()] = TextEditingController();
        }
      }
    }
  }

  Future<void> _fetchCurrentState() async {
    if (_userId == null || _userId!.isEmpty) return;
    setState(() => _isLoadingState = true);
    try {
      final uri = Uri.parse(
        '${AuthService.baseUrl}/api/${widget.devicePath}/$_userId',
      );
      final res = await http.get(uri, headers: {'Accept': 'application/json'});
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && mounted) {
          setState(() {
            _currentState = decoded;
            _isLoadingState = false;
          });
          return;
        }
      }
      if (mounted) setState(() => _isLoadingState = false);
    } catch (_) {
      if (mounted) setState(() => _isLoadingState = false);
    }
  }

  Map<String, dynamic> _postBodySpec() {
    final info = _deviceInfo ?? const <String, dynamic>{};
    final usage = info['usage'] is Map
        ? Map<String, dynamic>.from(info['usage'] as Map)
        : <String, dynamic>{};
    final postUsage = usage['post'] is Map
        ? Map<String, dynamic>.from(usage['post'] as Map)
        : <String, dynamic>{};
    final postBody = postUsage['body'] is Map
        ? Map<String, dynamic>.from(postUsage['body'] as Map)
        : <String, dynamic>{};
    return postBody;
  }

  bool _looksLikeLedDevice() {
    final info = _deviceInfo ?? const <String, dynamic>{};
    final device = (info['device'] ?? '').toString().toLowerCase();
    final category = (info['category'] ?? '').toString().toLowerCase();
    final path = widget.devicePath.toLowerCase();
    return device.contains('led') ||
        category.contains('led') ||
        path.contains('led');
  }

  String? _resolveToggleFieldName(Map<String, dynamic> postBody) {
    if (postBody.isEmpty) return null;

    if (postBody.length == 1) {
      return postBody.keys.first.toString();
    }

    final keys = postBody.keys.map((k) => k.toString()).toList();
    const preferred = [
      'led',
      'state',
      'status',
      'on',
      'power',
      'value',
      'enabled',
      'isOn',
      'is_on',
    ];

    for (final p in preferred) {
      final found = keys
          .where((k) => k.toLowerCase() == p.toLowerCase())
          .toList();
      if (found.isNotEmpty) return found.first;
    }

    return null;
  }

  bool _parseOn(dynamic raw) {
    if (raw == null) return false;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;

    final s = raw.toString().trim().toLowerCase();
    return s == '1' || s == 'true' || s == 'on' || s == 'yes' || s == 'enabled';
  }

  dynamic _encodeToggleValue({required bool on, required String hint, String? fieldName}) {
    final h = hint.trim().toLowerCase();
    final f = fieldName?.toLowerCase() ?? '';

    // Prefer explicit ON/OFF when field name indicates status or hint mentions both
    final hintHasOn = h.contains('on');
    final hintHasOff = h.contains('off');
    if (f.contains('status') || (hintHasOn && hintHasOff)) {
      return on ? 'ON' : 'OFF';
    }

    // Support HIGH/LOW hints
    if (h.contains('high') || h.contains('low')) {
      return on ? 'HIGH' : 'LOW';
    }

    // Boolean-like hints
    if (h.contains('true') || h.contains('false') || h.contains('boolean') || h.contains('bool')) {
      return on;
    }

    // Fallback numeric
    return on ? 1 : 0;
  }

  String _extractResponseMessage(http.Response res) {
    final raw = res.body.trim();
    if (raw.isEmpty) return '';

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['message'] != null) {
        return decoded['message'].toString();
      }
      if (decoded is Map && decoded['msg'] != null) {
        return decoded['msg'].toString();
      }
      if (decoded is String) {
        return decoded;
      }
      return raw;
    } catch (_) {
      // Some endpoints return plain text instead of JSON.
      return raw;
    }
  }

  Future<void> _sendToggle({
    required String fieldName,
    required bool on,
    required String hint,
  }) async {
    if (_userId == null || _userId!.isEmpty) {
      setState(() {
        _sendResult = 'User ID tidak ditemukan.';
        _sendSuccess = false;
      });
      return;
    }

    setState(() {
      _isSending = true;
      _sendResult = null;
    });

    final body = <String, dynamic>{
      fieldName: _encodeToggleValue(on: on, hint: hint, fieldName: fieldName),
    };

    try {
      final uri = Uri.parse(
        '${AuthService.baseUrl}/api/${widget.devicePath}/$_userId',
      );
      final res = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(body),
      );

      final msg = _extractResponseMessage(res);

      if (res.statusCode >= 200 && res.statusCode < 300) {
        if (!mounted) return;
        setState(() {
          _sendResult = msg.isNotEmpty ? msg : 'Berhasil!';
          _sendSuccess = true;
          _isSending = false;
        });
        _fetchCurrentState();
      } else {
        if (!mounted) return;
        setState(() {
          _sendResult = msg.isNotEmpty ? msg : 'Error ${res.statusCode}';
          _sendSuccess = false;
          _isSending = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sendResult = e.toString();
        _sendSuccess = false;
        _isSending = false;
      });
    }
  }

  Future<void> _sendData() async {
    if (_userId == null || _userId!.isEmpty) {
      setState(() {
        _sendResult = 'User ID tidak ditemukan.';
        _sendSuccess = false;
      });
      return;
    }

    final body = <String, dynamic>{};
    for (final entry in _controllers.entries) {
      final val = entry.value.text.trim();
      if (val.isEmpty) {
        setState(() {
          _sendResult = 'Field "${entry.key}" tidak boleh kosong.';
          _sendSuccess = false;
        });
        return;
      }
      final numVal = num.tryParse(val);
      body[entry.key] = numVal ?? val;
    }

    setState(() {
      _isSending = true;
      _sendResult = null;
    });

    try {
      final uri = Uri.parse(
        '${AuthService.baseUrl}/api/${widget.devicePath}/$_userId',
      );
      final res = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(body),
      );

      final msg = _extractResponseMessage(res);

      if (res.statusCode >= 200 && res.statusCode < 300) {
        if (!mounted) return;
        setState(() {
          _sendResult = msg.isNotEmpty ? msg : 'Berhasil!';
          _sendSuccess = true;
          _isSending = false;
        });
        _fetchCurrentState();
      } else {
        if (!mounted) return;
        setState(() {
          _sendResult = msg.isNotEmpty ? msg : 'Error ${res.statusCode}';
          _sendSuccess = false;
          _isSending = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sendResult = e.toString();
        _sendSuccess = false;
        _isSending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title ?? widget.devicePath.split('/').last;
    return Scaffold(
      appBar: AppBar(
        title: Text('CONTROL ${title.toUpperCase()}'),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      backgroundColor: _bg,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _buildError()
            : _buildBody(),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Gagal load: $_error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _error_,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _fetchDeviceInfo,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final info = _deviceInfo ?? const <String, dynamic>{};
    final device = (info['device'] ?? '-').toString();
    final category = (info['category'] ?? '-').toString();
    final description = (info['description'] ?? '-').toString();

    final postBody = _postBodySpec();

    final toggleField = _resolveToggleFieldName(postBody);
    final showToggleControl = toggleField != null;

    return RefreshIndicator(
      onRefresh: () async {
        await _fetchDeviceInfo();
        if (_userId != null) await _fetchCurrentState();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _buildCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildBadge(category.toUpperCase()),
                    const SizedBox(width: 8),
                    _buildBadge(device.toUpperCase()),
                    const Spacer(),
                    if (_userId != null)
                      Text(
                        'ID: $_userId',
                        style: const TextStyle(
                          fontSize: 11,
                          color: _textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  device.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: _textStrong,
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
              ],
            ),
          ),
          const SizedBox(height: 16),

          _buildSectionTitle('Status'),
          const SizedBox(height: 8),
          _buildCard(
            child: _isLoadingState
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : _currentState != null
                ? _buildStateSummary(toggleField)
                : const Text(
                    'Belum ada data. Kirim data dulu!',
                    style: TextStyle(
                      fontSize: 13,
                      color: _textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
          const SizedBox(height: 16),

          _buildSectionTitle('Control'),
          const SizedBox(height: 8),
          if (showToggleControl)
            _buildToggleControlCard(
              fieldName: toggleField!,
              hint: postBody[toggleField]?.toString() ?? '',
            )
          else
            _buildGenericControlCard(postBody),
        ],
      ),
    );
  }

  Widget _buildStateSummary(String? preferredField) {
    final state = _currentState ?? const <String, dynamic>{};

    final display = Map<String, dynamic>.from(state)
      ..remove('userId')
      ..remove('device');

    final maybeVal = preferredField != null ? display[preferredField] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (preferredField != null)
          Text(
            'Field: ${preferredField.toUpperCase()}',
            style: const TextStyle(
              fontSize: 12,
              color: _textMuted,
              fontWeight: FontWeight.w800,
            ),
          ),
        if (preferredField != null) const SizedBox(height: 6),
        if (preferredField != null)
          Text(
            maybeVal == null ? '-' : maybeVal.toString(),
            style: const TextStyle(
              fontSize: 18,
              color: _textStrong,
              fontWeight: FontWeight.w900,
            ),
          ),
        if (preferredField != null && display.length > 1)
          const SizedBox(height: 10),
        if (preferredField != null && display.length > 1)
          const Text(
            'Data lain:',
            style: TextStyle(
              fontSize: 12,
              color: _textMuted,
              fontWeight: FontWeight.w800,
            ),
          ),
        if (preferredField != null && display.length > 1)
          const SizedBox(height: 6),
        if (display.isEmpty)
          const Text(
            'Tidak ada data.',
            style: TextStyle(fontSize: 13, color: _textMuted),
          )
        else
          ...display.entries
              .where((e) => preferredField == null || e.key != preferredField)
              .map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Text(
                        '${e.key}: ',
                        style: const TextStyle(
                          fontSize: 13,
                          color: _textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          e.value is Map
                              ? const JsonEncoder.withIndent(
                                  '  ',
                                ).convert(e.value)
                              : e.value.toString(),
                          style: const TextStyle(
                            fontSize: 13,
                            color: _textStrong,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ],
    );
  }

  // ── Device-type helpers ──────────────────────────────────────────────────

  String _detectDeviceType() {
    final path = widget.devicePath.toLowerCase();
    final device = (_deviceInfo?['device'] ?? '').toString().toLowerCase();
    final combined = '$path $device';
    if (combined.contains('buzzer')) return 'buzzer';
    if (combined.contains('relay')) return 'relay';
    if (combined.contains('servo')) return 'servo';
    if (combined.contains('rgb')) return 'rgb';
    if (combined.contains('motor')) return 'motor';
    if (combined.contains('lcd')) return 'lcd';
    if (combined.contains('led')) return 'led';
    return 'generic';
  }

  // Returns (icon, accentColor, bgColor, imagePath?)
  (IconData, Color, Color, String?) _deviceVisuals(String type, bool isOn) {
    switch (type) {
      case 'led':
        return (
          Icons.lightbulb,
          isOn ? const Color(0xFFFFBF00) : const Color(0xFF94A3B8),
          isOn ? const Color(0xFFFFFDE7) : const Color(0xFFF1F5F9),
          'assets/images/icons/led-ilustrasi.png',
        );
      case 'buzzer':
        return (
          Icons.volume_up,
          isOn ? const Color(0xFF3B82F6) : const Color(0xFF94A3B8),
          isOn ? const Color(0xFFEFF6FF) : const Color(0xFFF1F5F9),
          null,
        );
      case 'relay':
        return (
          Icons.power_settings_new,
          isOn ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8),
          isOn ? const Color(0xFFFFFBEB) : const Color(0xFFF1F5F9),
          null,
        );
      case 'servo':
        return (Icons.rotate_right, _primary, const Color(0xFFEFF6FF), null);
      case 'rgb':
        return (
          Icons.color_lens,
          isOn ? const Color(0xFF8B5CF6) : const Color(0xFF94A3B8),
          isOn ? const Color(0xFFF5F3FF) : const Color(0xFFF1F5F9),
          null,
        );
      case 'motor':
        return (
          Icons.electric_bolt,
          isOn ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
          isOn ? const Color(0xFFECFDF5) : const Color(0xFFF1F5F9),
          null,
        );
      case 'lcd':
        return (Icons.tv, const Color(0xFF06B6D4), const Color(0xFFECFEFF), null);
      default:
        return (Icons.memory, _primary, const Color(0xFFEFF6FF), null);
    }
  }

  Widget _buildDeviceHeroSection({
    required String deviceType,
    required bool isOn,
  }) {
    final visuals = _deviceVisuals(deviceType, isOn);
    final icon = visuals.$1;
    final accent = visuals.$2;
    final bgColor = visuals.$3;
    final imagePath = visuals.$4;

    return AnimatedBuilder(
      animation: _pulseAnim,
      builder: (context, _) {
        final pulseScale = isOn ? (1.0 + _pulseAnim.value * 0.07) : 1.0;
        final glowAlpha = isOn ? (20 + (_pulseAnim.value * 60).toInt()) : 0;

        return Center(
          child: SizedBox(
            width: 160,
            height: 160,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Outer animated glow ring
                AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  width: isOn ? 152 : 112,
                  height: isOn ? 152 : 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withAlpha(glowAlpha),
                  ),
                ),
                // Device circle
                AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: bgColor,
                    border: Border.all(color: accent.withAlpha(80), width: 2),
                    boxShadow: isOn
                        ? [
                            BoxShadow(
                              color: accent.withAlpha(90),
                              blurRadius: 28,
                              spreadRadius: 6,
                            ),
                          ]
                        : [],
                  ),
                  child: Transform.scale(
                    scale: pulseScale,
                    child: imagePath != null
                        ? Padding(
                            padding: const EdgeInsets.all(18),
                            child: Image.asset(
                              imagePath,
                              fit: BoxFit.contain,
                              color: isOn ? null : const Color(0xFF94A3B8),
                              colorBlendMode: isOn ? null : BlendMode.saturation,
                              errorBuilder: (_, __, ___) =>
                                  Icon(icon, size: 54, color: accent),
                            ),
                          )
                        : Icon(icon, size: 54, color: accent),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Toggle control card (LED, Buzzer, Relay, …) ──────────────────────────

  Widget _buildToggleControlCard({
    required String fieldName,
    required String hint,
  }) {
    final rawState = _currentState == null
        ? null
        : (_currentState![fieldName] ?? _currentState![fieldName.toLowerCase()]);
    final isOn = _parseOn(rawState);
    final deviceType = _detectDeviceType();
    final visuals = _deviceVisuals(deviceType, isOn);
    final iconData = visuals.$1;
    final accent = visuals.$2;

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 8),

          // ── Large device illustration ──
          _buildDeviceHeroSection(deviceType: deviceType, isOn: isOn),
          const SizedBox(height: 16),

          // ── Big ON / OFF label ──
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, anim) =>
                ScaleTransition(scale: anim, child: child),
            child: Text(
              isOn ? 'ON' : 'OFF',
              key: ValueKey(isOn),
              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w900,
                color: isOn ? accent : const Color(0xFF94A3B8),
                letterSpacing: 4,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            deviceType.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              color: _textMuted,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 20),

          Divider(color: _border, height: 1),
          const SizedBox(height: 16),

          // ── Toggle row ──
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fieldName.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: _textStrong,
                      ),
                    ),
                    const SizedBox(height: 2),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        isOn ? 'Aktif' : 'Tidak aktif',
                        key: ValueKey(isOn),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isOn ? accent : _textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ToggleControl(
                value: isOn,
                isSending: _isSending,
                icon: iconData,
                activeColor: accent,
                onChanged: (v) =>
                    _sendToggle(fieldName: fieldName, on: v, hint: hint),
              ),
            ],
          ),

          // ── Result banner ──
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _sendResult != null
                ? Column(
                    key: const ValueKey('result_banner'),
                    children: [
                      const SizedBox(height: 12),
                      _buildResultBanner(),
                    ],
                  )
                : const SizedBox(key: ValueKey('empty_banner')),
          ),
        ],
      ),
    );
  }

  Widget _buildGenericControlCard(Map<String, dynamic> postBody) {
    if (postBody.isEmpty) {
      return _buildCard(
        child: const Text(
          'Device ini tidak punya endpoint POST untuk kontrol.',
          style: TextStyle(
            fontSize: 13,
            color: _textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...postBody.entries.map(
            (e) => _buildInputField(e.key, e.value.toString()),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _isSending ? null : _sendData,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: _isSending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Kirim',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ),
          if (_sendResult != null) ...[
            const SizedBox(height: 12),
            _buildResultBanner(),
          ],
        ],
      ),
    );
  }

  Widget _buildResultBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _sendSuccess ? _success.withAlpha(20) : _error_.withAlpha(20),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _sendSuccess ? _success.withAlpha(60) : _error_.withAlpha(60),
        ),
      ),
      child: Text(
        _sendResult ?? '',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: _sendSuccess ? _success : _error_,
        ),
      ),
    );
  }

  Widget _buildInputField(String fieldName, String hint) {
    _controllers.putIfAbsent(fieldName, () => TextEditingController());
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fieldName.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: _textMuted,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _controllers[fieldName],
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 13, color: _textMuted),
              filled: true,
              fillColor: const Color(0xFFF1F5F9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _primary, width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: _shadow, blurRadius: 12, offset: Offset(0, 4)),
        ],
        border: Border.all(color: _border),
      ),
      child: child,
    );
  }

  Widget _buildBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _primary.withAlpha(18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _primary.withAlpha(51)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          color: _primary,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w900,
        color: _textStrong,
      ),
    );
  }
}
