import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../main.dart';
import '../db/database_helper.dart';

class AiScreen extends StatefulWidget {
  final String lang;
  const AiScreen({super.key, required this.lang});
  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _apiKeyCtrl = TextEditingController();
  static List<Map<String, dynamic>> _persistedMessages = [];
  List<Map<String, dynamic>> _messages = [];
  bool _loading = false;
  bool _showKeyInput = false;
  String _apiKey = '';
  Map<String, dynamic> _ctx = {};
  String? _pendingImagePath;

  String _l(String ru, String tk) => widget.lang == 'tk' ? tk : ru;

  @override
  void initState() {
    super.initState();
    // Restore persisted chat
    if (_persistedMessages.isNotEmpty) {
      _messages = List.from(_persistedMessages);
    }
    _loadKey();
    _loadContext();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadKey() async {
    final key = await DatabaseHelper.instance.getSetting('gemini_key') ?? '';
    setState(() {
      _apiKey = key;
      _showKeyInput = key.isEmpty;
    });
    if (key.isEmpty) {
      _addMsg('assistant', null,
        'Для работы нужен бесплатный ключ Google Gemini API.\n\n'
        'Как получить:\n'
        '1. Зайдите на aistudio.google.com\n'
        '2. Войдите через Google\n'
        '3. Нажмите Get API Key -> Create API Key\n'
        '4. Скопируйте ключ и вставьте ниже\n\n'
        'Лимит: 1500 запросов в день бесплатно!'
      );
    } else {
      _addMsg('assistant', null,
        'Привет! Я ИИ-помощник Maral Collection.\n\n'
        'Могу помочь с:\n'
        '• Анализом продаж и прибыли\n'
        '• Советами по ценам\n'
        '• Контентом для соцсетей\n'
        '• Трендами моды\n'
        '• Описаниями товаров\n'
        '• Фото-анализом товара\n\n'
        'Что хотите узнать?'
      );
    }
  }

  Future<void> _loadContext() async {
    try {
      final products = await DatabaseHelper.instance.getAllProducts();
      final sales = await DatabaseHelper.instance.getSales();
      final stats = await DatabaseHelper.instance.getReportStats('all');
      final balance = await DatabaseHelper.instance.getWalletBalance();
      final insts = await DatabaseHelper.instance.getInstalments(activeOnly: true);
      final topMap = <String, int>{};
      for (final s in sales) {
        final items = await DatabaseHelper.instance.getSaleItems(s['id'] as int);
        for (final item in items) {
          final n = item['product_name']?.toString() ?? '';
          topMap[n] = (topMap[n] ?? 0) + (item['qty'] as int? ?? 0);
        }
      }
      final top = (topMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(5);
      final lowStock = products.where((p) {
        final qty = p['no_size'] == 1 ? (p['qty_simple'] as int? ?? 0) :
          ['qty_xs','qty_s','qty_m','qty_l','qty_xl','qty_xxl','qty_3xl','qty_4xl','qty_5xl']
            .fold(0, (s, k) => s + (p[k] as int? ?? 0));
        return qty > 0 && qty <= (p['min_stock'] as int? ?? 2);
      }).map((p) => p['name']?.toString() ?? '').toList();
      _ctx = {
        'products': products.length, 'sales': sales.length,
        'revenue': (stats['revenue'] as num?)?.toStringAsFixed(0) ?? '0',
        'profit': (stats['net_profit'] as num?)?.toStringAsFixed(0) ?? '0',
        'balance': balance.toStringAsFixed(0),
        'top': top.map((e) => '${e.key}(${e.value}sht)').join(', '),
        'low': lowStock.join(', '),
        'instalments': insts.length,
      };
    } catch (e) { debugPrint('ctx error: $e'); }
  }

  void _addMsg(String role, String? imagePath, String content) {
    if (mounted) setState(() {
      _messages.add({'role': role, 'content': content, 'image': imagePath});
      _persistedMessages = List.from(_messages);
    });
    _scrollDown();
  }

  Future<void> _saveKey(String key) async {
    await DatabaseHelper.instance.setSetting('gemini_key', key);
    setState(() { _apiKey = key; _showKeyInput = false; });
    _messages.clear();
    _addMsg('assistant', null, 'Ключ сохранён! Готов помогать. Что хотите узнать?');
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 60, maxWidth: 800);
    if (picked != null) {
      setState(() => _pendingImagePath = picked.path);
    }
  }

  void _showImagePicker() {
    showModalBottomSheet(context: context, backgroundColor: MC.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.camera_alt, color: MC.gold),
          title: Text(_l('Камера', 'Kamera'), style: const TextStyle(color: MC.goldPale)),
          onTap: () { Navigator.pop(ctx); _pickImage(ImageSource.camera); },
        ),
        ListTile(
          leading: const Icon(Icons.photo_library, color: MC.gold),
          title: Text(_l('Галерея', 'Galereýa'), style: const TextStyle(color: MC.goldPale)),
          onTap: () { Navigator.pop(ctx); _pickImage(ImageSource.gallery); },
        ),
      ])),
    );
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    final imagePath = _pendingImagePath;
    if (text.isEmpty && imagePath == null) return;
    if (_loading) return;
    if (_apiKey.isEmpty) { setState(() => _showKeyInput = true); return; }

    final userText = text.isNotEmpty ? text : _l('Проанализируй этот товар', 'Bu harydy syna');
    _addMsg('user', imagePath, userText);
    setState(() { _loading = true; _pendingImagePath = null; });
    _msgCtrl.clear();

    try {
      final systemText =
        'Ты ИИ-помощник магазина одежды "Maral Collection" в Туркменистане. '
        'Данные: товаров=${_ctx['products']}, продаж=${_ctx['sales']}, '
        'выручка=${_ctx['revenue']} TMT, прибыль=${_ctx['profit']} TMT, '
        'баланс=${_ctx['balance']} TMT, топ: ${_ctx['top']}, мало: ${_ctx['low']}. '
        'Валюта TMT. Закупка в юанях. Отвечай конкретно. '
        'Для соцсетей используй эмодзи и хэштеги. '
        'Если вопрос на туркменском - отвечай на туркменском.';

      // Build contents with history
      final contents = <Map<String, dynamic>>[
        {'role': 'user', 'parts': [{'text': systemText}]},
        {'role': 'model', 'parts': [{'text': 'Готов помочь как ИИ-помощник Maral Collection.'}]},
      ];

      for (final m in _messages) {
        final parts = <Map<String, dynamic>>[];
        // Add image if present
        if (m['image'] != null) {
          try {
            final imgFile = File(m['image'] as String);
            if (await imgFile.exists()) {
              final bytes = await imgFile.readAsBytes();
              final b64 = base64Encode(bytes);
              final ext = (m['image'] as String).split('.').last.toLowerCase();
              final mime = ext == 'png' ? 'image/png' : 'image/jpeg';
              parts.add({'inlineData': {'mimeType': mime, 'data': b64}});
            }
          } catch (e) { debugPrint('image error: $e'); }
        }
        parts.add({'text': m['content'] as String});
        contents.add({
          'role': m['role'] == 'assistant' ? 'model' : 'user',
          'parts': parts,
        });
      }

      final payload = {
        'contents': contents,
        'generationConfig': {'temperature': 0.8, 'maxOutputTokens': 1500},
      };

      final response = await http.post(
        Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent'),
        headers: {'Content-Type': 'application/json', 'X-goog-api-key': _apiKey},
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final reply = data['candidates']?[0]?['content']?['parts']?[0]?['text'] as String?
            ?? 'Не удалось получить ответ';
        _addMsg('assistant', null, reply);
      } else {
        final body = response.body;
        final preview = body.length > 300 ? body.substring(0, 300) : body;
        _addMsg('assistant', null, 'Ошибка ${response.statusCode}: $preview');
        if (response.statusCode == 401 || response.statusCode == 403) {
          setState(() => _showKeyInput = true);
        }
      }
    } catch (e) {
      _addMsg('assistant', null, 'Ошибка соединения: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
      _scrollDown();
    }
  }

  void _scrollDown() {
    Future.delayed(const Duration(milliseconds: 300), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SizedBox(height: 46, child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          _qBtn(_l('Анализ продаж', 'Satuw derňewi')),
          _qBtn(_l('Пост для Instagram', 'Instagram post')),
          _qBtn(_l('Совет по ценам', 'Baha maslahat')),
          _qBtn(_l('Тренды моды', 'Moda trendleri')),
          _qBtn(_l('Что закупить?', 'Name almaly?')),
          _qBtn(_l('Описание товара', 'Haryt beýany')),
          _qBtn(_l('Прогноз выручки', 'Girdeji çaklamasy')),
        ],
      )),
      if (_showKeyInput) _buildKeyInput(),
      // Pending image preview
      if (_pendingImagePath != null)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: MC.surface2, borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MC.gold.withOpacity(0.4))),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(6),
              child: Image.file(File(_pendingImagePath!), width: 50, height: 50, fit: BoxFit.cover)),
            const SizedBox(width: 10),
            Expanded(child: Text(_l('Фото добавлено. Напишите вопрос или отправьте.', 'Surat goşuldy.'),
                style: const TextStyle(fontSize: 12, color: MC.muted))),
            IconButton(
              icon: const Icon(Icons.close, size: 16, color: MC.muted),
              onPressed: () => setState(() => _pendingImagePath = null),
              padding: EdgeInsets.zero, constraints: const BoxConstraints(),
            ),
          ]),
        ),
      Expanded(child: _messages.isEmpty
          ? Center(child: Text(_l('Задайте вопрос...', 'Sorag beriň...'),
              style: const TextStyle(color: MC.muted)))
          : ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              itemCount: _messages.length + (_loading ? 1 : 0),
              itemBuilder: (ctx, i) {
                if (i == _messages.length) return _buildTyping();
                return _buildBubble(_messages[i]);
              },
            )),
      _buildInput(),
    ]);
  }

  Widget _buildKeyInput() => Container(
    margin: const EdgeInsets.all(12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MC.gold.withOpacity(0.4))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_l('Введите Gemini API ключ', 'Gemini API açary'),
          style: const TextStyle(fontSize: 13, color: MC.goldLight, fontWeight: FontWeight.w500)),
      const SizedBox(height: 4),
      const Text('aistudio.google.com → Get API Key',
          style: TextStyle(fontSize: 11, color: MC.muted)),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: TextField(controller: _apiKeyCtrl,
            style: const TextStyle(color: MC.text, fontSize: 12), obscureText: true,
            decoration: const InputDecoration(hintText: 'AIzaSy...',
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)))),
        const SizedBox(width: 8),
        ElevatedButton(
          onPressed: () { if (_apiKeyCtrl.text.trim().isNotEmpty) _saveKey(_apiKeyCtrl.text.trim()); },
          style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
          child: Text(_l('Сохранить', 'Sakla')),
        ),
      ]),
    ]),
  );

  Widget _buildBubble(Map<String, dynamic> msg) {
    final isUser = msg['role'] == 'user';
    final imagePath = msg['image'] as String?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(width: 30, height: 30,
                decoration: BoxDecoration(color: MC.gold.withOpacity(0.2), borderRadius: BorderRadius.circular(15)),
                child: const Center(child: Text('🤖', style: TextStyle(fontSize: 15)))),
            const SizedBox(width: 8),
          ],
          Flexible(child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isUser ? MC.gold.withOpacity(0.2) : MC.surface,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(14), topRight: const Radius.circular(14),
                bottomLeft: Radius.circular(isUser ? 14 : 4),
                bottomRight: Radius.circular(isUser ? 4 : 14),
              ),
              border: Border.all(color: isUser ? MC.gold.withOpacity(0.3) : MC.border),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (imagePath != null && File(imagePath).existsSync()) ...[
                ClipRRect(borderRadius: BorderRadius.circular(8),
                  child: Image.file(File(imagePath), width: 200, height: 150, fit: BoxFit.cover)),
                const SizedBox(height: 6),
              ],
              SelectableText(msg['content'] as String? ?? '',
                  style: const TextStyle(fontSize: 13, color: MC.text, height: 1.6)),
            ]),
          )),
          if (isUser) const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildTyping() => Padding(
    padding: const EdgeInsets.only(bottom: 12, left: 12),
    child: Row(children: [
      Container(width: 30, height: 30,
          decoration: BoxDecoration(color: MC.gold.withOpacity(0.2), borderRadius: BorderRadius.circular(15)),
          child: const Center(child: Text('🤖', style: TextStyle(fontSize: 15)))),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(14),
            border: Border.all(color: MC.border)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(_l('Думаю...', 'Pikirlenýän...'), style: const TextStyle(fontSize: 12, color: MC.muted)),
          const SizedBox(width: 8),
          const SizedBox(width: 40, height: 2,
              child: LinearProgressIndicator(color: MC.gold, backgroundColor: MC.surface2)),
        ]),
      ),
    ]),
  );

  Widget _buildInput() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: MC.surface, border: Border(top: BorderSide(color: MC.border))),
    child: SafeArea(child: Row(children: [
      // Camera button
      GestureDetector(
        onTap: _showImagePicker,
        child: Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: _pendingImagePath != null ? MC.gold.withOpacity(0.3) : MC.surface2,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _pendingImagePath != null ? MC.gold : MC.border),
          ),
          child: Icon(Icons.camera_alt_outlined, size: 18,
              color: _pendingImagePath != null ? MC.gold : MC.muted),
        ),
      ),
      const SizedBox(width: 8),
      if (_apiKey.isNotEmpty) ...[
        GestureDetector(
          onTap: () => setState(() => _showKeyInput = !_showKeyInput),
          child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.key, size: 16, color: MC.muted)),
        ),
        GestureDetector(
          onTap: _clearChat,
          child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.refresh, size: 16, color: MC.muted)),
        ),
      ],
      Expanded(child: TextField(
          controller: _msgCtrl,
          style: const TextStyle(color: MC.text, fontSize: 13),
          maxLines: 4, minLines: 1,
          decoration: InputDecoration(
            hintText: _l('Задайте любой вопрос...', 'Islendik sorag beriň...'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
          onSubmitted: (_) => _send(), textInputAction: TextInputAction.send)),
      const SizedBox(width: 8),
      GestureDetector(
        onTap: _loading ? null : _send,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 44, height: 44,
          decoration: BoxDecoration(color: _loading ? MC.surface2 : MC.gold, borderRadius: BorderRadius.circular(22)),
          child: _loading
              ? const Padding(padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(color: MC.gold, strokeWidth: 2))
              : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
        ),
      ),
    ])),
  );

  void _clearChat() {
    setState(() { _messages.clear(); _persistedMessages.clear(); });
    _loadKey();
  }

  Widget _qBtn(String text) => GestureDetector(
    onTap: () { _msgCtrl.text = text; _send(); },
    child: Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(color: MC.surface, borderRadius: BorderRadius.circular(20),
          border: Border.all(color: MC.border)),
      child: Text(text, style: const TextStyle(fontSize: 11, color: MC.gold)),
    ),
  );
}
