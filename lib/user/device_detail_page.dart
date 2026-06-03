import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/auth_service.dart';

class DeviceDetailPage extends StatefulWidget {
  /// e.g. "control/servo" — will fetch /api/control/servo
  final String devicePath;
  final String? userId;
  final String? title;

  const DeviceDetailPage({
    super.key,
    required this.devicePath,
    this.userId,
    this.title,
  });

  @override
  State<DeviceDetailPage> createState() => _DeviceDetailPageState();
}

class _DeviceDetailPageState extends State<DeviceDetailPage> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _deviceInfo;
  String? _userId;

  bool _isSending = false;
  String? _sendResult;
  bool _sendSuccess = false;

  // Current device state from GET /:userId
  Map<String, dynamic>? _currentState;
  bool _isLoadingState = false;

  final Map<String, TextEditingController> _controllers = {};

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
    _loadAll();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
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
      // Try to parse as number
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
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title ?? widget.devicePath.split('/').last;
    return Scaffold(
      appBar: AppBar(
        title: Text(title.toUpperCase()),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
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
    final info = _deviceInfo ?? {};
    final device = (info['device'] ?? '-').toString();
    final category = (info['category'] ?? '-').toString();
    final description = (info['description'] ?? '-').toString();

    final usage = info['usage'] is Map
        ? Map<String, dynamic>.from(info['usage'] as Map)
        : <String, dynamic>{};
    final postUsage = usage['post'] is Map
        ? Map<String, dynamic>.from(usage['post'] as Map)
        : <String, dynamic>{};
    final getUsage = usage['get'] is Map
        ? Map<String, dynamic>.from(usage['get'] as Map)
        : <String, dynamic>{};
    final postBody = postUsage['body'] is Map
        ? Map<String, dynamic>.from(postUsage['body'] as Map)
        : <String, dynamic>{};

    return RefreshIndicator(
      onRefresh: () async {
        await _fetchDeviceInfo();
        if (_userId != null) await _fetchCurrentState();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Header card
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
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: _loadAll,
                      icon: const Icon(Icons.refresh, color: _primary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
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

          // Current state card
          _buildSectionTitle('Status Terkini'),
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
                ? _buildStateContent()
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

          // API Info
          _buildSectionTitle('API Usage'),
          const SizedBox(height: 8),
          if (postUsage.isNotEmpty) _buildApiBlock('POST', postUsage),
          if (getUsage.isNotEmpty) _buildApiBlock('GET', getUsage),
          const SizedBox(height: 16),

          // Control form
          if (postBody.isNotEmpty) ...[
            _buildSectionTitle('Kirim Data'),
            const SizedBox(height: 8),
            _buildCard(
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
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _sendSuccess
                            ? _success.withAlpha(20)
                            : _error_.withAlpha(20),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _sendSuccess
                              ? _success.withAlpha(60)
                              : _error_.withAlpha(60),
                        ),
                      ),
                      child: Text(
                        _sendResult!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _sendSuccess ? _success : _error_,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStateContent() {
    final state = _currentState!;
    // Filter out userId and device keys
    final display = Map<String, dynamic>.from(state)
      ..remove('userId')
      ..remove('device');

    if (display.isEmpty) {
      return const Text(
        'Tidak ada data.',
        style: TextStyle(fontSize: 13, color: _textMuted),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: display.entries.map((e) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Text(
                '${e.key}: ',
                style: const TextStyle(
                  fontSize: 14,
                  color: _textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Expanded(
                child: Text(
                  e.value is Map
                      ? const JsonEncoder.withIndent('  ').convert(e.value)
                      : e.value.toString(),
                  style: const TextStyle(
                    fontSize: 14,
                    color: _textStrong,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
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

  Widget _buildApiBlock(String method, Map<String, dynamic> data) {
    final color = method == 'GET' ? _success : _primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
        boxShadow: const [
          BoxShadow(color: _shadow, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withAlpha(25),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: color.withAlpha(60)),
                ),
                child: Text(
                  method,
                  style: TextStyle(
                    fontSize: 11,
                    color: color,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  (data['path'] ?? '').toString(),
                  style: const TextStyle(
                    fontSize: 12,
                    color: _textStrong,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            (data['description'] ?? '').toString(),
            style: const TextStyle(
              fontSize: 12,
              color: _textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (data['body'] is Map) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Body: ${const JsonEncoder.withIndent('  ').convert(data['body'])}',
                style: const TextStyle(
                  fontSize: 11,
                  color: _textStrong,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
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
