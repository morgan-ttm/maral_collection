// Google Drive service using direct HTTP API with stored access token
// User gets token from https://developers.google.com/oauthplayground
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import '../db/database_helper.dart';

class GDriveService {
  static final GDriveService instance = GDriveService._();
  GDriveService._();

  String? _accessToken;
  bool get isSignedIn => _accessToken != null && _accessToken!.isNotEmpty;

  Future<void> setToken(String token) async {
    _accessToken = token.trim();
    await DatabaseHelper.instance.setSetting('gdrive_token', token.trim());
  }

  Future<void> loadToken() async {
    _accessToken = await DatabaseHelper.instance.getSetting('gdrive_token') ?? '';
    if (_accessToken!.isEmpty) _accessToken = null;
  }

  Future<void> clearToken() async {
    _accessToken = null;
    await DatabaseHelper.instance.setSetting('gdrive_token', '');
  }

  Future<Map<String, dynamic>> backup() async {
    if (_accessToken == null) return {'success': false, 'error': 'Нет токена'};
    try {
      final data = await DatabaseHelper.instance.exportAllData();
      final jsonStr = jsonEncode(data);
      final now = DateTime.now();
      final fileName =
          'maral_backup_${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2,'0')}${now.minute.toString().padLeft(2,'0')}.json';

      // Multipart upload to Google Drive
      const boundary = 'maral_boundary_xyz';
      final metadata = jsonEncode({
        'name': fileName,
        'mimeType': 'application/json',
        'description': 'Maral Collection backup',
      });
      final body = '--$boundary\r\n'
          'Content-Type: application/json; charset=UTF-8\r\n\r\n'
          '$metadata\r\n'
          '--$boundary\r\n'
          'Content-Type: application/json\r\n\r\n'
          '$jsonStr\r\n'
          '--$boundary--';

      final res = await http
          .post(
            Uri.parse(
                'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart'),
            headers: {
              'Authorization': 'Bearer $_accessToken',
              'Content-Type':
                  'multipart/related; boundary=$boundary',
            },
            body: utf8.encode(body),
          )
          .timeout(const Duration(seconds: 60));

      if (res.statusCode == 200 || res.statusCode == 201) {
        final result = jsonDecode(res.body);
        return {'success': true, 'name': fileName, 'id': result['id']};
      } else if (res.statusCode == 401) {
        _accessToken = null;
        await DatabaseHelper.instance.setSetting('gdrive_token', '');
        return {'success': false, 'error': 'Токен устарел. Получите новый.'};
      } else {
        final body2 = res.body.length > 200 ? res.body.substring(0, 200) : res.body;
        return {'success': false, 'error': 'HTTP ${res.statusCode}: $body2'};
      }
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<List<Map<String, dynamic>>> listBackups() async {
    if (_accessToken == null) return [];
    try {
      final res = await http
          .get(
            Uri.parse(
                "https://www.googleapis.com/drive/v3/files?q=name+contains+'maral_backup'&orderBy=createdTime+desc&fields=files(id,name,createdTime,size)"),
            headers: {'Authorization': 'Bearer $_accessToken'},
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        return List<Map<String, dynamic>>.from(
            jsonDecode(res.body)['files'] ?? []);
      } else if (res.statusCode == 401) {
        _accessToken = null;
        await DatabaseHelper.instance.setSetting('gdrive_token', '');
      }
    } catch (e) {
      debugPrint('listBackups: $e');
    }
    return [];
  }

  Future<Map<String, dynamic>> restoreFromDrive(String fileId) async {
    if (_accessToken == null) return {'success': false, 'error': 'Нет токена'};
    try {
      final res = await http
          .get(
            Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId?alt=media'),
            headers: {'Authorization': 'Bearer $_accessToken'},
          )
          .timeout(const Duration(seconds: 60));
      if (res.statusCode != 200) {
        return {'success': false, 'error': 'HTTP ${res.statusCode}'};
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final db = await DatabaseHelper.instance.database;
      
      // Полный список всех таблиц в актуальной структуре БД
      final allTables = [
        'products', 'product_colors', 'clients', 'client_sales',
        'sales', 'sale_items', 'instalments', 'instalment_items',
        'wallet_history', 'expenses', 'returns', 'notifications',
        'cargo_orders', 'cargo_order_items', 'product_history'
      ];

      await db.transaction((txn) async {
        // Очищаем старые данные перед восстановлением
        for (final t in allTables) {
          await txn.delete(t);
        }
        
        // Накатываем данные из бэкапа для каждой таблицы
        for (final key in allTables) {
          final rows = data[key] as List? ?? [];
          for (final row in rows) {
            try {
              await txn.insert(key, Map<String, dynamic>.from(row as Map));
            } catch (e) {
              // Если строка не вставилась, выводим ошибку в консоль для отладки
              debugPrint('Ошибка восстановления в таблице $key: $e');
            }
          }
        }
        
        // Восстанавливаем настройки отдельно (с заменой дубликатов)
        for (final row in (data['settings'] as List? ?? [])) {
          try {
            await txn.insert('settings', Map<String, dynamic>.from(row as Map),
                conflictAlgorithm: ConflictAlgorithm.replace);
          } catch (e) {}
        }
      });
      return {'success': true};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }
