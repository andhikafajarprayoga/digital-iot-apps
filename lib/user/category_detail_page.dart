import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/auth_service.dart';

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
      final uri = Uri.parse(
        '${AuthService.baseUrl}/api/category/${widget.category}',
      );
      final response = await http.get(
        uri,
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (!mounted) return;
          setState(() {
            _data = decoded;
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

    final name = (data['name'] ?? '-').toString();
    final description = (data['description'] ?? '-').toString();
    final totalSlugs = (data['totalSlugs'] ?? '-').toString();

    final rawSlugs = data['slugs'];
    final slugs = <Map<String, dynamic>>[];
    if (rawSlugs is List) {
      for (final item in rawSlugs) {
        if (item is Map) slugs.add(Map<String, dynamic>.from(item));
      }
    }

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
                      Row(
                        children: [
                          _buildStatChip(
                            icon: Icons.view_list_rounded,
                            label: 'Total Slugs',
                            value: totalSlugs,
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
        const SizedBox(height: 16),
        const Text(
          'Daftar Alat',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: _textStrong,
          ),
        ),
        const SizedBox(height: 10),
        if (slugs.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Tidak ada slug.',
                style: TextStyle(
                  fontSize: 13,
                  color: _textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
        else
          ...slugs.map((item) => _buildSlugCard(item)),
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: _primary),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: 12,
              color: _textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              color: _textStrong,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlugCard(Map<String, dynamic> item) {
    final slugName = (item['name'] ?? item['slug'] ?? '-').toString();
    final slug = (item['slug'] ?? '-').toString();
    final slugDesc = (item['description'] ?? '-').toString();
    final endpoint = (item['endpoint'] ?? '-').toString();

    final rawMethods = item['methods'];
    final methods = <String>[];
    if (rawMethods is List) {
      for (final m in rawMethods) {
        methods.add(m.toString());
      }
    }

    return Container(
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
              Expanded(
                child: Text(
                  slugName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: _textStrong,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _primary.withAlpha(18),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _primary.withAlpha(51), width: 1),
                ),
                child: Text(
                  slug,
                  style: const TextStyle(
                    fontSize: 11,
                    color: _primary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            slugDesc,
            style: const TextStyle(
              fontSize: 13,
              color: _textMuted,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
