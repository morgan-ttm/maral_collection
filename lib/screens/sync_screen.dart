import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../main.dart';
import '../db/database_helper.dart';
import '../services/supabase_service.dart';

class SyncScreen extends StatefulWidget {
  final String lang;
  const SyncScreen({super.key, required this.lang});
  @override State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  bool _syncing = false;
  bool _connected = false;
  String _status = '';
  String _lastSync = '';
  String _statusDetail = '';

  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override void initState() { super.initState(); _init(); }

  Future<void> _init() async {
    final last = await DatabaseHelper.instance.getSetting('last_sync') ?? '';
    setState(() => _lastSync = last);
    _checkConnection();
  }

  Future<void> _checkConnection() async {
    final ok = await SupabaseService.instance.testConnection();
    setState(() {
      _connected = ok;
      _status = ok ? '✅ ${_l('Сервер доступен', 'Server elýeterli')}' : '❌ ${_l('Нет соединения', 'Birikme ýok')}';
    });
  }

  // ===== ПОЛНАЯ ОТПРАВКА ВСЕГО =====
  Future<void> _pushAll() async {
    setState(() { _syncing = true; _status = ''; _statusDetail = ''; });

    try {
      // Шаг 1: Читаем ВСЕ данные из локальной БД
      _setStatus(_l('Читаем данные...', 'Maglumatlar okalýar...'));
      final db = await DatabaseHelper.instance.database;

      // Читаем КАЖДУЮ таблицу напрямую
      final Map<String, List<Map<String, dynamic>>> all = {};
      final tables = [
        'products', 'product_colors',
        'sales', 'sale_items',
        'clients', 'client_sales',
        'expenses',
        'instalments', 'instalment_items',
        'wallet_history',
        'returns',
        'settings',
      ];

      for (final t in tables) {
        try {
          all[t] = await db.query(t);
        } catch (e) {
          all[t] = [];
          debugPrint('Read $t error: $e');
        }
      }

      // Шаг 2: Удаляем ВСЕ старые данные из облака
      _setStatus(_l('Очищаем облако...', 'Bulut arassalanýar...'));
      for (final t in tables) {
        if (t == 'settings') continue; // settings обрабатываем отдельно
        await SupabaseService.instance.deleteAll(t);
      }

      // Шаг 3: Загружаем ВСЕ данные в облако таблица за таблицей
      int total = 0;
      for (final t in tables) {
        if (t == 'settings') continue;
        final rows = all[t] ?? [];
        if (rows.isEmpty) continue;
        _setStatus('${_l('Отправка', 'Iberilýär')}: $t (${rows.length})');
        for (final row in rows) {
          final ok = await SupabaseService.instance.upsert(t, Map<String, dynamic>.from(row));
          if (ok) total++;
        }
      }

      // Шаг 4: Синхронизируем settings (кроме личных)
      _setStatus(_l('Отправка настроек...', 'Sazlamalar iberilýär...'));
      for (final row in (all['settings'] ?? [])) {
        final k = row['key'] as String? ?? '';
        final v = row['value'] as String? ?? '';
        if (v.isEmpty) continue;
        if (k.contains('pin') || k.contains('gemini') || k.contains('supabase') ||
            k.contains('gdrive') || k.contains('auto_backup') || k.contains('lang')) continue;
        await SupabaseService.instance.pushSetting(k, v);
      }

      // Шаг 5: Загружаем фото в облако
      int photos = 0;
      for (final p in (all['products'] ?? [])) {
        final id = p['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final Map<String, dynamic> updates = {};
        for (final slot in [['photo',''], ['photo2','_2'], ['photo3','_3']]) {
          final field = slot[0];
          final suffix = slot[1];
          final photoPath = p[field] as String?;
          if (photoPath != null && photoPath.isNotEmpty && !photoPath.startsWith('http')) {
            _setStatus('${_l('Фото', 'Surat')} $field: ${p['name'] ?? id}');
            final url = await SupabaseService.instance.uploadPhoto(photoPath, '$id$suffix');
            if (url != null) {
              updates[field] = url;
              photos++;
            }
          }
        }
        if (updates.isNotEmpty) {
          updates['id'] = int.tryParse(id);
          await db.update('products', updates, where: 'id = ?', whereArgs: [int.tryParse(id)]);
          await SupabaseService.instance.upsert('products', updates);
        }
      }

      final now = DateTime.now().toString().substring(0, 16);
      await DatabaseHelper.instance.setSetting('last_sync', now);
      setState(() {
        _lastSync = now;
        _syncing = false;
        _status = '✅ ${_l('Отправлено', 'Iberildi')}: $total ${_l('записей', 'ýazgy')}, $photos ${_l('фото', 'surat')}';
        _statusDetail = '';
      });
    } catch (e) {
      setState(() { _syncing = false; _status = '❌ $e'; });
    }
  }

  // ===== ПОЛНАЯ ЗАГРУЗКА ВСЕГО =====
  Future<void> _pullAll() async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: MC.surface,
      title: Text(_l('Загрузить всё из облака?', 'Bulutdan ýüklemeli?'),
          style: const TextStyle(color: MC.goldLight)),
      content: Text(
        _l('Все текущие данные на этом устройстве будут ЗАМЕНЕНЫ данными из облака.',
           'Bu enjamdaky ähli maglumatlar bulutdaky bilen ÇALŞYLAR.'),
        style: const TextStyle(color: MC.muted, fontSize: 13)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false),
            child: Text(_l('Отмена', 'Bes et'), style: const TextStyle(color: MC.muted))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: MC.gold),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(_l('Загрузить', 'Ýükle')),
        ),
      ],
    ));
    if (ok != true) return;

    setState(() { _syncing = true; _status = ''; _statusDetail = ''; });

    try {
      final db = await DatabaseHelper.instance.database;

      // Шаг 1: Получаем все данные из облака
      final tables = [
        'products', 'product_colors',
        'sales', 'sale_items',
        'clients', 'client_sales',
        'expenses',
        'instalments', 'instalment_items',
        'wallet_history',
        'returns',
      ];

      final Map<String, List<Map<String, dynamic>>> cloud = {};
      for (final t in tables) {
        _setStatus('${_l('Загрузка', 'Ýüklenýär')}: $t');
        cloud[t] = await SupabaseService.instance.select(t);
      }

      // Загружаем настройки
      _setStatus(_l('Загрузка настроек...', 'Sazlamalar ýüklenýär...'));
      final cloudSettings = await SupabaseService.instance.select('settings');

      // Шаг 2: Получаем колонки каждой таблицы локально
      final localCols = <String, Set<String>>{};
      for (final t in tables) {
        final info = await db.rawQuery('PRAGMA table_info($t)');
        localCols[t] = info.map((r) => r['name'] as String).toSet();
      }

      // Шаг 3: Удаляем ВСЁ локальное и вставляем из облака
      int total = 0, errors = 0;

      for (final t in tables) {
        _setStatus('${_l('Восстановление', 'Dikeltmek')}: $t (${cloud[t]?.length ?? 0})');
        final rows = cloud[t] ?? [];
        await db.delete(t);
        final cols = localCols[t] ?? {};
        for (final row in rows) {
          final clean = Map<String, dynamic>.from(row)
            ..removeWhere((k, v) => !cols.contains(k) || v == null);
          try {
            await db.insert(t, clean);
            total++;
          } catch (e) {
            errors++;
            debugPrint('Insert $t: $e');
          }
        }
      }

      // Шаг 4: Восстанавливаем настройки (кроме личных)
      for (final row in cloudSettings) {
        final k = row['key'] as String? ?? '';
        final v = row['value'] as String? ?? '';
        if (v.isEmpty) continue;
        if (k.contains('pin') || k.contains('gemini') || k.contains('supabase') ||
            k.contains('gdrive') || k.contains('auto_backup') || k.contains('last_sync') ||
            k.contains('lang')) continue;
        await db.rawInsert('INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)', [k, v]);
      }

      final now = DateTime.now().toString().substring(0, 16);
      await DatabaseHelper.instance.setSetting('last_sync', now);
      setState(() {
        _lastSync = now;
        _syncing = false;
        _status = '✅ ${_l('Загружено', 'Ýüklendi')}: $total ${_l('записей', 'ýazgy')}'
            '${errors > 0 ? ' (${_l('ошибок', 'ýalňyşlyk')}: $errors)' : ''}';
        _statusDetail = '';
      });
    } catch (e) {
      setState(() { _syncing = false; _status = '❌ $e'; });
    }
  }

  void _setStatus(String s) {
    if (mounted) setState(() => _statusDetail = s);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MC.bg,
      body: SingleChildScrollView(padding: const EdgeInsets.all(14), child: Column(children: [
        // Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: MC.surface, borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _connected ? MC.green.withOpacity(0.4) : MC.border),
          ),
          child: Row(children: [
            Text(_connected ? '☁️' : '🔌', style: const TextStyle(fontSize: 28)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_l('СИНХРОНИЗАЦИЯ', 'SINHRONIZASIÝA'),
                  style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
              Text(
                _connected
                    ? _l('Сервер подключён — данные общие для всех устройств', 'Server birikdi')
                    : _l('Проверяем соединение...', 'Birikme barlanýar...'),
                style: TextStyle(fontSize: 11, color: _connected ? MC.green : MC.muted)),
            ])),
            GestureDetector(
              onTap: _checkConnection,
              child: Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.refresh, size: 18, color: MC.gold)),
            ),
          ]),
        ),
        const SizedBox(height: 12),

        // Instructions
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: MC.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_l('КАК ИСПОЛЬЗОВАТЬ', 'NÄHILI ULANMALY'),
                style: const TextStyle(fontSize: 10, color: MC.gold, fontWeight: FontWeight.w500, letterSpacing: 0.8)),
            const SizedBox(height: 10),
            _row('📤', _l('Добавили товар, продали, изменили данные → нажмите ОТПРАВИТЬ', 'Haryt goşdyňyz, sатdyňyz → IBER basyň')),
            _row('📥', _l('На другом телефоне нажмите ЗАГРУЗИТЬ → получите ВСЕ данные', 'Başga telefonda ÝÜKLE basyň → ähli maglumatlar gelýär')),
            _row('🔁', _l('Передаётся: склад, цвета, продажи, расходы, клиенты, баланс, рассрочки', 'Geçirilýär: ammar, reňkler, satuwlar, çykdajylar, müşderiler, balans')),
          ]),
        ),
        const SizedBox(height: 12),

        // Status
        if (_status.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: _status.startsWith('✅') ? MC.green.withOpacity(0.1) : _status.startsWith('❌') ? MC.red.withOpacity(0.1) : MC.surface2,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _status.startsWith('✅') ? MC.green.withOpacity(0.4) : _status.startsWith('❌') ? MC.red.withOpacity(0.4) : MC.border),
            ),
            child: Text(_status, style: TextStyle(fontSize: 12,
                color: _status.startsWith('✅') ? MC.green : _status.startsWith('❌') ? MC.red : MC.muted)),
          ),

        // Progress detail
        if (_syncing && _statusDetail.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              const SizedBox(width: 14, height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: MC.gold)),
              const SizedBox(width: 10),
              Expanded(child: Text(_statusDetail, style: const TextStyle(fontSize: 11, color: MC.muted))),
            ]),
          ),

        // SEND button
        SizedBox(width: double.infinity, child: ElevatedButton.icon(
          onPressed: _syncing ? null : _pushAll,
          icon: const Icon(Icons.upload_rounded, size: 20),
          label: Text(
            _syncing ? _l('Идёт отправка...', 'Iberilýär...') : _l('📤  ОТПРАВИТЬ  —  загрузить МОИ данные в облако', '📤  IBER  —  maglumatlarymy buluta ýükle'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          style: ElevatedButton.styleFrom(
            backgroundColor: MC.gold, foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        )),
        const SizedBox(height: 10),

        // RECEIVE button
        SizedBox(width: double.infinity, child: ElevatedButton.icon(
          onPressed: _syncing ? null : _pullAll,
          icon: const Icon(Icons.download_rounded, size: 20),
          label: Text(
            _syncing ? _l('Идёт загрузка...', 'Ýüklenýär...') : _l('📥  ЗАГРУЗИТЬ  —  получить данные из облака', '📥  ÝÜKLE  —  bulutdan maglumatlary al'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          style: ElevatedButton.styleFrom(
            backgroundColor: MC.surface2, foregroundColor: MC.goldLight,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            side: const BorderSide(color: MC.border, width: 0.8),
          ),
        )),

        if (_lastSync.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(_l('Последняя синхронизация: $_lastSync', 'Soňky: $_lastSync'),
              style: const TextStyle(fontSize: 11, color: MC.muted), textAlign: TextAlign.center),
        ],
        const SizedBox(height: 20),
      ])),
    );
  }

  Widget _row(String icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$icon ', style: const TextStyle(fontSize: 14)),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 12, color: MC.muted, height: 1.5))),
    ]),
  );
}
