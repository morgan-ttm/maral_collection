import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

const _SUPABASE_URL = 'https://joeuiqfdevaevpiifauu.supabase.co';
const _SUPABASE_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImpvZXVpcWZkZXZhZXZwaWlmYXV1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzkwNzU0NTgsImV4cCI6MjA5NDY1MTQ1OH0.UPgsTZJGQ4Z6u2S61b8ovMxW9x65X5LAozlu1bgC9jQ';

class SupabaseService {
  static final SupabaseService instance = SupabaseService._();
  SupabaseService._();

  bool _enabled = true;
  bool get isEnabled => _enabled;

  Map<String, String> get _h => {
    'Content-Type': 'application/json',
    'apikey': _SUPABASE_KEY,
    'Authorization': 'Bearer $_SUPABASE_KEY',
    'Prefer': 'return=representation',
  };

  // ===== UPSERT =====
  Future<bool> upsert(String table, Map<String, dynamic> row) async {
    if (!_enabled) return false;
    try {
      final data = Map<String, dynamic>.from(row)
        ..remove('store_id')
        ..removeWhere((k, v) => v == null);
      data['updated_at'] = DateTime.now().toIso8601String();

      final res = await http.post(
        Uri.parse('$_SUPABASE_URL/rest/v1/$table'),
        headers: {..._h, 'Prefer': 'resolution=merge-duplicates,return=minimal'},
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 15));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (e) {
      debugPrint('SB upsert $table: $e');
      return false;
    }
  }

  // ===== DELETE ALL ROWS IN TABLE =====
Future<bool> deleteAll(String table) async {
    if (!_enabled) return false;
    try {
      Uri url;
      // Если это таблица настроек, у нее ключ текстовый (key), а не id
      if (table == 'settings') {
        url = Uri.parse('$_SUPABASE_URL/rest/v1/$table');
      } else {
        url = Uri.parse('$_SUPABASE_URL/rest/v1/$table?id=gte.0');
      }

      final res = await http.delete(
        url,
        headers: {..._h, 'Prefer': 'return=minimal'},
      ).timeout(const Duration(seconds: 15));

      // Для обычных таблиц подчищаем возможные отрицательные id
      if (table != 'settings') {
        await http.delete(
          Uri.parse('$_SUPABASE_URL/rest/v1/$table?id=lt.0'),
          headers: {..._h, 'Prefer': 'return=minimal'},
        ).timeout(const Duration(seconds: 10));
      }

      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (e) {
      debugPrint('SB deleteAll $table: $e');
      return false;
    }
  }
  // ===== DELETE =====
  Future<bool> delete(String table, int id) async {
    if (!_enabled) return false;
    try {
      final res = await http.delete(
        Uri.parse('$_SUPABASE_URL/rest/v1/$table?id=eq.$id'),
        headers: _h,
      ).timeout(const Duration(seconds: 10));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (e) { return false; }
  }

  // ===== SELECT =====
  Future<List<Map<String, dynamic>>> select(String table,
      {String? filter, String order = 'id.asc'}) async {
    if (!_enabled) return [];
    try {
      var url = '$_SUPABASE_URL/rest/v1/$table?order=$order&limit=2000';
      if (filter != null) url += '&$filter';
      final res = await http.get(Uri.parse(url), headers: _h)
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 200) {
        return List<Map<String, dynamic>>.from(jsonDecode(res.body));
      }
    } catch (e) { debugPrint('SB select $table: $e'); }
    return [];
  }

  // ===== UPLOAD PHOTO to Supabase Storage =====
  // image_picker already compresses to imageQuality:60, maxWidth:800 before calling this
  Future<String?> uploadPhoto(String localPath, String productId) async {
    if (!_enabled) return null;
    try {
      final file = File(localPath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();

      // Check size - if > 300KB, warn but still upload
      final sizeKB = bytes.length ~/ 1024;
      debugPrint('Uploading photo: ${sizeKB}KB');

      final fileName = 'p${productId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final res = await http.post(
        Uri.parse('$_SUPABASE_URL/storage/v1/object/photos/$fileName'),
        headers: {
          'apikey': _SUPABASE_KEY,
          'Authorization': 'Bearer $_SUPABASE_KEY',
          'Content-Type': 'image/jpeg',
          'x-upsert': 'true',
        },
        body: bytes,
      ).timeout(const Duration(seconds: 30));

      if (res.statusCode == 200 || res.statusCode == 201) {
        debugPrint('Photo uploaded: $fileName (${sizeKB}KB)');
        return '$_SUPABASE_URL/storage/v1/object/public/photos/$fileName';
      }
      debugPrint('Upload failed: ${res.statusCode}');
    } catch (e) { debugPrint('uploadPhoto: $e'); }
    return null;
  }

  // ===== PULL ALL DATA =====
  Future<Map<String, List<Map<String, dynamic>>>> pullAll() async {
    final result = <String, List<Map<String, dynamic>>>{};
    final tables = ['products', 'product_colors', 'sales', 'sale_items',
        'clients', 'client_sales', 'expenses', 'instalments', 'instalment_items',
        'wallet_history', 'settings'];
    await Future.wait(tables.map((t) async {
      try { result[t] = await select(t); } catch (e) {}
    }));
    return result;
  }

  // ===== TEST =====
  Future<bool> testConnection() async {
    try {
      final res = await http.get(
        Uri.parse('$_SUPABASE_URL/rest/v1/products?limit=1'),
        headers: _h,
      ).timeout(const Duration(seconds: 8));
      return res.statusCode == 200;
    } catch (e) { return false; }
  }

  // ===== PUSH SETTING =====
  Future<void> pushSetting(String key, String value) async {
    if (!_enabled) return;
    try {
      await http.post(
        Uri.parse('$_SUPABASE_URL/rest/v1/settings'),
        headers: {..._h, 'Prefer': 'resolution=merge-duplicates,return=minimal'},
        body: jsonEncode({'key': key, 'value': value}),
      ).timeout(const Duration(seconds: 10));
    } catch (e) {}
  }
  // ===== STORAGE STATS =====
  Future<Map<String, dynamic>> getStorageStats() async {
    try {
      final res = await http.post(
        Uri.parse('$_SUPABASE_URL/storage/v1/object/list/photos'),
        headers: {
          'apikey': _SUPABASE_KEY,
          'Authorization': 'Bearer $_SUPABASE_KEY',
          'Content-Type': 'application/json',
        },
        body: '{"limit": 1000}',
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final files = jsonDecode(res.body) as List;
        final totalBytes = files.fold<int>(0, (s, f) =>
            s + ((f['metadata']?['size'] as num?)?.toInt() ?? 0));
        return {
          'count': files.length,
          'totalMB': (totalBytes / 1024 / 1024).toStringAsFixed(1),
          'limitMB': 1024,
          'pct': (totalBytes / 1024 / 1024 / 1024 * 100).toInt(),
        };
      }
    } catch (e) { debugPrint('storageStats: $e'); }
    return {'count': 0, 'totalMB': '0', 'limitMB': 1024, 'pct': 0};
  }
}
